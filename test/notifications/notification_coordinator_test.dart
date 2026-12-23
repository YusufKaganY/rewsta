import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/core/notifications.dart';
import 'package:rewsta/features/dm/models/dm_message.dart';
import 'package:rewsta/features/notifications/data/notifications_repository.dart';
import 'package:rewsta/features/notifications/notification_coordinator.dart';
import 'package:rewsta/features/notifications/notification_rules.dart';

class ShownNotification {
  ShownNotification(this.key, this.title, this.body, this.route);
  final String key;
  final String title;
  final String body;
  final String route;
}

class FakeService implements NotificationService {
  final shown = <ShownNotification>[];
  int initializeCalls = 0;
  int permissionCalls = 0;
  int cancelAllCalls = 0;

  @override
  Future<void> initialize({required void Function(String route) onTap}) async {
    initializeCalls++;
  }

  @override
  Future<void> requestPermission() async => permissionCalls++;

  @override
  Future<void> show({
    required String key,
    required String title,
    required String body,
    required String route,
  }) async {
    shown.add(ShownNotification(key, title, body, route));
  }

  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}

// hasListener: akışın şu an dinlenip dinlenmediğini gösterir; çıkışta
// abonelikler kapanınca false olur.
class FakeSource implements NotificationSource {
  final dms = StreamController<DmMessage>();
  final follows = StreamController<String>();
  final rooms = StreamController<RoomMessageEvent>();

  final usernames = {'other': 'ayse', 'u9': 'mehmet'};
  final roomInfos = {
    'r1': const RoomInfo(title: 'Finali konuşalım', ownerId: 'me'),
    'r2': const RoomInfo(title: 'Başkasının odası', ownerId: 'baskasi'),
  };
  int usernameFetches = 0;

  // Doluysa kullanıcı adı sorgusu bu tamamlanana kadar bekler.
  Completer<void>? usernameGate;

  @override
  Stream<DmMessage> watchDirectMessages(String myId) => dms.stream;

  @override
  Stream<String> watchNewFollowers(String myId) => follows.stream;

  @override
  Stream<RoomMessageEvent> watchRoomMessages(String myId) => rooms.stream;

  @override
  Future<String?> fetchUsername(String userId) async {
    usernameFetches++;
    await usernameGate?.future;
    return usernames[userId];
  }

  @override
  Future<RoomInfo?> fetchRoomInfo(String roomId) async => roomInfos[roomId];
}

DmMessage dm({String senderId = 'other', String conversationId = 'c1'}) =>
    DmMessage(
      id: 1,
      conversationId: conversationId,
      senderId: senderId,
      body: 'selam',
      createdAt: DateTime.utc(2026, 11, 1),
    );

void main() {
  late FakeSource source;
  late FakeService service;
  String? open;
  late NotificationCoordinator coordinator;

  setUp(() async {
    source = FakeSource();
    service = FakeService();
    open = null;
    coordinator = NotificationCoordinator(
      source: source,
      service: service,
      myId: 'me',
      openLocation: () => open,
      onOpenRoute: (_) {},
    );
    await coordinator.start();
  });

  // Olay akıştan işleyiciye, oradan (async sorgu sonrası) servise ulaşsın.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('başlarken servis hazırlanır, izin bir kez istenir, akışlar dinlenir', () {
    expect(service.initializeCalls, 1);
    expect(service.permissionCalls, 1);
    expect(source.dms.hasListener, isTrue);
    expect(source.follows.hasListener, isTrue);
    expect(source.rooms.hasListener, isTrue);
  });

  test('yeni DM gelince bildirim gösterilir', () async {
    source.dms.add(dm());
    await settle();
    expect(service.shown, hasLength(1));
    expect(service.shown.single.title, 'ayse');
    expect(service.shown.single.route, '/messages/c1');
  });

  test('kendi DM mesajım ve açık konuşma bildirim üretmez', () async {
    source.dms.add(dm(senderId: 'me'));
    open = '/messages/c1';
    source.dms.add(dm());
    await settle();
    expect(service.shown, isEmpty);
  });

  test('kullanıcı adı önbelleğe alınır: ikinci mesajda sorgu atılmaz', () async {
    source.dms.add(dm());
    await settle();
    source.dms.add(dm());
    await settle();
    expect(service.shown, hasLength(2));
    expect(source.usernameFetches, 1);
  });

  test('ad bulunamazsa genel adla yine de gösterilir', () async {
    source.usernames.remove('other');
    source.dms.add(dm());
    await settle();
    expect(service.shown.single.title, 'kullanıcı');
  });

  test('yeni takipçi bildirimi', () async {
    source.follows.add('u9');
    await settle();
    expect(service.shown.single.body, '@mehmet seni takip etti');
    expect(service.shown.single.route, '/profile/u9');
  });

  test('sahibi olduğum odada mesaj bildirim üretir, başkasının odası üretmez',
      () async {
    source.rooms.add(
      const RoomMessageEvent(roomId: 'r2', userId: 'other', body: 'x'),
    );
    source.rooms.add(
      const RoomMessageEvent(roomId: 'r1', userId: 'other', body: 'merhaba'),
    );
    await settle();
    expect(service.shown, hasLength(1));
    expect(service.shown.single.title, 'Finali konuşalım');
    expect(service.shown.single.body, '@ayse: merhaba');
    expect(service.shown.single.route, '/room/r1');
  });

  test('açık oda bildirim üretmez', () async {
    open = '/room/r1';
    source.rooms.add(
      const RoomMessageEvent(roomId: 'r1', userId: 'other', body: 'merhaba'),
    );
    await settle();
    expect(service.shown, isEmpty);
  });

  test('çıkışta abonelikler kapanır ve tepsi temizlenir', () async {
    await coordinator.stop();
    expect(source.dms.hasListener, isFalse);
    expect(source.follows.hasListener, isFalse);
    expect(source.rooms.hasListener, isFalse);
    expect(service.cancelAllCalls, 1);
  });

  test('ad sorgusu sürerken çıkış yapılırsa bildirim gösterilmez', () async {
    source.usernameGate = Completer<void>();
    source.dms.add(dm());
    await settle();
    await coordinator.stop();
    source.usernameGate!.complete();
    await settle();
    expect(service.shown, isEmpty);
  });
}
