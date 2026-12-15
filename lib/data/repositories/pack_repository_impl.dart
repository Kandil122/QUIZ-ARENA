import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/validation/pack_validators.dart';
import '../../domain/models/question_copy.dart';
import '../../domain/models/question_pack.dart';
import '../../domain/models/shared_pack.dart';
import '../../domain/repositories/pack_repository.dart';
import '../../domain/repositories/shared_pack_remote.dart';
import '../local/app_database.dart';
import '../local/daos/question_pack_dao.dart';
import '../local/daos/storage_guard.dart';

/// [PackRepository] on SQLite. Owner: Member C (C-12, #45).
/// Used by C's pack screens and B's pack games.
///
/// * [create] and [update] run [PackValidators.pack] first and throw
///   `Validation` with the first problem, so an invalid question never
///   reaches the database, whichever screen sent it.
/// * Each pack is written with its questions in **one** transaction
///   (`QuestionPackDao`): a failed save leaves the old pack untouched.
/// * Questions are stored in list order with the pack's id, so callers do
///   not have to fill `packId` and `position` themselves.
/// * Every call goes through [AppDatabase.run], so a background close
///   (C-10) waits for it.
/// * Errors are thrown as `Validation`, `NoResults`, `Conflict` or
///   `Storage`.
///
/// Sharing (C-13, #47) goes through D's [SharedPackRemote]:
///
/// * [share] uploads a snapshot of a playable pack and saves the new code
///   on the local pack. Only registered players can share ([currentAuthor]
///   throws `Auth` for guests). An imported pack already has a code that
///   gives friends the same pack, so it is returned without an upload.
/// * [importByCode] downloads the pack and saves it locally as imported,
///   with new local ids, so it plays offline from then on. A code that is
///   already on this device returns the local pack without a download.
/// * Without a [SharedPackRemote] (for example before D-14 is wired in),
///   both throw `Server`.
class PackRepositoryImpl implements PackRepository {
  PackRepositoryImpl(
    this._appDatabase, {
    this.sharedPacks,
    this.currentAuthor,
    DateTime Function()? clock,
    String Function()? newId,
  }) : _clock = clock ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  final AppDatabase _appDatabase;

  /// D's remote. Null turns sharing and importing off.
  final SharedPackRemote? sharedPacks;

  /// The registered player a share is credited to. Throws `Auth` for
  /// guests. Null turns sharing off.
  final Future<PackAuthor> Function()? currentAuthor;
  final DateTime Function() _clock;
  final String Function() _newId;

  static const String _unavailable = 'Sharing packs is not available yet.';

  @override
  Future<List<QuestionPack>> list() => _run((packs) => packs.getAll());

  @override
  Future<QuestionPack?> get(String id) => _run((packs) => packs.findById(id));

  @override
  Future<QuestionPack> create(QuestionPack pack) async {
    final normalised = _normalise(pack);
    _validate(normalised);
    return _run((packs) async {
      await packs.insert(normalised);
      return (await packs.findById(normalised.id))!;
    });
  }

  @override
  Future<QuestionPack> update(QuestionPack pack) async {
    final normalised = _normalise(pack.copyWith(updatedAt: _clock().toUtc()));
    _validate(normalised);
    return _run((packs) async {
      if (!await packs.update(normalised)) {
        throw const NoResults('This pack no longer exists.');
      }
      return (await packs.findById(normalised.id))!;
    });
  }

  @override
  Future<void> delete(String id) => _run((packs) => packs.delete(id));

