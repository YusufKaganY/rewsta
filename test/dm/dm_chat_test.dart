import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/dm/models/dm_message.dart';
import 'package:rewsta/features/dm/providers.dart';
import 'package:rewsta/features/dm/screens/dm_chat_screen.dart';

import 'fakes.dart';

void main() {
  Future<FakeDmRepository> pumpChat(
    WidgetTester tester, {
    List<DmMessage> messages = const [],
    bool found = true,
  }) async {
    final repo = FakeDmRepository()
      ..initialMessages = messages
      ..conversation = found ? testConversation() : null;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dmRepositoryProvider.overrideWithValue(repo),
          currentUserProvider.overrideWithValue(fakeUser(myId)),
        ],
        child: const MaterialApp(home: DmChatScreen(conversationId: 'c1')),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('ilk yükleme: üst çubukta karşı taraf, mesajlar görünür', (
    tester,
  ) async {
    await pumpChat(tester, messages: [testDm(1), testDm(2, senderId: myId)]);

    expect(find.text('@ayse'), findsOneWidget);
    expect(find.text('dm 1'), findsOneWidget);
    expect(find.text('dm 2'), findsOneWidget);
  });

  testWidgets('taraf olmadığın konuşma: bulunamadı, kanal açılmaz', (
    tester,
  ) async {
    final repo = await pumpChat(tester, found: false);
    expect(find.text('Konuşma bulunamadı.'), findsOneWidget);
    expect(repo.chatChannel, isNull);
  });

  testWidgets('açılışta karşıdan gelen okunmamışlar okundu yapılır', (
    tester,
  ) async {
    final repo = await pumpChat(tester, messages: [testDm(1), testDm(2)]);
    expect(repo.markReadCalls, ['c1']);
  });

  testWidgets('okunmamış yoksa okundu isteği atılmaz', (tester) async {
    final repo = await pumpChat(
      tester,
      messages: [
        testDm(1, readAt: DateTime.utc(2026, 11, 1, 13)),
        testDm(2, senderId: myId),
      ],
    );
    expect(repo.markReadCalls, isEmpty);
  });

  testWidgets('akıştan gelen mesaj eklenir ve okundu yapılır', (tester) async {
    final repo = await pumpChat(tester, messages: [testDm(1, senderId: myId)]);
    expect(repo.markReadCalls, isEmpty);

    repo.chatChannel!.add(DmMessageInserted(testDm(5, body: 'canlı dm')));
    await tester.pumpAndSettle();

    expect(find.text('canlı dm'), findsOneWidget);
    expect(repo.markReadCalls, ['c1']);
  });

  testWidgets('aynı id iki kez gelirse tek görünür', (tester) async {
    final repo = await pumpChat(tester, messages: [testDm(1)]);

    repo.chatChannel!.add(DmMessageInserted(testDm(1)));
    repo.chatChannel!.add(DmMessageInserted(testDm(2)));
    repo.chatChannel!.add(DmMessageInserted(testDm(2)));
    await tester.pumpAndSettle();

    expect(find.text('dm 1'), findsOneWidget);
    expect(find.text('dm 2'), findsOneWidget);
  });

  testWidgets('gönderme: insert atılır, mesaj kanaldan bir kez düşer', (
    tester,
  ) async {
    final repo = await pumpChat(tester, messages: [testDm(1)]);

    await tester.enterText(find.byType(TextField), '  merhaba  ');
    await tester.pump();
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pumpAndSettle();

    expect(repo.sent, ['merhaba']);
    expect(find.text('merhaba'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('son mesajım okununca altında "Görüldü" çıkar', (tester) async {
    final repo = await pumpChat(tester, messages: [testDm(1, senderId: myId)]);
    expect(find.text('Görüldü'), findsNothing);

    repo.chatChannel!.add(
      DmMessageUpdated(
        testDm(1, senderId: myId, readAt: DateTime.utc(2026, 11, 1, 14)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Görüldü'), findsOneWidget);
  });

  testWidgets('kanal yeniden bağlanınca kaçan mesajlar sorgulanır', (
    tester,
  ) async {
    final repo = await pumpChat(tester, messages: [testDm(1, senderId: myId)]);

    repo.chatChannel!.add(const DmChannelStatusChanged(live: true));
    await tester.pumpAndSettle();
    expect(repo.sinceCalls, 1);

    repo.chatChannel!.add(const DmChannelStatusChanged(live: false));
    await tester.pumpAndSettle();
    expect(find.text('Canlı bağlantı kuruluyor…'), findsOneWidget);
    repo.missedMessages = [testDm(2), testDm(3)];

    repo.chatChannel!.add(const DmChannelStatusChanged(live: true));
    await tester.pumpAndSettle();
    expect(repo.sinceCalls, 2);
    expect(find.text('dm 2'), findsOneWidget);
    expect(find.text('dm 3'), findsOneWidget);
    // Kaçanlar karşıdan geldiği için okundu yapılır.
    expect(repo.markReadCalls, ['c1']);
  });

  testWidgets('ekran kapanınca kanal kapatılır', (tester) async {
    final repo = await pumpChat(tester, messages: [testDm(1)]);
    expect(repo.chatChannelClosed, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    expect(repo.chatChannelClosed, isTrue);
  });
}
