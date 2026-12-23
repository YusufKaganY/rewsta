import 'dart:async';

import 'package:rewsta/core/notifications.dart';
import 'package:rewsta/features/dm/models/dm_message.dart';
import 'package:rewsta/features/notifications/data/notifications_repository.dart';
import 'package:rewsta/features/notifications/notification_rules.dart';

// Giriş yapılınca başlayıp çıkışta duran dinleyici: Realtime olaylarını alır,
// karar fonksiyonlarına sorar, "göster" derlerse bildirimi gösterir.
class NotificationCoordinator {
  NotificationCoordinator({
    required this.source,
    required this.service,
    required this.myId,
    required this.openLocation,
    required this.onOpenRoute,
  });

  final NotificationSource source;
  final NotificationService service;
  final String myId;

  // Şu an ekranda görünen sayfanın yolu; uygulama arka plandaysa null.
  // Fonksiyon olarak verilir çünkü her olayda güncel değer gerekir.
  final String? Function() openLocation;

  // Bildirime dokunulunca çağrılır (router'a gidiş burada bağlanır).
  final void Function(String route) onOpenRoute;

  final _subscriptions = <StreamSubscription<Object?>>[];
  bool _stopped = false;

  // Olaylarda kullanıcı adı ve oda bilgisi gelmez; her mesajda sorgu atmamak
  // için ilk bulunanı saklarız.
  final _usernames = <String, String>{};
  final _rooms = <String, RoomInfo>{};

  Future<void> start() async {
    try {
      await service.initialize(onTap: onOpenRoute);
      if (_stopped) return;
      // İzin ilk girişten sonra bir kez istenir; reddedilirse uygulama
      // bildirimsiz çalışmaya devam eder (show sessizce sonuçsuz kalır).
      await service.requestPermission();
    } catch (_) {
      // Bildirim hazırlanamazsa uygulama bildirimsiz çalışır; hata vermeyiz.
    }
    if (_stopped) return;

    try {
      _listen(source.watchDirectMessages(myId), _onDirectMessage);
      _listen(source.watchNewFollowers(myId), _onFollower);
      _listen(source.watchRoomMessages(myId), _onRoomMessage);
    } catch (_) {
      // Kanal açılamazsa (ör. Supabase hazır değil) bildirimsiz devam ederiz;
      // bu yan özellik uygulamanın geri kalanını düşürmemeli.
    }
  }

  // Çıkışta çağrılır: bütün kanallar kapanır, tepsideki bildirimler silinir.
  Future<void> stop() async {
    _stopped = true;
    final subs = List.of(_subscriptions);
    _subscriptions.clear();
    await Future.wait(subs.map((s) => s.cancel()));
    try {
      await service.cancelAll();
    } catch (_) {
      // Tepsiyi temizleyememek çıkışı engellememeli.
    }
  }

  void _listen<T>(Stream<T> stream, Future<void> Function(T) handler) {
    _subscriptions.add(
      stream.listen(
        (event) async {
          // Bildirim yan özelliktir: bir olayda hata çıkarsa (ağ, sorgu)
          // uygulamayı düşürmeyiz, o bildirimi atlarız.
          try {
            await handler(event);
          } catch (_) {}
        },
        onError: (_) {},
      ),
    );
  }

  Future<void> _onDirectMessage(DmMessage message) async {
    // Ad sorgusundan önce ucuz kontrol: kendi mesajım için hiç sorgu atılmaz.
    if (message.senderId == myId) return;
    final name = await _usernameOf(message.senderId);
    if (_stopped) return;
    final plan = planForDirectMessage(
      message: message,
      myId: myId,
      senderName: name,
      openLocation: openLocation(),
    );
    await _show(plan);
  }

  Future<void> _onFollower(String followerId) async {
    if (followerId == myId) return;
    final name = await _usernameOf(followerId);
    if (_stopped) return;
    final plan = planForFollow(
      followerId: followerId,
      myId: myId,
      followerName: name,
    );
    await _show(plan);
  }

  Future<void> _onRoomMessage(RoomMessageEvent message) async {
    if (message.userId == myId) return;
    final room = await _roomOf(message.roomId);
    // Benim odam değilse yazarın adını da sorgulamayız.
    if (room == null || room.ownerId != myId || _stopped) return;
    final name = await _usernameOf(message.userId);
    if (_stopped) return;
    final plan = planForRoomMessage(
      message: message,
      myId: myId,
      roomOwnerId: room.ownerId,
      roomTitle: room.title,
      authorName: name,
      openLocation: openLocation(),
    );
    await _show(plan);
  }

  Future<void> _show(NotificationPlan? plan) async {
    if (plan == null || _stopped) return;
    await service.show(
      key: plan.key,
      title: plan.title,
      body: plan.body,
      route: plan.route,
    );
  }

  Future<String> _usernameOf(String userId) async {
    final cached = _usernames[userId];
    if (cached != null) return cached;
    final name = await source.fetchUsername(userId);
    // Ad bulunamazsa bildirim yine çıksın diye genel bir ad kullanılır; bu
    // yedek önbelleğe yazılmaz ki bir sonraki olayda gerçek ad denensin.
    if (name == null) return 'kullanıcı';
    _usernames[userId] = name;
    return name;
  }

  Future<RoomInfo?> _roomOf(String roomId) async {
    final cached = _rooms[roomId];
    if (cached != null) return cached;
    final room = await source.fetchRoomInfo(roomId);
    if (room != null) _rooms[roomId] = room;
    return room;
  }
}
