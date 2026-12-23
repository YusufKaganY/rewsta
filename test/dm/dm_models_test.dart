import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/features/dm/models/conversation.dart';
import 'package:rewsta/features/dm/models/dm_message.dart';
import 'package:rewsta/features/dm/widgets/conversation_tile.dart';

void main() {
  // Sorgudan gelen satır biçimi (DmRepository._conversationSelect).
  Map<String, dynamic> row() => {
    'id': 'c1',
    'user_a': 'aaa',
    'user_b': 'bbb',
    'last_message_at': '2026-11-01T12:00:00+00:00',
    'last_message_preview': 'selam',
    'user_a_profile': {'username': 'ali', 'avatar_url': null},
    'user_b_profile': {'username': 'berk', 'avatar_url': 'https://x/b.jpg'},
  };

  test('Conversation.fromMap iki tarafı ve okunmamış sayısını çözer', () {
    final c = Conversation.fromMap(row(), unreadCount: 3);
    expect(c.id, 'c1');
    expect(c.userA.username, 'ali');
    expect(c.userB.avatarUrl, 'https://x/b.jpg');
    expect(c.lastMessagePreview, 'selam');
    expect(c.lastMessageAt, DateTime.utc(2026, 11, 1, 12));
    expect(c.unreadCount, 3);
  });

  test('giriş yapan user_a iken karşı taraf user_b', () {
    final c = Conversation.fromMap(row());
    expect(c.otherUser('aaa').id, 'bbb');
    expect(c.otherUser('aaa').username, 'berk');
  });

  test('giriş yapan user_b iken karşı taraf user_a', () {
    final c = Conversation.fromMap(row());
    expect(c.otherUser('bbb').id, 'aaa');
    expect(c.otherUser('bbb').username, 'ali');
  });

  test('DmMessage.fromMap okunmuş ve okunmamış mesajı çözer', () {
    final unread = DmMessage.fromMap({
      'id': 5,
      'conversation_id': 'c1',
      'sender_id': 'aaa',
      'body': 'merhaba',
      'created_at': '2026-11-01T12:00:00+00:00',
      'read_at': null,
    });
    expect(unread.id, 5);
    expect(unread.senderId, 'aaa');
    expect(unread.readAt, isNull);

    final read = DmMessage.fromMap({
      'id': 6,
      'conversation_id': 'c1',
      'sender_id': 'aaa',
      'body': 'x',
      'created_at': '2026-11-01T12:00:00+00:00',
      'read_at': '2026-11-01T12:05:00+00:00',
    });
    expect(read.readAt, DateTime.utc(2026, 11, 1, 12, 5));
  });

  test('sıra: önce created_at, eşitse id', () {
    final t = DateTime.utc(2026);
    DmMessage m(int id, DateTime at) => DmMessage(
      id: id,
      conversationId: 'c',
      senderId: 's',
      body: 'b',
      createdAt: at,
    );
    final list = [m(3, t), m(1, t.add(const Duration(seconds: 1))), m(2, t)]
      ..sort(compareDmMessages);
    expect(list.map((x) => x.id), [2, 3, 1]);
  });

  test('önizleme 100 karakterde kesilir', () {
    expect(previewOf('kısa'), 'kısa');
    expect(previewOf('a' * 150).length, 100);
  });

  test('konuşma zamanı: bugün saat, bu yıl gün.ay, eski yıl tam tarih', () {
    final now = DateTime(2026, 11, 15, 18);
    expect(formatConversationTime(DateTime(2026, 11, 15, 9, 5), now), '09:05');
    expect(formatConversationTime(DateTime(2026, 3, 4, 9), now), '04.03');
    expect(formatConversationTime(DateTime(2025, 3, 4), now), '04.03.2025');
  });
}
