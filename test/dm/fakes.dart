import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/dm/data/dm_repository.dart';
import 'package:rewsta/features/dm/models/conversation.dart';
import 'package:rewsta/features/dm/models/dm_message.dart';

// DM testlerinin ortak sahteleri. Hiçbiri Supabase'e bağlanmaz.

const myId = 'me';
const otherId = 'other';

User fakeUser(String id) => User(
  id: id,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: DateTime(2026).toIso8601String(),
);

Conversation testConversation({
  String id = 'c1',
  String otherUserId = otherId,
  String otherName = 'ayse',
  String preview = 'selam',
  DateTime? lastMessageAt,
  int unread = 0,
}) {
  return Conversation(
    id: id,
    userA: const DmUser(id: myId, username: 'ben'),
    userB: DmUser(id: otherUserId, username: otherName),
    lastMessageAt: lastMessageAt ?? DateTime.utc(2026, 11, 1, 12),
    lastMessagePreview: preview,
    unreadCount: unread,
  );
}

DmMessage testDm(
  int id, {
  String senderId = otherId,
  String conversationId = 'c1',
  String? body,
  DateTime? readAt,
}) {
  return DmMessage(
    id: id,
    conversationId: conversationId,
    senderId: senderId,
    body: body ?? 'dm $id',
    createdAt: DateTime.utc(2026, 11, 1, 12).add(Duration(minutes: id)),
    readAt: readAt,
  );
}

class FakeDmRepository implements DmRepository {
  List<Conversation> conversations = [];
  Conversation? conversation = testConversation();
  List<DmMessage> initialMessages = [];
  List<DmMessage> missedMessages = [];

  // Doluysa fetchConversations bunu bekler (yükleniyor durumunu görmek için).
  Completer<void>? conversationsGate;

  // getOrCreateConversation için: doluysa bunu bekler; hata true ise fırlatır.
  Completer<void>? openGate;
  bool openError = false;
  final openedWith = <String>[];

  // watch* akışlarını besleyen denetleyiciler. Test bunlara olay ekleyerek
  // "Realtime'dan olay geldi" durumunu taklit eder.
  StreamController<DmEvent>? chatChannel;
  StreamController<DmEvent>? inboxChannel;
  bool chatChannelClosed = false;

  final sent = <String>[];
  int fetchConversationsCalls = 0;
  int sinceCalls = 0;
  final markReadCalls = <String>[];
  int _nextId = 1000;

  @override
  Future<String> getOrCreateConversation(String otherUserId) async {
    openedWith.add(otherUserId);
    await openGate?.future;
    if (openError) throw Exception('ağ hatası');
    return 'c-$otherUserId';
  }

  @override
  Future<List<Conversation>> fetchConversations(String myId) async {
    fetchConversationsCalls++;
    await conversationsGate?.future;
    return conversations;
  }

  @override
  Future<Conversation?> fetchConversation(String conversationId) async =>
      conversation;

  @override
  Future<List<DmMessage>> fetchLatestMessages(String conversationId) async =>
      initialMessages;

  @override
  Future<List<DmMessage>> fetchOlderMessages(
    String conversationId,
    DmMessage oldest,
  ) async => [];

  @override
  Future<List<DmMessage>> fetchMessagesSince(
    String conversationId,
    DmMessage newest,
  ) async {
    sinceCalls++;
    return missedMessages;
  }

  // Gerçek sunucu gibi: mesaj ekrana insert'ün cevabından değil kanaldan
  // gelir.
  @override
  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String body,
  }) async {
    sent.add(body);
    final id = _nextId++;
    chatChannel?.add(
      DmMessageInserted(
        DmMessage(
          id: id,
          conversationId: conversationId,
          senderId: senderId,
          body: body,
          createdAt: DateTime.utc(2026, 11, 2).add(Duration(minutes: id)),
        ),
      ),
    );
  }

  @override
  Future<void> markAsRead({
    required String conversationId,
    required String readerId,
  }) async {
    markReadCalls.add(conversationId);
  }

  @override
  Stream<DmEvent> watchConversation(String conversationId) {
    final controller = StreamController<DmEvent>();
    controller.onCancel = () {
      chatChannelClosed = true;
      controller.close();
    };
    chatChannel = controller;
    return controller.stream;
  }

  @override
  Stream<DmEvent> watchInbox(String myId) {
    final controller = StreamController<DmEvent>();
    controller.onCancel = controller.close;
    inboxChannel = controller;
    return controller.stream;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
