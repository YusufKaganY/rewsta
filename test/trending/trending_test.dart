import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/content/widgets/trending_placeholder.dart';
import 'package:rewsta/features/profile/widgets/taste_match_card.dart';
import 'package:rewsta/features/ratings/models/rating_models.dart';
import 'package:rewsta/features/ratings/providers.dart';
import 'package:rewsta/features/trending/data/trending_repository.dart';
import 'package:rewsta/features/trending/models/trending_models.dart';
import 'package:rewsta/features/trending/providers.dart';

// Supabase'e bağlanmayan sahte repository; çağrılan hours değerlerini tutar.
class FakeTrendingRepository implements TrendingRepository {
  FakeTrendingRepository({
    this.contents = const [],
    this.rooms = const [],
    this.taste = const TasteMatch(commonCount: 0),
    this.fail = false,
  });

  List<TrendingContent> contents;
  List<ActiveRoom> rooms;
  TasteMatch taste;
  bool fail;
  final List<int> hoursCalls = [];

  @override
  Future<List<TrendingContent>> trendingContents({required int hours}) async {
    hoursCalls.add(hours);
    if (fail) throw Exception('ağ hatası');
    return contents;
  }

  @override
  Future<List<ActiveRoom>> activeRooms() async {
    if (fail) throw Exception('ağ hatası');
    return rooms;
  }

  @override
  Future<TasteMatch> tasteMatch(String otherUserId) async {
    if (fail) throw Exception('ağ hatası');
    return taste;
  }
}

const dark = TrendingContent(
  id: 1,
  tmdbId: 70523,
  mediaType: 'tv',
  isAnime: false,
  title: 'Dark',
  score: 42,
);

ActiveRoom room({int? season, int? episode}) => ActiveRoom(
  id: 'r1',
  contentId: 1,
  ownerId: 'owner',
  title: 'Final konuşması',
  spoilerSeason: season,
  spoilerEpisode: episode,
  lastMessageAt: DateTime(2026),
  messageCount: 17,
  contentTitle: 'Dark',
  mediaType: 'tv',
  tmdbId: 70523,
);

