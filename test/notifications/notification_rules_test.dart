import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/features/dm/models/dm_message.dart';
import 'package:rewsta/features/notifications/notification_rules.dart';

DmMessage dm({String senderId = 'other', String body = 'selam'}) => DmMessage(
  id: 1,
  conversationId: 'c1',
  senderId: senderId,
  body: body,
  createdAt: DateTime.utc(2026, 11, 1),
);

RoomMessageEvent roomMsg({String userId = 'other', String body = 'merhaba'}) =>
    RoomMessageEvent(roomId: 'r1', userId: userId, body: body);

void main() {
  group('DM', () {
    test('başlık gönderen adı, gövde mesaj, rota konuşma', () {
      final plan = planForDirectMessage(
        message: dm(),
        myId: 'me',
        senderName: 'ayse',
        openLocation: '/feed',
      )!;
      expect(plan.title, 'ayse');
      expect(plan.body, 'selam');
      expect(plan.route, '/messages/c1');
    });

    test('kendi mesajım için bildirim yok', () {
      expect(
        planForDirectMessage(
          message: dm(senderId: 'me'),
          myId: 'me',
          senderName: 'ben',
          openLocation: null,
        ),
        isNull,
      );
    });

    test('konuşma ekrandaysa bildirim yok, başka sayfadaysa var', () {
      NotificationPlan? plan(String? open) => planForDirectMessage(
        message: dm(),
        myId: 'me',
        senderName: 'ayse',
        openLocation: open,
      );
      expect(plan('/messages/c1'), isNull);
      expect(plan('/messages/baska'), isNotNull);
      expect(plan('/messages'), isNotNull);
      // Uygulama arka plandayken açık sayfa bilgisi null gelir.
      expect(plan(null), isNotNull);
    });

    test('uzun mesaj kısaltılır, satır sonları boşluk olur', () {
      final plan = planForDirectMessage(
        message: dm(body: '${'a' * 200}\nb'),
        myId: 'me',
        senderName: 'ayse',
        openLocation: null,
      )!;
      expect(plan.body.length, previewMaxLength + 1);
      expect(plan.body.endsWith('…'), isTrue);

      expect(shortenPreview('  kısa\nmetin  '), 'kısa metin');
    });
  });

  group('takip', () {
    test('başlık, gövde ve profil rotası', () {
      final plan = planForFollow(
        followerId: 'u9',
        myId: 'me',
        followerName: 'mehmet',
      )!;
      expect(plan.body, '@mehmet seni takip etti');
      expect(plan.route, '/profile/u9');
    });

    test('kendi adıma bildirim yok', () {
      expect(
        planForFollow(followerId: 'me', myId: 'me', followerName: 'ben'),
        isNull,
      );
    });
  });

  group('oda mesajı', () {
    NotificationPlan? plan({
      RoomMessageEvent? message,
      String owner = 'me',
      String? open,
    }) => planForRoomMessage(
      message: message ?? roomMsg(),
      myId: 'me',
      roomOwnerId: owner,
      roomTitle: 'Finali konuşalım',
      authorName: 'ayse',
      openLocation: open,
    );

    test('başlık oda adı, gövde "@kullanıcı: önizleme", rota oda', () {
      final p = plan()!;
      expect(p.title, 'Finali konuşalım');
      expect(p.body, '@ayse: merhaba');
      expect(p.route, '/room/r1');
    });

    test('odanın sahibi ben değilsem bildirim yok', () {
      expect(plan(owner: 'baskasi'), isNull);
    });

    test('yazan bensem bildirim yok', () {
      expect(plan(message: roomMsg(userId: 'me')), isNull);
    });

    test('oda ekrandaysa bildirim yok', () {
      expect(plan(open: '/room/r1'), isNull);
      expect(plan(open: '/room/r2'), isNotNull);
    });
  });
}
