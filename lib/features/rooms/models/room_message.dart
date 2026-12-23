// Oda sohbetinin modelleri.

// Mesajı yazan kişinin ekranda gereken bilgisi. Realtime'dan gelen satırda
// bu bilgi yoktur (yalnızca user_id gelir); sohbet ekranı bunu küçük bir
// önbellekten tamamlar.
class ChatAuthor {
  const ChatAuthor({required this.username, this.avatarUrl});

  final String username;
  final String? avatarUrl;

  // Profil okunamazsa mesaj yine de görünsün diye kullanılan yedek.
  static const unknown = ChatAuthor(username: 'kullanıcı');
}

// room_messages tablosundaki bir mesaj.
class RoomMessage {
  const RoomMessage({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.body,
    required this.createdAt,
    this.author,
  });

  final int id;
  final String roomId;
  final String userId;
  final String body;
  final DateTime createdAt;

  // Sorguyla gelen mesajda join ile dolu; Realtime'dan gelen mesajda null.
  final ChatAuthor? author;

  // İki kaynaktan da (sorgu ve Realtime) aynı biçimde çözülür. Sorguda
  // author:profiles(username, avatar_url) join'i bulunur, Realtime'da bulunmaz.
  factory RoomMessage.fromMap(Map<String, dynamic> map) {
    final author = map['author'] as Map<String, dynamic>?;
    return RoomMessage(
      // bigint JSON'da sayı olarak gelir; num üzerinden çevirmek güvenli.
      id: (map['id'] as num).toInt(),
      roomId: map['room_id'] as String,
      userId: map['user_id'] as String,
      body: map['body'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      author: author == null
          ? null
          : ChatAuthor(
              username: author['username'] as String? ?? '',
              avatarUrl: author['avatar_url'] as String?,
            ),
    );
  }

  RoomMessage withAuthor(ChatAuthor value) => RoomMessage(
    id: id,
    roomId: roomId,
    userId: userId,
    body: body,
    createdAt: createdAt,
    author: value,
  );
}

// Mesaj sırası her yerde aynı: önce created_at, eşitse id. Aynı mikro
// saniyede yazılan iki mesajda id (artan sayı) sırayı belirler.
int compareMessages(RoomMessage a, RoomMessage b) {
  final byTime = a.createdAt.compareTo(b.createdAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

// Realtime kanalından sohbet ekranına gelen olaylar. "sealed": olay türleri
// yalnızca bu üçüdür; switch hepsini ele almazsa derleyici uyarır.
sealed class RoomChatEvent {
  const RoomChatEvent();
}

// Odaya yeni mesaj yazıldı (kendi mesajımız da buradan gelir).
class MessageInserted extends RoomChatEvent {
  const MessageInserted(this.message);
  final RoomMessage message;
}

// Bir mesaj silindi. DELETE olayında yalnızca birincil anahtar (id) gelir.
class MessageDeleted extends RoomChatEvent {
  const MessageDeleted(this.messageId);
  final int messageId;
}

// Kanalın bağlantı durumu değişti. live: olaylar şu an geliyor mu.
class ChannelStatusChanged extends RoomChatEvent {
  const ChannelStatusChanged({required this.live});
  final bool live;
}
