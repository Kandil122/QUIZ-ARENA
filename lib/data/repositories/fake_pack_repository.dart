import 'dart:math';

import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/question_pack.dart';
import '../../domain/repositories/pack_repository.dart';
import 'fake_local_data.dart';

/// In-memory [PackRepository]. Starts with [buildFakeLocalPack] and
/// [buildFakeImportedPack]; the fake "cloud" holds [buildFakeSharedPack]
/// under [fakeSharedPackCode].
class FakePackRepository implements PackRepository {
  FakePackRepository({
    List<QuestionPack>? packs,
    Map<String, QuestionPack>? sharedPacks,
    Random? random,
    DateTime Function()? clock,
  }) : _random = random ?? Random(),
       _clock = clock ?? DateTime.now {
    for (final pack
        in packs ??
            <QuestionPack>[buildFakeLocalPack(), buildFakeImportedPack()]) {
      _packs[pack.id] = pack;
    }
    _shared.addAll(
      sharedPacks ??
          <String, QuestionPack>{fakeSharedPackCode: buildFakeSharedPack()},
    );
  }

  /// Share code alphabet from docs/FIRESTORE.md (no 0/O or 1/I/L).
  static const String codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const int codeLength = 6;

  final Random _random;
  final DateTime Function() _clock;
  final Map<String, QuestionPack> _packs = <String, QuestionPack>{};

  /// Stands in for D's `shared_packs` collection, keyed by share code.
  final Map<String, QuestionPack> _shared = <String, QuestionPack>{};
  static const Uuid _uuid = Uuid();

  @override
  Future<List<QuestionPack>> list() async {
    return _packs.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  Future<QuestionPack?> get(String id) async => _packs[id];

  @override
  Future<QuestionPack> create(QuestionPack pack) async {
    if (_packs.containsKey(pack.id)) {
      throw const Conflict('A pack with this id already exists.');
    }
    return _packs[pack.id] = _normalise(pack);
  }

  @override
  Future<QuestionPack> update(QuestionPack pack) async {
    if (!_packs.containsKey(pack.id)) {
      throw const NoResults('This pack no longer exists.');
    }
    return _packs[pack.id] = _normalise(pack.copyWith(updatedAt: _clock()));
  }

  @override
  Future<void> delete(String id) async {
    _packs.remove(id);
  }

  @override
  Future<String> share(String id) async {
    final pack = _packs[id];
    if (pack == null) throw const NoResults('This pack no longer exists.');

    // Shared packs never change: every share stores a new snapshot.
    var code = _newCode();
    while (_shared.containsKey(code)) {
      code = _newCode();
    }
    _shared[code] = pack.copyWith(shareCode: code);
    _packs[id] = pack.copyWith(shareCode: code);
    return code;
  }

  @override
  Future<QuestionPack> importByCode(String code) async {
    final normalised = code.trim().toUpperCase();
    final shared = _shared[normalised];
    if (shared == null) throw const NoResults('No pack with that code.');

    for (final pack in _packs.values) {
      if (pack.isImported && pack.shareCode == normalised) return pack;
    }

    final now = _clock();
    final id = _uuid.v4();
    final imported = QuestionPack(
      id: id,
      title: shared.title,
      description: shared.description,
      authorUid: shared.authorUid,
      shareCode: normalised,
      isImported: true,
      createdAt: now,
      updatedAt: now,
      questions: [
        for (final question in shared.questions)
          PackQuestion(
            id: _uuid.v4(),
            packId: id,
            position: question.position,
            text: question.text,
            options: question.options,
            correctIndex: question.correctIndex,
          ),
      ],
    );
    return _packs[id] = _normalise(imported);
  }

  /// Questions get the pack's id and positions 0..n-1 in list order.
  QuestionPack _normalise(QuestionPack pack) => pack.copyWith(
    questions: [
      for (var i = 0; i < pack.questions.length; i++)
        pack.questions[i].copyWith(packId: pack.id, position: i),
    ],
  );

  String _newCode() => String.fromCharCodes(
    List<int>.generate(
      codeLength,
      (_) => codeAlphabet.codeUnitAt(_random.nextInt(codeAlphabet.length)),
    ),
  );
}
