import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/rooms/models/room_message.dart';
import 'package:rewsta/features/rooms/providers.dart';
import 'package:rewsta/features/rooms/screens/room_screen.dart';

import 'fakes.dart';

void main() {
  Future<FakeRoomsRepository> pumpRoom(
    WidgetTester tester, {
    List<RoomMessage> messages = const [],
  }) async {
    final repo = FakeRoomsRepository()..initialMessages = messages;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          roomsRepositoryProvider.overrideWithValue(repo),
          currentUserProvider.overrideWithValue(fakeUser(myId)),
        ],
        child: const MaterialApp(home: RoomScreen(roomId: 'r1')),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('ilk yükleme: başlık, etiket ve son mesajlar görünür', (
    tester,
  ) async {
    await pumpRoom(
      tester,
      messages: [
        testMessage(1),
        testMessage(2, userId: myId),
      ],
    );

    expect(find.text('Final tartışması'), findsOneWidget);
    expect(find.text('Spoilersız'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('mesaj 1'), findsOneWidget);
    expect(find.text('mesaj 2'), findsOneWidget);
    // Başkasının mesajında kullanıcı adı görünür, kendi mesajımda görünmez.
    expect(find.text('@ayse'), findsOneWidget);
    expect(find.text('@ben'), findsNothing);
  });

  testWidgets('boş oda: boş durum metni', (tester) async {
    await pumpRoom(tester);
    expect(find.text('Henüz mesaj yok. İlk mesajı sen yaz.'), findsOneWidget);
  });

  testWidgets('akıştan gelen mesaj listeye eklenir, yazar tamamlanır', (
    tester,
  ) async {
    final repo = await pumpRoom(tester, messages: [testMessage(1)]);

    // Realtime'dan gelen satırda yazar bilgisi yok.
    repo.channel!.add(
      MessageInserted(
        RoomMessage(
          id: 50,
          roomId: 'r1',
          userId: 'u-new',
          body: 'canlı mesaj',
          createdAt: DateTime.utc(2026, 11, 1, 14),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('canlı mesaj'), findsOneWidget);
    expect(find.text('@yeni_kisi'), findsOneWidget);
    expect(repo.authorCalls, 1);
  });

  testWidgets('aynı id iki kez gelirse tek görünür', (tester) async {
    final repo = await pumpRoom(tester, messages: [testMessage(1)]);

    // İlk sorguda zaten olan mesaj kanaldan da gelir.
    repo.channel!.add(MessageInserted(testMessage(1)));
    // Yeni mesaj kanaldan iki kez gelir.
    repo.channel!.add(MessageInserted(testMessage(2)));
    repo.channel!.add(MessageInserted(testMessage(2)));
    await tester.pumpAndSettle();

    expect(find.text('mesaj 1'), findsOneWidget);
    expect(find.text('mesaj 2'), findsOneWidget);
  });

  testWidgets('gönderme: insert atılır, mesaj kanaldan bir kez düşer', (
    tester,
  ) async {
    final repo = await pumpRoom(tester, messages: [testMessage(1)]);

    await tester.enterText(find.byType(TextField), '  merhaba oda  ');
    await tester.pump(); // gönder düğmesi metne göre açılır
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pumpAndSettle();

    expect(repo.sent, ['merhaba oda']);
    expect(find.text('merhaba oda'), findsOneWidget);
    // Kutu temizlendi.
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('boşluktan ibaret mesaj gönderilemez', (tester) async {
    final repo = await pumpRoom(tester);

    await tester.enterText(find.byType(TextField), '    ');
    await tester.pump();
    final send = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.send),
    );
    expect(send.onPressed, isNull);
    expect(repo.sent, isEmpty);
  });

  testWidgets('silinen mesaj (DELETE olayı) listeden kalkar', (tester) async {
    final repo = await pumpRoom(
      tester,
      messages: [testMessage(1), testMessage(2)],
    );

    repo.channel!.add(const MessageDeleted(1));
    await tester.pumpAndSettle();

    expect(find.text('mesaj 1'), findsNothing);
    expect(find.text('mesaj 2'), findsOneWidget);
  });

  testWidgets('kendi mesajını uzun basıp silebilir', (tester) async {
    final repo = await pumpRoom(
      tester,
      messages: [
        testMessage(1),
        testMessage(2, userId: myId),
      ],
    );

    // Başkasının mesajında (oda sahibi değilim) menü açılmaz.
    await tester.longPress(find.text('mesaj 1'));
    await tester.pumpAndSettle();
    expect(find.text('Mesajı sil'), findsNothing);

    await tester.longPress(find.text('mesaj 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mesajı sil'));
    await tester.pumpAndSettle();

    expect(repo.deleted, [2]);
    expect(find.text('mesaj 2'), findsNothing);
  });

  testWidgets('kullanıcı yukarıdayken yeni mesaj yeri kaydırmaz, düğme çıkar', (
    tester,
  ) async {
    final repo = await pumpRoom(
      tester,
      messages: [for (var i = 1; i <= 40; i++) testMessage(i)],
    );

    // Parmağı aşağı sürüklemek eski mesajlara (yukarı) götürür.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.pumpAndSettle();

    final target = find.text('mesaj 34');
    expect(target, findsOneWidget);
    final before = tester.getTopLeft(target);

    repo.channel!.add(MessageInserted(testMessage(41)));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(target), before);
    expect(find.text('Yeni mesaj'), findsOneWidget);

    await tester.tap(find.text('Yeni mesaj'));
    await tester.pumpAndSettle();

    expect(find.text('mesaj 41').hitTestable(), findsOneWidget);
    expect(find.text('Yeni mesaj'), findsNothing);
  });

  testWidgets('en alttayken yeni mesaj gelince görünür kalır', (tester) async {
    final repo = await pumpRoom(
      tester,
      messages: [for (var i = 1; i <= 40; i++) testMessage(i)],
    );

    repo.channel!.add(MessageInserted(testMessage(41)));
    await tester.pumpAndSettle();

    expect(find.text('mesaj 41').hitTestable(), findsOneWidget);
    expect(find.text('Yeni mesaj'), findsNothing);
  });

  testWidgets('boş odaya gelen ilk mesajlar ekranda görünür', (tester) async {
    final repo = await pumpRoom(tester);

    repo.channel!.add(MessageInserted(testMessage(1)));
    await tester.pumpAndSettle();
    repo.channel!.add(MessageInserted(testMessage(2)));
    await tester.pumpAndSettle();

    expect(find.text('mesaj 1'), findsOneWidget);
    // hitTestable: ekran dışında kalan (çizilmiş ama görünmeyen) değil.
    expect(find.text('mesaj 2').hitTestable(), findsOneWidget);
  });

  testWidgets('ekran kapanınca kanal kapatılır', (tester) async {
    final repo = await pumpRoom(tester, messages: [testMessage(1)]);
    expect(repo.channelClosed, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    expect(repo.channelClosed, isTrue);
  });

  testWidgets('kanal yeniden bağlanınca kaçan mesajlar sorgulanır', (
    tester,
  ) async {
    final repo = await pumpRoom(tester, messages: [testMessage(1)]);
    expect(find.text('Canlı bağlantı kuruluyor…'), findsOneWidget);

    // İlk bağlantı: ilk sorgu ile abonelik arası boşluk kapatılır.
    repo.channel!.add(const ChannelStatusChanged(live: true));
    await tester.pumpAndSettle();
    expect(find.text('Canlı bağlantı kuruluyor…'), findsNothing);
    expect(repo.sinceCalls, 1);

    // Bağlantı koptu; bu sırada mesaj 2 ve 3 yazıldı.
    repo.channel!.add(const ChannelStatusChanged(live: false));
    await tester.pumpAndSettle();
    expect(find.text('Canlı bağlantı kuruluyor…'), findsOneWidget);
    repo.missedMessages = [testMessage(2), testMessage(3)];

    // Geri geldi: kaçanlar sorguyla alınır.
    repo.channel!.add(const ChannelStatusChanged(live: true));
    await tester.pumpAndSettle();
    expect(repo.sinceCalls, 2);
    expect(find.text('mesaj 2'), findsOneWidget);
    expect(find.text('mesaj 3'), findsOneWidget);
  });
}
