// Özel mesaj (DM) konuşmasının modelleri.

// Konuşmadaki bir kişinin ekranda gereken bilgisi.
class DmUser {
  const DmUser({required this.id, required this.username, this.avatarUrl});

  final String id;
  final String username;
  final String? avatarUrl;
}

// conversations tablosundaki bir satır. İki tarafın profili join ile aynı
// sorguda gelir; okunmamış sayısı ayrı bir sorgudan eklenir.
class Conversation {
  const Conversation({
    required this.id,
    required this.userA,
    required this.userB,
    required this.lastMessageAt,
    this.lastMessagePreview,
    this.unreadCount = 0,
  });

  final String id;

  // Veritabanı kuralı gereği user_a her zaman küçük id'dir. Kimin "ben",
  // kimin "karşı taraf" olduğu bu sıradan anlaşılamaz; otherUser bunu
  // giriş yapan kullanıcının id'sine bakarak bulur.
  final DmUser userA;
  final DmUser userB;
  final DateTime lastMessageAt;
  final String? lastMessagePreview;

  // Karşı taraftan gelen, henüz okunmamış (read_at boş) mesaj sayısı.
  final int unreadCount;

  // Karşı taraf: user_a ve user_b'den giriş yapan kullanıcı olmayanı.
  DmUser otherUser(String myId) => userA.id == myId ? userB : userA;

  // Sorgudaki join adları DmRepository'deki select ile aynı olmalı.
  factory Conversation.fromMap(Map<String, dynamic> map, {int unreadCount = 0}) {
    return Conversation(
      id: map['id'] as String,
      userA: _user(map['user_a'] as String, map['user_a_profile']),
      userB: _user(map['user_b'] as String, map['user_b_profile']),
      lastMessageAt: DateTime.parse(map['last_message_at'] as String),
      lastMessagePreview: map['last_message_preview'] as String?,
      unreadCount: unreadCount,
    );
  }

  static DmUser _user(String id, Object? profile) {
    final p = profile as Map<String, dynamic>?;
    return DmUser(
      id: id,
      username: p?['username'] as String? ?? '',
      avatarUrl: p?['avatar_url'] as String?,
    );
  }

  Conversation copyWith({
    DateTime? lastMessageAt,
    String? lastMessagePreview,
    int? unreadCount,
  }) {
    return Conversation(
      id: id,
      userA: userA,
      userB: userB,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}
