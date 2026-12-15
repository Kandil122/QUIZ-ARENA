import '../../core/errors/app_exception.dart';
import '../../core/validation/pack_validators.dart';
import '../../domain/models/question_pack.dart';
import '../../domain/repositories/pack_repository.dart';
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
/// [share] and [importByCode] need D's `SharedPackRemote` and are added in
/// C-13 (#47); until then they throw `Server`.
class PackRepositoryImpl implements PackRepository {
  PackRepositoryImpl(this._appDatabase, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _appDatabase;
  final DateTime Function() _clock;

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
  Future<String> share(String id) =>
      Future<String>.error(const Server('Sharing packs is not available yet.'));

  @override
  Future<QuestionPack> importByCode(String code) => Future<QuestionPack>.error(
    const Server('Importing packs is not available yet.'),
  );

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
