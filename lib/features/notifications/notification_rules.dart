import 'package:rewsta/features/dm/models/dm_message.dart';

// Bir olayın bildirime dönüşmüş hali. Eklentiden bağımsız düz veri; kararlar
// aşağıdaki saf fonksiyonlarda verilir ve testte doğrudan denenir.
class NotificationPlan {
  const NotificationPlan({
    required this.key,
    required this.title,
    required this.body,
    required this.route,
  });

  // Aynı kaynaktan gelen bildirimlerin ortak adı (bkz. NotificationService.show).
  final String key;
  final String title;
  final String body;

  // Bildirime dokununca açılacak rota.
  final String route;
}

// Realtime'dan gelen oda mesajının bildirim için gereken kısmı.
class RoomMessageEvent {
  const RoomMessageEvent({
    required this.roomId,
    required this.userId,
    required this.body,
  });

  final String roomId;
  final String userId;
  final String body;
}

// Bildirim gövdesinde en çok kaç karakter görünsün. Bildirim kutusu zaten
// kendi başına keser; uzun metni biz kısaltırız ki sonuç her telefonda aynı olsun.
const previewMaxLength = 80;

String shortenPreview(String text) {
  // Satır sonlarını boşluğa çeviririz; bildirimde tek satır gibi görünsün.
  final oneLine = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (oneLine.length <= previewMaxLength) return oneLine;
  return '${oneLine.substring(0, previewMaxLength).trimRight()}…';
}

// [openLocation]: şu an ekranda görünen sayfanın yolu; uygulama arka
// plandaysa ya da bilinmiyorsa null (ekranda hiçbir şey açık sayılmaz).
bool _isOpen(String? openLocation, String route) => openLocation == route;

// Yeni DM. Kendi mesajım ya da o konuşma şu an ekrandaysa bildirim yok.
NotificationPlan? planForDirectMessage({
  required DmMessage message,
  required String myId,
  required String senderName,
  required String? openLocation,
}) {
  if (message.senderId == myId) return null;
  final route = '/messages/${message.conversationId}';
  if (_isOpen(openLocation, route)) return null;
  return NotificationPlan(
    key: 'dm:${message.conversationId}',
    title: senderName,
    body: shortenPreview(message.body),
    route: route,
  );
}

// Yeni takipçi. Realtime filtresi zaten "beni takip edenler"i getirir; kendimi
// takip etme tablo kuralıyla yasak, yine de kendi adıma bildirim çıkmasın.
NotificationPlan? planForFollow({
  required String followerId,
  required String myId,
  required String followerName,
}) {
  if (followerId == myId) return null;
  return NotificationPlan(
    key: 'follow:$followerId',
    title: 'Yeni takipçi',
    body: '@$followerName seni takip etti',
    route: '/profile/$followerId',
  );
}

// Sahibi olduğum odada yeni mesaj. Oda benim değilse, yazan bensem ya da oda
// şu an ekrandaysa bildirim yok.
NotificationPlan? planForRoomMessage({
  required RoomMessageEvent message,
  required String myId,
  required String roomOwnerId,
  required String roomTitle,
  required String authorName,
  required String? openLocation,
}) {
  if (roomOwnerId != myId) return null;
  if (message.userId == myId) return null;
  final route = '/room/${message.roomId}';
  if (_isOpen(openLocation, route)) return null;
  return NotificationPlan(
    key: 'room:${message.roomId}',
    title: roomTitle,
    body: '@$authorName: ${shortenPreview(message.body)}',
    route: route,
  );
}
