import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/daily_challenge.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/models/question_copy.dart';
import '../../domain/repositories/daily_challenge_repository.dart';
import '../../domain/repositories/trivia_repository.dart';
import '../local/app_database.dart';
import '../local/daos/daily_challenge_dao.dart';
import '../local/daos/match_dao.dart';
import '../remote/firebase/firestore_paths.dart';
import '../remote/firebase/question_copy_codec.dart';

/// [DailyChallengeRepository] on Firestore and SQLite. Owner: Member C
/// (C-16, #123).
///
/// The Spark plan has no Cloud Functions, so the first player of the day
/// creates `daily/{yyyy-MM-dd}`:
/// 1. the local copy in `daily_challenges` is used when there is one
///    (offline play, and no Firestore read);
/// 2. otherwise `daily/{today}` is read;
/// 3. when it is missing, [DailyChallenge.questionCount] questions are
///    fetched through [TriviaRepository] and the document is created in a
///    transaction that writes only while it is still missing. A player who
///    loses the race gets the winner's set from the transaction.
///
/// The set from Firestore is then stored locally. The security rules make
/// the document create-once, never update (`firebase/firestore.rules`).
class DailyChallengeRepositoryImpl implements DailyChallengeRepository {
  DailyChallengeRepositoryImpl({
    required this._firestore,
    required this._trivia,
    required this._database,
    required this._currentUid,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final FirebaseFirestore _firestore;
  final TriviaRepository _trivia;
  final AppDatabase _database;
  final String? Function() _currentUid;
  final DateTime Function() _now;

  @override
  Future<DailyChallenge> getToday() async {
    final date = dailyChallengeDateId(_now());
    final cached = await _database.run(
      (db) => DailyChallengeDao(db).find(date),
    );
    if (cached != null) return cached;

    final challenge = await _guard(() => _loadOrCreate(date));
    try {
      await _database.run(
        (db) => DailyChallengeDao(db).save(challenge, savedAt: _now()),
      );
    } on Storage catch (error) {
      // The game can still be played; it only won't be available offline.
      debugPrint('DailyChallengeRepository: local copy not saved: $error');
    }
    return challenge;
  }

  @override
  Future<bool> hasPlayedToday(String playerId) {
    final (start, end) = localDayBounds(_now());
    return _database.run(
      (db) => MatchDao(db)
          .hasStartedBetween(playerId, GameMode.daily, from: start, to: end),
    );
  }

  Future<DailyChallenge> _loadOrCreate(String date) async {
    final ref = _firestore.doc(FirestorePaths.dailyChallenge(date));
    final existing = await ref.get();
    if (existing.exists) return _fromSnapshot(date, existing);

    final uid = _currentUid();
    if (uid == null) {
      throw const Auth('Sign in to play the daily challenge.');
    }
    final questions = await _newQuestions();

    try {
      return await _firestore.runTransaction((tx) async {
        final current = await tx.get(ref);
        // Another player created today's set first: play theirs.
        if (current.exists) return _fromSnapshot(date, current);
        tx.set(ref, <String, Object?>{
          'date': date,
          'questions': questions.map(QuestionCopyCodec.toMap).toList(),
          'createdBy': uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return DailyChallenge(date: date, questions: questions, createdBy: uid);
      });
    } on FirebaseException catch (error) {
      // Firestore retries a transaction that lost a race. If the retries
      // run out, or the rules refuse the write because the document now
      // exists (create once, never update), the winner's set is there.
      if (!_lostRace.contains(error.code)) rethrow;
      final winner = await ref.get();
      if (!winner.exists) rethrow;
      return _fromSnapshot(date, winner);
    }
  }

  static const Set<String> _lostRace = <String>{
    'aborted',
    'failed-precondition',
    'permission-denied',
  };

  Future<List<QuestionCopy>> _newQuestions() async {
    final questions = await _trivia.getQuestions(
      amount: DailyChallenge.questionCount,
    );
    if (questions.length < DailyChallenge.minQuestions) {
      throw const NoResults(
        "Not enough questions for today's challenge. Try again later.",
      );
    }
    final names = await _categoryNames();
    return <QuestionCopy>[
      for (final question in questions.take(DailyChallenge.questionCount))
        questionCopyOf(question, categoryName: names[question.categoryId]),
    ];
  }

  /// Category names for the copies. They are only labels, so a failure
  /// leaves them empty instead of stopping the challenge.
  Future<Map<int, String>> _categoryNames() async {
    try {
      final categories = await _trivia.getCategories();
      return <int, String>{for (final c in categories) c.id: c.name};
    } on Object catch (error) {
      debugPrint('DailyChallengeRepository: no category names: $error');
      return const <int, String>{};
    }
  }

  static DailyChallenge _fromSnapshot(
    String date,
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};
    final questions = QuestionCopyCodec.listFrom(data['questions']);
    final valid =
        questions.length >= DailyChallenge.minQuestions &&
        questions.every(
          (q) =>
              q.options.length == 4 &&
              q.correctIndex >= 0 &&
              q.correctIndex < 4,
        );
    if (!valid) {
      throw const Server("Today's challenge could not be read.");
    }
    return DailyChallenge(
      date: date,
      questions: questions,
      createdBy: data['createdBy'] as String? ?? '',
    );
  }

  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AppException {
      rethrow;
    } on FirebaseException catch (error, stackTrace) {
      Error.throwWithStackTrace(AppException.fromError(error), stackTrace);
    } on TypeError catch (error, stackTrace) {
      // A document with fields of the wrong type.
      Error.throwWithStackTrace(
        Server("Today's challenge could not be read: $error"),
        stackTrace,
      );
    }
  }
}
