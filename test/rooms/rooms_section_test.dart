import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/content/widgets/content_rooms_section.dart';
import 'package:rewsta/features/ratings/models/rating_models.dart';
import 'package:rewsta/features/ratings/providers.dart';
import 'package:rewsta/features/rooms/providers.dart';

import 'fakes.dart';

void main() {
  // İçerik sayfasındaki oda listesini gerçek bir router içinde kurar; odaya
  // girilince basit bir "ODA <id>" sayfası açılır.
  Future<void> pumpSection(
    WidgetTester tester, {
    required WatchProgress? progress,
    int? contentId = 7,
  }) async {
    final repo = FakeRoomsRepository()
      ..rooms = [
        testRoom(id: 'spoiler', title: 'Sezon 2 finali', season: 2, episode: 5),
        testRoom(id: 'free', title: 'Genel sohbet'),
        testRoom(
          id: 'mine',
          title: 'Benim odam',
          ownerId: myId,
          season: 3,
          episode: 1,
        ),
      ];
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: ListView(
              children: [
                ContentRoomsSection(
                  contentId: contentId,
                  mediaType: 'tv',
                  tmdbId: 70523,
                  title: 'Dark',
                  seasonEpisodeCounts: const {1: 10, 2: 8, 3: 8},
                ),
              ],
            ),
          ),
        ),
        GoRoute(
          path: '/room/:roomId',
          builder: (context, state) =>
              Scaffold(body: Text('ODA ${state.pathParameters['roomId']}')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          roomsRepositoryProvider.overrideWithValue(repo),
          ratingsRepositoryProvider.overrideWithValue(
            FakeProgressRepository(progress),
          ),
          currentUserProvider.overrideWithValue(fakeUser(myId)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('liste: başlık, spoiler etiketi ve sahibi görünür', (
    tester,
  ) async {
    await pumpSection(tester, progress: null);

    expect(find.text('Sezon 2 finali'), findsOneWidget);
    expect(find.text("S2 B5'e kadar"), findsOneWidget);
    expect(find.text('Spoilersız'), findsOneWidget);
    expect(find.textContaining('@ayse'), findsNWidgets(2));
  });

  testWidgets('içerik contents\'te yoksa "henüz oda yok" ve oda aç', (
    tester,
  ) async {
    await pumpSection(tester, progress: null, contentId: null);

    expect(find.text('Henüz oda yok. İlk odayı sen aç.'), findsOneWidget);
    expect(find.text('Oda aç'), findsOneWidget);
  });

  testWidgets('geride olan kullanıcıya uyarı çıkar; Vazgeç girmez', (
    tester,
  ) async {
    await pumpSection(
      tester,
      progress: const WatchProgress(season: 1, episode: 3),
    );

    await tester.tap(find.text('Sezon 2 finali'));
    await tester.pumpAndSettle();

    expect(find.text('Spoiler uyarısı'), findsOneWidget);
    expect(find.text("Oda seviyesi: S2 B5'e kadar"), findsOneWidget);
    expect(find.text('Senin yerin: S1 B3'), findsOneWidget);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.text('ODA spoiler'), findsNothing);
  });

  testWidgets('uyarıda "Yine de gir" odaya girer', (tester) async {
    await pumpSection(tester, progress: null);

    await tester.tap(find.text('Sezon 2 finali'));
    await tester.pumpAndSettle();
    expect(find.text('Senin yerin: İlerleme işaretlemedin'), findsOneWidget);

    await tester.tap(find.text('Yine de gir'));
    await tester.pumpAndSettle();
    expect(find.text('ODA spoiler'), findsOneWidget);
  });

  testWidgets('ilerisinde olan kullanıcıya uyarı çıkmaz', (tester) async {
    await pumpSection(
      tester,
      progress: const WatchProgress(season: 2, episode: 6),
    );

    await tester.tap(find.text('Sezon 2 finali'));
    await tester.pumpAndSettle();

    expect(find.text('Spoiler uyarısı'), findsNothing);
    expect(find.text('ODA spoiler'), findsOneWidget);
  });

  testWidgets('spoilersız odada uyarı çıkmaz', (tester) async {
    await pumpSection(tester, progress: null);

    await tester.tap(find.text('Genel sohbet'));
    await tester.pumpAndSettle();

    expect(find.text('Spoiler uyarısı'), findsNothing);
    expect(find.text('ODA free'), findsOneWidget);
  });

  testWidgets('kendi açtığın odada uyarı çıkmaz', (tester) async {
    await pumpSection(tester, progress: null);

    await tester.tap(find.text('Benim odam'));
    await tester.pumpAndSettle();

    expect(find.text('Spoiler uyarısı'), findsNothing);
    expect(find.text('ODA mine'), findsOneWidget);
  });
}
