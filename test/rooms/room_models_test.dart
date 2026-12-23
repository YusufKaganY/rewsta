import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/features/rooms/models/room.dart';
import 'package:rewsta/features/rooms/models/room_message.dart';

void main() {
  test('Room.fromMap: join\'li satır', () {
    final room = Room.fromMap({
      'id': 'abc',
      'content_id': 7,
      'owner_id': 'u1',
      'title': 'Final',
      'spoiler_season': 2,
      'spoiler_episode': 5,
      'created_at': '2026-11-01T10:00:00.123456+00:00',
      'last_message_at': '2026-11-01T11:00:00+00:00',
      'owner': {'username': 'ayse'},
      'content': {'title': 'Dark', 'media_type': 'tv', 'tmdb_id': 70523},
    });

    expect(room.id, 'abc');
    expect(room.contentId, 7);
    expect(room.ownerUsername, 'ayse');
    expect(room.isSpoilerFree, isFalse);
    expect(room.spoilerLabel(isMovie: false), "S2 B5'e kadar");
    expect(room.contentTitle, 'Dark');
    expect(room.mediaType, 'tv');
    expect(room.tmdbId, 70523);
    expect(room.lastMessageAt.isUtc, isTrue);
  });

  test('Room.fromMap: spoilersız oda, join yok', () {
    final room = Room.fromMap({
      'id': 'abc',
      'content_id': 7,
      'owner_id': 'u1',
      'title': 'Genel sohbet',
      'spoiler_season': null,
      'spoiler_episode': null,
      'created_at': '2026-11-01T10:00:00+00:00',
      'last_message_at': '2026-11-01T10:00:00+00:00',
    });

    expect(room.isSpoilerFree, isTrue);
    expect(room.spoilerLabel(isMovie: false), 'Spoilersız');
    expect(room.ownerUsername, '');
    expect(room.contentTitle, isNull);
  });

  test('RoomMessage.fromMap: sorgudan gelen (yazar join\'li)', () {
    final m = RoomMessage.fromMap({
      'id': 12,
      'room_id': 'r1',
      'user_id': 'u1',
      'body': 'selam',
      'created_at': '2026-11-01T10:00:00.5+00:00',
      'author': {'username': 'ayse', 'avatar_url': 'http://x/a.jpg'},
    });

    expect(m.id, 12);
    expect(m.author?.username, 'ayse');
    expect(m.author?.avatarUrl, 'http://x/a.jpg');
  });

  test('RoomMessage.fromMap: Realtime\'dan gelen (yazar yok)', () {
    // Realtime yükünde tarih boşluklu ve saat dilimsiz gelebilir.
    final m = RoomMessage.fromMap({
      'id': 13,
      'room_id': 'r1',
      'user_id': 'u2',
      'body': 'merhaba',
      'created_at': '2026-11-01 10:00:01.123456+00',
    });

    expect(m.id, 13);
    expect(m.author, isNull);
    expect(
      m.withAuthor(const ChatAuthor(username: 'ali')).author?.username,
      'ali',
    );
  });

  test('compareMessages: önce zaman, eşitse id', () {
    final t = DateTime.utc(2026, 11, 1);
    RoomMessage m(int id, DateTime at) =>
        RoomMessage(id: id, roomId: 'r', userId: 'u', body: 'b', createdAt: at);

    final list = [m(5, t.add(const Duration(seconds: 1))), m(9, t), m(3, t)]
      ..sort(compareMessages);

    expect(list.map((e) => e.id), [3, 9, 5]);
  });
}