  @override
  Future<String> share(String id) async {
    final remote = sharedPacks;
    final authorLookup = currentAuthor;
    if (remote == null || authorLookup == null) {
      throw const Server(_unavailable);
    }

    final pack = await get(id);
    if (pack == null) throw const NoResults('This pack no longer exists.');

    // Friends import exactly what the original code holds.
    final existingCode = pack.shareCode;
    if (pack.isImported && existingCode != null) return existingCode;

    final problem = PackValidators.playable(pack);
    if (problem != null) throw Validation(problem);

    final author = await authorLookup();
    final shared = await remote.uploadPack(
      title: pack.title,
      description: pack.description,
      authorUid: author.uid,
      authorNickname: author.nickname,
      questions: <QuestionCopy>[
        for (final question in pack.questions)
          QuestionCopy(
            id: question.id,
            text: question.text,
            options: question.options,
            correctIndex: question.correctIndex,
          ),
      ],
    );

    await _run((packs) async {
      final saved = await packs.setShareCode(
        id,
        shared.shareCode,
        updatedAt: _clock().toUtc(),
      );
      if (!saved) throw const NoResults('This pack no longer exists.');
    });
    return shared.shareCode;
  }

  @override
  Future<QuestionPack> importByCode(String code) async {
    final remote = sharedPacks;
    if (remote == null) throw const Server(_unavailable);

    final normalised = code.trim().toUpperCase();
    if (!isShareCode(normalised)) {
      throw const NoResults('No pack with that code.');
    }

    // Imported before, or this player's own pack: already playable offline.
    final local = await _run((packs) => packs.findByShareCode(normalised));
    if (local != null) return local;

    final shared = await remote.downloadPack(normalised);
    for (final question in shared.questions) {
      if (question.options.length != PackValidators.optionCount ||
          PackValidators.correctIndex(question.correctIndex) != null) {
        throw const Validation('This pack cannot be imported. It is damaged.');
      }
    }
    final imported = _normalise(_fromShared(shared, normalised));
    final problem = PackValidators.pack(imported);
    if (problem != null) {
      throw Validation('This pack cannot be imported. $problem');
    }

    return _run((packs) async {
      await packs.insert(imported);
      return (await packs.findById(imported.id))!;
    });
  }

  /// True when [code] has the length and letters of a share code.
  static bool isShareCode(String code) =>
      code.length == SharedPack.shareCodeLength &&
      code.split('').every(SharedPack.shareCodeAlphabet.contains);

  /// A local, imported copy of [shared]. The pack and its questions get
  /// new ids, so importing never clashes with packs already stored.
  QuestionPack _fromShared(SharedPack shared, String code) {
    final now = _clock().toUtc();
    final id = _newId();
    return QuestionPack(
      id: id,
      title: shared.title,
      description: shared.description,
      authorUid: shared.authorUid,
      shareCode: code,
      isImported: true,
      createdAt: now,
      updatedAt: now,
      questions: <PackQuestion>[
        for (var i = 0; i < shared.questions.length; i++)
          PackQuestion(
            id: _newId(),
            packId: id,
            position: i,
            text: shared.questions[i].text,
            options: shared.questions[i].options,
            correctIndex: shared.questions[i].correctIndex,
          ),
      ],
    );
  }

  Future<T> _run<T>(Future<T> Function(QuestionPackDao packs) body) =>
      guardStorage(() => _appDatabase.run((db) => body(QuestionPackDao(db))));

  static void _validate(QuestionPack pack) {
    final error = PackValidators.pack(pack);
    if (error != null) throw Validation(error);
  }

  /// Trims every text and gives each question the pack's id and positions
  /// 0..n-1 in list order.
  static QuestionPack _normalise(QuestionPack pack) => pack.copyWith(
    title: pack.title.trim(),
    description: pack.description.trim(),
    questions: <PackQuestion>[
      for (var i = 0; i < pack.questions.length; i++)
        pack.questions[i].copyWith(
          packId: pack.id,
          position: i,
          text: pack.questions[i].text.trim(),
          options: <String>[
            for (final option in pack.questions[i].options) option.trim(),
          ],
        ),
    ],
  );
}

/// Who a shared pack is credited to: `shared_packs.authorUid` and
/// `authorNickname`.
class PackAuthor {
  const PackAuthor({required this.uid, required this.nickname});

  final String uid;
  final String nickname;
}
