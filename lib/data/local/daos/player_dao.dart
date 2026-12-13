import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../domain/models/player.dart';
import 'storage_guard.dart';

/// Reads and writes the `players` table. Owner: Member C (C-06, #39).
///
/// Upserts use `INSERT ... ON CONFLICT(id) DO UPDATE`, never
/// `INSERT OR REPLACE`: a REPLACE deletes the old row first, which would
/// cascade-delete the player's match history.
///
/// Takes a [DatabaseExecutor], so `MatchRepositoryImpl` can save the
/// players inside the `saveMatch` transaction.
class PlayerDao {
  PlayerDao(this._db);

  final DatabaseExecutor _db;

  static const String table = 'players';

  static const String _upsertSql = '''
INSERT INTO players (id, nickname, is_guest, created_at)
VALUES (?, ?, ?, ?)
ON CONFLICT(id) DO UPDATE SET
  nickname = excluded.nickname,
  is_guest = excluded.is_guest''';

  /// Inserts [player], or updates its nickname and guest flag when the id
  /// already exists. The original `created_at` is kept.
  Future<void> upsert(Player player) => upsertAll(<Player>[player]);

  /// Upserts every player in [players] in one batch.
  Future<void> upsertAll(List<Player> players) => guardStorage(() async {
    if (players.isEmpty) return;
    final batch = _db.batch();
    for (final player in players) {
      final row = player.toMap();
      batch.rawInsert(_upsertSql, <Object?>[
        row['id'],
        row['nickname'],
        row['is_guest'],
        row['created_at'],
      ]);
    }
    await batch.commit(noResult: true);
  });

  /// The player with [id], or null when there is none.
  Future<Player?> findById(String id) => guardStorage(() async {
    final rows = await _db.query(
      table,
      where: 'id = ?',
      whereArgs: <Object>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : Player.fromMap(rows.first);
  });

  /// All players, oldest first. Pass [isGuest] to list only guests (true)
  /// or only real accounts (false).
  Future<List<Player>> getAll({bool? isGuest}) => guardStorage(() async {
    final rows = await _db.query(
      table,
      where: isGuest == null ? null : 'is_guest = ?',
      whereArgs: isGuest == null ? null : <Object>[isGuest ? 1 : 0],
      orderBy: 'created_at, id',
    );
    return rows.map(Player.fromMap).toList();
  });

  /// Deletes the player with [id]; returns whether a row was removed.
  /// Their matches are removed by the foreign key cascade.
  Future<bool> delete(String id) => guardStorage(() async {
    final count = await _db.delete(
      table,
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
    return count > 0;
  });
}
