// direct_messages tablosundaki bir mesaj.
class DmMessage {
  const DmMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.readAt,
  });

  final int id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime createdAt;

  // null: alıcı henüz okumadı.
  final DateTime? readAt;

  // Sorgudan ve Realtime'dan gelen satır aynı biçimdedir (join yok; iki
  // kişilik sohbette kimin yazdığı sender_id'den anlaşılır).
  factory DmMessage.fromMap(Map<String, dynamic> map) {
    final readAt = map['read_at'] as String?;
    return DmMessage(
      // bigint JSON'da sayı olarak gelir; num üzerinden çevirmek güvenli.
      id: (map['id'] as num).toInt(),
      conversationId: map['conversation_id'] as String,
      senderId: map['sender_id'] as String,
      body: map['body'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      readAt: readAt == null ? null : DateTime.parse(readAt),
    );
  }
}

// Oda sohbetiyle aynı sıra: önce created_at, eşitse id.
int compareDmMessages(DmMessage a, DmMessage b) {
  final byTime = a.createdAt.compareTo(b.createdAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

// Konuşma listesindeki önizleme metni. Sunucudaki tetikleyici de
// left(body, 100) yazar; liste kanaldan güncellenirken aynısı yapılır.
String previewOf(String body) =>
    body.length > 100 ? body.substring(0, 100) : body;

// Realtime kanalından gelen olaylar. "sealed": switch hepsini ele almazsa
// derleyici uyarır.
sealed class DmEvent {
  const DmEvent();
}

// Yeni mesaj yazıldı (kendi mesajımız da buradan gelir).
class DmMessageInserted extends DmEvent {
  const DmMessageInserted(this.message);
  final DmMessage message;
}

// Bir mesaj güncellendi. Tek güncellenebilen sütun read_at olduğu için bu
// "mesaj okundu" demektir.
class DmMessageUpdated extends DmEvent {
  const DmMessageUpdated(this.message);
  final DmMessage message;
}

// Kanalın bağlantı durumu değişti. live: olaylar şu an geliyor mu.
class DmChannelStatusChanged extends DmEvent {
  const DmChannelStatusChanged({required this.live});
  final bool live;
}
