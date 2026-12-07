/// A local player. Owner: Member C. Table: `players`.
///
/// The device owner's [id] is their Firebase uid (registered or anonymous).
/// Pass-and-play players get a local UUID and [isGuest] = true.
class Player {
  const Player({
    required this.id,
    required this.nickname,
    required this.isGuest,
    required this.createdAt,
  });

  factory Player.fromMap(Map<String, Object?> map) => Player(
    id: map['id']! as String,
    nickname: map['nickname']! as String,
    isGuest: map['is_guest'] == 1,
    createdAt: _readTime(map['created_at']),
  );

  final String id;
  final String nickname;
  final bool isGuest;
  final DateTime createdAt;

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'nickname': nickname,
    'is_guest': isGuest ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Player &&
          other.id == id &&
          other.nickname == nickname &&
          other.isGuest == isGuest &&
          other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, nickname, isGuest, createdAt);

  @override
  String toString() => 'Player($id, $nickname)';
}

DateTime _readTime(Object? value) =>
    DateTime.fromMillisecondsSinceEpoch(value! as int, isUtc: true);
