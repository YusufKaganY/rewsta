import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/dm/models/dm_message.dart';
import 'package:rewsta/features/dm/providers.dart';
import 'package:rewsta/features/dm/screens/conversations_screen.dart';

import 'fakes.dart';

void main() {
  Future<void> pumpList(WidgetTester tester, FakeDmRepository repo) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dmRepositoryProvider.overrideWithValue(repo),
          currentUserProvider.overrideWithValue(fakeUser(myId)),
        ],
        child: const MaterialApp(home: ConversationsScreen()),
      ),
    );
  }

  // Satırların ekrandaki sırası: kullanıcı adlarının dikey konumuna göre.
  List<String> order(WidgetTester tester, List<String> names) {
    final sorted = [...names]
      ..sort(
        (a, b) => tester
            .getTopLeft(find.text(a))
            .dy
            .compareTo(tester.getTopLeft(find.text(b)).dy),
      );
    return sorted;
  }

  testWidgets('yüklenirken gösterge görünür', (tester) async {
    final repo = FakeDmRepository()..conversationsGate = Completer<void>();
    await pumpList(tester, repo);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    repo.conversationsGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('boş liste: nasıl başlatılacağını söyler', (tester) async {
    await pumpList(tester, FakeDmRepository());
    await tester.pumpAndSettle();
    expect(find.textContaining('Henüz mesajın yok.'), findsOneWidget);
    expect(find.textContaining('"Mesaj at"'), findsOneWidget);
  });

  testWidgets('dolu liste: karşı taraf, önizleme ve okunmamış rozeti', (
    tester,
  ) async {
    final repo = FakeDmRepository()
      ..conversations = [
        testConversation(id: 'c1', otherName: 'ayse', preview: 'naber', unread: 2),
        testConversation(
          id: 'c2',
          otherUserId: 'u2',
          otherName: 'mehmet',
          preview: 'görüşürüz',
          lastMessageAt: DateTime.utc(2026, 10, 30),
        ),
      ];
    await pumpList(tester, repo);
    await tester.pumpAndSettle();

    expect(find.text('@ayse'), findsOneWidget);
    expect(find.text('@mehmet'), findsOneWidget);
    // Kendi adım listede görünmez; karşı taraf gösterilir.
    expect(find.text('@ben'), findsNothing);
    expect(find.text('naber'), findsOneWidget);
    expect(find.text('görüşürüz'), findsOneWidget);
    // Yalnızca okunmamışı olan konuşmada rozet var.
    expect(find.byType(Badge), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('akıştan mesaj gelince önizleme, sıra ve rozet güncellenir', (
    tester,
  ) async {
    final repo = FakeDmRepository()
      ..conversations = [
        testConversation(id: 'c1', otherName: 'ayse', preview: 'eski'),
        testConversation(
          id: 'c2',
          otherUserId: 'u2',
          otherName: 'mehmet',
          preview: 'daha eski',
          lastMessageAt: DateTime.utc(2026, 10, 30),
        ),
      ];
    await pumpList(tester, repo);
    await tester.pumpAndSettle();
    expect(order(tester, ['@ayse', '@mehmet']), ['@ayse', '@mehmet']);

    // mehmet'ten yeni mesaj: c2 en üste çıkar, okunmamış 1 olur.
    repo.inboxChannel!.add(
      DmMessageInserted(
        testDm(500, conversationId: 'c2', senderId: 'u2', body: 'yeni mesaj'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('yeni mesaj'), findsOneWidget);
    expect(find.text('daha eski'), findsNothing);
    expect(order(tester, ['@ayse', '@mehmet']), ['@mehmet', '@ayse']);
    expect(find.byType(Badge), findsOneWidget);

    // Aynı mesaj ikinci kez gelirse yeniden sayılmaz.
    repo.inboxChannel!.add(
      DmMessageInserted(
        testDm(500, conversationId: 'c2', senderId: 'u2', body: 'yeni mesaj'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    // Mesaj okundu yapıldı (UPDATE olayı): rozet kalkar.
    repo.inboxChannel!.add(
      DmMessageUpdated(
        testDm(
          500,
          conversationId: 'c2',
          senderId: 'u2',
          readAt: DateTime.utc(2026, 11, 2),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Badge), findsNothing);
  });

  testWidgets('kendi gönderdiğim mesaj okunmamış sayılmaz', (tester) async {
    final repo = FakeDmRepository()
      ..conversations = [testConversation(id: 'c1', preview: 'eski')];
    await pumpList(tester, repo);
    await tester.pumpAndSettle();

    repo.inboxChannel!.add(
      DmMessageInserted(testDm(600, senderId: myId, body: 'benden')),
    );
    await tester.pumpAndSettle();

    expect(find.text('benden'), findsOneWidget);
    expect(find.byType(Badge), findsNothing);
  });

  testWidgets('listede olmayan konuşmaya mesaj gelince liste yenilenir', (
    tester,
  ) async {
    final repo = FakeDmRepository()..conversations = [testConversation()];
    await pumpList(tester, repo);
    await tester.pumpAndSettle();
    final before = repo.fetchConversationsCalls;

    repo.conversations = [
      testConversation(),
      testConversation(id: 'c9', otherUserId: 'u9', otherName: 'yeni'),
    ];
    repo.inboxChannel!.add(
      DmMessageInserted(testDm(700, conversationId: 'c9', senderId: 'u9')),
    );
    await tester.pumpAndSettle();

    expect(repo.fetchConversationsCalls, before + 1);
    expect(find.text('@yeni'), findsOneWidget);
  });

  testWidgets('aşağı çekince yenilenir', (tester) async {
    final repo = FakeDmRepository()..conversations = [testConversation()];
    await pumpList(tester, repo);
    await tester.pumpAndSettle();
    final before = repo.fetchConversationsCalls;

    await tester.fling(find.text('@ayse'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(repo.fetchConversationsCalls, before + 1);
  });
}
