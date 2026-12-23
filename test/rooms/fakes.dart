import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/ratings/data/ratings_repository.dart';
import 'package:rewsta/features/ratings/models/rating_models.dart';
import 'package:rewsta/features/rooms/data/rooms_repository.dart';
import 'package:rewsta/features/rooms/models/room.dart';
import 'package:rewsta/features/rooms/models/room_message.dart';

// Oda testlerinin ortak sahteleri. Hiçbiri Supabase'e bağlanmaz.

const myId = 'me';
const otherId = 'other';

User fakeUser(String id) => User(
  id: id,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: DateTime(2026).toIso8601String(),
);

Room testRoom({
  String id = 'r1',
  String ownerId = otherId,
  String title = 'Final tartışması',
  int? season,
  int? episode,
  String mediaType = 'tv',
}) {
  return Room(
    id: id,
    contentId: 7,
    ownerId: ownerId,
    title: title,
    spoilerSeason: season,
    spoilerEpisode: episode,
    createdAt: DateTime.utc(2026, 11, 1),
    lastMessageAt: DateTime.utc(2026, 11, 1),
    ownerUsername: ownerId == myId ? 'ben' : 'ayse',
    contentTitle: 'Dark',
    mediaType: mediaType,
    tmdbId: 70523,
  );
}

RoomMessage testMessage(int id, {String userId = otherId, String? body}) {
  return RoomMessage(
    id: id,
    roomId: 'r1',
    userId: userId,
    body: body ?? 'mesaj $id',
    // Her mesaj bir dakika arayla: sıra created_at'ten de anlaşılır.
    createdAt: DateTime.utc(2026, 11, 1, 12).add(Duration(minutes: id)),
    author: ChatAuthor(username: userId == myId ? 'ben' : 'ayse'),
  );
}

class FakeRoomsRepository implements RoomsRepository {
  List<Room> rooms = [];
  Room room = testRoom();
  List<RoomMessage> initialMessages = [];

  // watchRoom'un döndürdüğü akışı besleyen denetleyici. Test buna olay
  // ekleyerek "Realtime'dan mesaj geldi" durumunu taklit eder.
  StreamController<RoomChatEvent>? channel;
  bool channelClosed = false;

  final sent = <String>[];
  final deleted = <int>[];
  int authorCalls = 0;
  int _nextId = 1000;

  @override
  Future<List<Room>> fetchRooms(int contentId) async => rooms;

  @override
  Future<Room> fetchRoom(String roomId) async => room;

  @override
  Future<List<RoomMessage>> fetchLatestMessages(String roomId) async =>
      initialMessages;

  @override
  Future<List<RoomMessage>> fetchOlderMessages(
    String roomId,
    RoomMessage oldest,
  ) async => [];

  // Bağlantı kopukken yazılmış gibi davranan mesajlar.
  List<RoomMessage> missedMessages = [];
  int sinceCalls = 0;

  @override
  Future<List<RoomMessage>> fetchMessagesSince(
    String roomId,
    RoomMessage newest,
  ) async {
    sinceCalls++;
    return missedMessages;
  }

  // Gerçek sunucu gibi: insert'ün kendisi ekrana bir şey döndürmez, mesaj
  // kanaldan gelir.
  @override
  Future<void> sendMessage({
    required String roomId,
    required String userId,
    required String body,
  }) async {
    sent.add(body);
    final id = _nextId++;
    channel?.add(
      MessageInserted(
        RoomMessage(
          id: id,
          roomId: roomId,
          userId: userId,
          body: body,
          createdAt: DateTime.utc(2026, 11, 2).add(Duration(minutes: id)),
        ),
      ),
    );
  }

  @override
  Future<void> deleteMessage(int messageId) async => deleted.add(messageId);

  @override
  Future<ChatAuthor> fetchAuthor(String userId) async {
    authorCalls++;
    return ChatAuthor(username: userId == myId ? 'ben' : 'yeni_kisi');
  }

  @override
  Stream<RoomChatEvent> watchRoom(String roomId) {
    final controller = StreamController<RoomChatEvent>();
    controller.onCancel = () {
      channelClosed = true;
      controller.close();
    };
    channel = controller;
    return controller.stream;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

// Yalnızca izleme ilerlemesini veren sahte puan repository'si.
class FakeProgressRepository implements RatingsRepository {
  FakeProgressRepository(this.progress);

  final WatchProgress? progress;

  @override
  Future<WatchProgress?> fetchProgress(String userId, int contentId) async =>
      progress;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
