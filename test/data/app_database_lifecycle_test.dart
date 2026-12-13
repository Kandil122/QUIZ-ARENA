import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quiz_arena/data/local/app_database.dart';
import 'package:quiz_arena/data/local/daos/category_dao.dart';
import 'package:quiz_arena/data/local/daos/question_cache_dao_impl.dart';
import 'package:quiz_arena/data/local/database_lifecycle.dart';
import 'package:quiz_arena/domain/models/category.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// C-10 (#43): closing the database in the background and opening it again
/// on resume. Encryption itself needs the SQLCipher plugin on a device; see
/// the manual checks in the PR. These tests use a file on disk so the data
/// must survive a close.
void main() {
  sqfliteFfiInit();

  late Directory dir;
  late AppDatabase appDatabase;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('quiz_arena_c10_');
    appDatabase = AppDatabase(
      factory: databaseFactoryFfi,
      path: p.join(dir.path, AppDatabase.fileName),
    );
  });

  tearDown(() async {
    await appDatabase.close();
    await dir.delete(recursive: true);
  });

  Future<int> categoryCount() =>
      appDatabase.run((db) async => (await CategoryDao(db).getAll()).length);

  group('closeWhenIdle', () {
    test('closes, and the next run opens again with the data kept', () async {
      await appDatabase.run(
        (db) =>
            CategoryDao(db)
                .upsertAll(const <Category>[Category(id: 9, name: 'General')]),
      );

      await appDatabase.closeWhenIdle();
      expect(appDatabase.isOpen, isFalse);

      expect(await categoryCount(), 1);
      expect(appDatabase.isOpen, isTrue);
    });

    test('waits for a save in progress instead of cutting it off', () async {
      final release = Completer<void>();
      final save = appDatabase.run(
        (db) => db.transaction((txn) async {
          await CategoryDao(txn)
              .upsertAll(const <Category>[Category(id: 9, name: 'General')]);
          await release.future;
          await CategoryDao(txn)
              .upsertAll(const <Category>[Category(id: 22, name: 'Geography')]);
        }),
      );
      await pumpEventQueue();

      var closed = false;
      final closing = appDatabase.closeWhenIdle().then((_) => closed = true);
      await pumpEventQueue();
      expect(closed, isFalse, reason: 'the transaction is still running');

      release.complete();
      await save;
      await closing;
      expect(closed, isTrue);
      expect(appDatabase.isOpen, isFalse);

      expect(await categoryCount(), 2, reason: 'the whole save was committed');
    });

    test('a run right after a close gets a fresh connection', () async {
      await appDatabase.database;

      final closing = appDatabase.closeWhenIdle();
      final count = categoryCount();

      await closing;
      expect(await count, 0);
    });

    test('closing twice or before opening is harmless', () async {
      await appDatabase.closeWhenIdle();
      await appDatabase.database;
      await Future.wait(<Future<void>>[
        appDatabase.closeWhenIdle(),
        appDatabase.closeWhenIdle(),
      ]);

      expect(appDatabase.isOpen, isFalse);
      expect(await categoryCount(), 0);
    });

    test('a DAO built on AppDatabase keeps working after a close', () async {
      final dao = QuestionCacheDaoImpl(appDatabase);
      await dao.upsertCategories(const <Category>[
        Category(id: 9, name: 'General'),
      ]);

      await appDatabase.closeWhenIdle();

      expect(await dao.getCategories(), hasLength(1));
    });
  });

  group('DatabaseLifecycleObserver', () {
    test('closes on paused and opens again on resumed', () async {
      final observer = DatabaseLifecycleObserver(appDatabase);
      await appDatabase.database;

      observer.didChangeAppLifecycleState(AppLifecycleState.paused);
      await pumpEventQueue();
      expect(appDatabase.isOpen, isFalse);

      observer.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(appDatabase.isOpen, isTrue);
      expect(await categoryCount(), 0);
    });

    test(
      'stays open while only inactive (for example a system dialog)',
      () async {
        final observer = DatabaseLifecycleObserver(appDatabase);
        await appDatabase.database;

        observer
          ..didChangeAppLifecycleState(AppLifecycleState.inactive)
          ..didChangeAppLifecycleState(AppLifecycleState.hidden);
        await pumpEventQueue();

        expect(appDatabase.isOpen, isTrue);
      },
    );

    test('closes on detached', () async {
      await appDatabase.database;

      DatabaseLifecycleObserver(appDatabase)
          .didChangeAppLifecycleState(AppLifecycleState.detached);
      await pumpEventQueue();

      expect(appDatabase.isOpen, isFalse);
    });
  });

  group('isPlaintextDatabase', () {
    test('is true for an unencrypted SQLite file', () async {
      await appDatabase.database;
      await appDatabase.close();

      expect(
        await AppDatabase.isPlaintextDatabase(
          p.join(dir.path, AppDatabase.fileName),
        ),
        isTrue,
      );
    });

    test('is false for random bytes, like an SQLCipher file', () async {
      final file = File(
        p.join(dir.path, 'encrypted.db'),
      )..writeAsBytesSync(List<int>.generate(4096, (i) => (i * 37 + 11) % 256));

      expect(await AppDatabase.isPlaintextDatabase(file.path), isFalse);
    });

    test('is false when there is no file yet', () async {
      expect(
        await AppDatabase.isPlaintextDatabase(p.join(dir.path, 'none.db')),
        isFalse,
      );
    });
  });
}