void main() {
  group('modeller', () {
    test('TrendingContent.fromMap çözer, anime etiketi önceliklidir', () {
      final c = TrendingContent.fromMap({
        'id': 3,
        'tmdb_id': 1535,
        'media_type': 'tv',
        'is_anime': true,
        'title': 'Death Note',
        'poster_path': '/a.jpg',
        'release_year': 2006,
        'score': 9,
      });
      expect(c.title, 'Death Note');
      expect(c.score, 9);
      expect(c.releaseYear, 2006);
      expect(c.typeLabel, 'Anime');
      expect(dark.typeLabel, 'Dizi');
    });

    test('ActiveRoom.fromMap çözer ve Room üretir', () {
      final r = ActiveRoom.fromMap({
        'id': 'r1',
        'content_id': 5,
        'owner_id': 'o',
        'title': 'Oda',
        'spoiler_season': 2,
        'spoiler_episode': 5,
        'last_message_at': '2026-01-01T10:00:00+00:00',
        'message_count': 12,
        'content_title': 'Inception',
        'poster_path': null,
        'media_type': 'movie',
        'tmdb_id': 27205,
      });
      expect(r.messageCount, 12);
      expect(r.isMovie, isTrue);
      final room = r.toRoom();
      expect(room.contentId, 5);
      expect(room.spoilerSeason, 2);
      expect(room.isSpoilerFree, isFalse);
    });

    test('TasteMatch.fromMap null yüzdeyi korur', () {
      final m = TasteMatch.fromMap({'common_count': 2, 'match_percent': null});
      expect(m.commonCount, 2);
      expect(m.matchPercent, isNull);
    });
  });

  group('trend alanı', () {
    Future<void> pump(
      WidgetTester tester,
      FakeTrendingRepository repo, {
      WatchProgress? progress,
    }) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: TrendingPlaceholder()),
          ),
          GoRoute(
            path: '/content/:mediaType/:tmdbId',
            builder: (_, s) =>
                Scaffold(body: Text('İÇERİK ${s.pathParameters['tmdbId']}')),
          ),
          GoRoute(
            path: '/room/:roomId',
            builder: (_, s) =>
                Scaffold(body: Text('ODA ${s.pathParameters['roomId']}')),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trendingRepositoryProvider.overrideWithValue(repo),
            currentUserProvider.overrideWithValue(null),
            watchProgressProvider.overrideWith((ref, contentId) => progress),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('dolu liste: sıra, başlık, tür ve skor görünür', (
      tester,
    ) async {
      await pump(
        tester,
        FakeTrendingRepository(contents: [dark], rooms: [room()]),
      );
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('Dizi'), findsOneWidget);
      expect(find.text('42 puan'), findsOneWidget);
      expect(find.text('Final konuşması'), findsOneWidget);
      expect(find.textContaining('17 mesaj'), findsOneWidget);
    });

    testWidgets('dokununca içerik sayfasına gider', (tester) async {
      await pump(tester, FakeTrendingRepository(contents: [dark]));
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(find.text('İÇERİK 70523'), findsOneWidget);
    });

    testWidgets('ikisi de boşsa yeni uygulama boş durumu çıkar', (
      tester,
    ) async {
      await pump(tester, FakeTrendingRepository());
      expect(
        find.text('Henüz hareket yok. Bir içerik ara, puan ver ya da oda aç.'),
        findsOneWidget,
      );
    });

    testWidgets('hata olunca hata görünümü ve Tekrar dene çıkar', (
      tester,
    ) async {
      final repo = FakeTrendingRepository(fail: true);
      await pump(tester, repo);
      expect(find.text('Popüler içerikler yüklenemedi.'), findsOneWidget);
      expect(find.text('Aktif odalar yüklenemedi.'), findsOneWidget);

      repo.fail = false;
      repo.contents = [dark];
      await tester.tap(find.text('Tekrar dene').first);
      await tester.pumpAndSettle();
      expect(find.text('Dark'), findsOneWidget);
    });

    testWidgets('aralık değişince RPC 168 saatle çağrılır', (tester) async {
      final repo = FakeTrendingRepository(contents: [dark]);
      await pump(tester, repo);
      expect(repo.hoursCalls, [24]);

      await tester.tap(find.text('7 gün'));
      await tester.pumpAndSettle();
      expect(repo.hoursCalls, [24, 168]);
    });

    testWidgets('aktif odaya dokununca spoiler uyarısı çıkar, Vazgeç girmez', (
      tester,
    ) async {
      await pump(
        tester,
        FakeTrendingRepository(rooms: [room(season: 2, episode: 5)]),
        progress: const WatchProgress(season: 1, episode: 3),
      );
      await tester.tap(find.text('Final konuşması'));
      await tester.pumpAndSettle();
      expect(find.text('Spoiler uyarısı'), findsOneWidget);

      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(find.text('ODA r1'), findsNothing);

      await tester.tap(find.text('Final konuşması'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yine de gir'));
      await tester.pumpAndSettle();
      expect(find.text('ODA r1'), findsOneWidget);
    });

    testWidgets('spoilersız odada uyarı çıkmadan girilir', (tester) async {
      await pump(tester, FakeTrendingRepository(rooms: [room()]));
      await tester.tap(find.text('Final konuşması'));
      await tester.pumpAndSettle();
      expect(find.text('Spoiler uyarısı'), findsNothing);
      expect(find.text('ODA r1'), findsOneWidget);
    });
  });

  group('zevk uyumu kartı', () {
    Future<void> pumpCard(
      WidgetTester tester,
      FakeTrendingRepository repo,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            trendingRepositoryProvider.overrideWithValue(repo),
            currentUserProvider.overrideWithValue(null),
          ],
          child: const MaterialApp(
            home: Scaffold(body: TasteMatchCard(userId: 'u2')),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('yüzde, ortak sayı ve yorum görünür', (tester) async {
      await pumpCard(
        tester,
        FakeTrendingRepository(
          taste: const TasteMatch(commonCount: 7, matchPercent: 85),
        ),
      );
      expect(find.text('%85'), findsOneWidget);
      expect(find.textContaining('Zevkleriniz çok benzer'), findsOneWidget);
      expect(find.textContaining('7 ortak içerik'), findsOneWidget);
    });

    testWidgets('yüzde null ise yetersiz ortak puan yazar', (tester) async {
      await pumpCard(
        tester,
        FakeTrendingRepository(taste: const TasteMatch(commonCount: 2)),
      );
      expect(
        find.text('Uyum için en az 3 ortak puan gerekli (şu an 2)'),
        findsOneWidget,
      );
    });

    testWidgets('hata olunca sade mesaj gösterir', (tester) async {
      await pumpCard(tester, FakeTrendingRepository(fail: true));
      expect(find.text('Zevk uyumu şu an hesaplanamadı.'), findsOneWidget);
    });

    testWidgets('bilgi penceresi açılır', (tester) async {
      await pumpCard(
        tester,
        FakeTrendingRepository(
          taste: const TasteMatch(commonCount: 7, matchPercent: 40),
        ),
      );
      await tester.tap(find.byIcon(Icons.info_outline));
      await tester.pumpAndSettle();
      expect(find.text('Zevk uyumu'), findsOneWidget);
    });
  });
}
