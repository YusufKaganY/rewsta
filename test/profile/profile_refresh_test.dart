import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/feed/providers.dart';
import 'package:rewsta/features/feed/widgets/post_list.dart';
import 'package:rewsta/features/profile/models/profile.dart';
import 'package:rewsta/features/profile/providers.dart';
import 'package:rewsta/features/profile/screens/profile_screen.dart';
import 'package:rewsta/features/ratings/providers.dart';
import 'package:rewsta/features/ratings/widgets/rating_section.dart';
import 'package:rewsta/features/trending/data/trending_repository.dart';
import 'package:rewsta/features/trending/models/trending_models.dart';
import 'package:rewsta/features/trending/providers.dart';

import '../feed/fakes.dart' show FakeFeedRepository, testPost;
import '../ratings/rating_flow_test.dart' show FakeRatingsRepository;
import 'test_helpers.dart';

// Sunucudaki değerler test sırasında değiştirilebilir.
class ChangingProfileRepository extends FakeProfileRepository {
  int ratingCount = 3;
  int followingCount = 5;
  List<ProfileRating> ratings = [];

  @override
  Future<ProfileStats> fetchStats(String userId) async => ProfileStats(
    followers: 10,
    following: followingCount,
    ratings: ratingCount,
    posts: 2,
  );

  @override
  Future<List<ProfileRating>> fetchRatings(String userId) async => ratings;
}

class CountingTaste implements TrendingRepository {
  int calls = 0;

  @override
  Future<TasteMatch> tasteMatch(String otherUserId) async {
    calls++;
    return const TasteMatch(commonCount: 5, matchPercent: 80);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

ProfileRating rating(String title) => ProfileRating.fromMap({
  'score': 9,
  'contents': {
    'tmdb_id': 1,
    'media_type': 'movie',
    'title': title,
    'poster_path': null,
  },
});

void main() {
  late ChangingProfileRepository repo;
  late CountingTaste taste;
  late FakeFeedRepository feed;

  setUp(() {
    repo = ChangingProfileRepository();
    taste = CountingTaste();
    feed = FakeFeedRepository();
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
    // Varsayılan test ekranı yatay ve kısa; telefon gibi dik bir ekran kurulur.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileRepositoryProvider.overrideWithValue(repo),
          trendingRepositoryProvider.overrideWithValue(taste),
          feedRepositoryProvider.overrideWithValue(feed),
          ratingsRepositoryProvider.overrideWithValue(FakeRatingsRepository()),
          currentUserProvider.overrideWithValue(fakeUser(myId)),
        ],
        child: MaterialApp(home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

  group('aşağı çekince yenilenir', () {
    testWidgets('liste boşken', (tester) async {
      await pump(tester, const ProfileScreen(userId: otherId));
      expect(taste.calls, 1);

      repo
        ..ratingCount = 4
        ..ratings = [rating('Dune')];
      await tester.fling(find.text('@baskasi'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(find.text('4'), findsOneWidget);
      expect(find.text('Dune'), findsOneWidget);
      expect(taste.calls, 2);
    });

    testWidgets('liste doluyken listenin üstünden', (tester) async {
      repo.ratings = [for (var i = 0; i < 30; i++) rating('Film $i')];
      await pump(tester, const ProfileScreen(userId: myId));

      repo.ratingCount = 4;
      await tester.fling(find.text('Film 0'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(find.text('4'), findsOneWidget);
    });
  });

  testWidgets('puan kaydedince açık profil yenilenir, ekran boşalmaz', (
    tester,
  ) async {
    await pump(
      tester,
      Scaffold(
        body: Column(
          children: [
            const Expanded(child: ProfileScreen(userId: otherId)),
            Expanded(
              child: SingleChildScrollView(
                child: RatingSection(
                  contentId: 42,
                  ensureContentId: () async => 42,
                  onContentCreated: () {},
                ),
              ),
            ),
          ],
        ),
      ),
    );
    repo.ratings = [rating('Dune')];

    await tester.tap(find.byKey(const ValueKey('score-7')));
    await tester.pump();
    await tester.ensureVisible(find.text('Kaydet'));
    await tester.tap(find.text('Kaydet'));
    await tester.pump();
    // Yenileme sürerken eski içerik ekranda kalır.
    expect(find.text('@baskasi'), findsOneWidget);
    await tester.pumpAndSettle();

    expect(find.text('Dune'), findsOneWidget);
    expect(taste.calls, 2);
  });

  testWidgets('gönderi silinince profil sayaçları yeniden okunur', (
    tester,
  ) async {
    feed.posts = [testPost(userId: myId)];
    await pump(
      tester,
      Scaffold(
        body: PostList(provider: allFeedProvider, emptyMessage: 'boş'),
      ),
    );
    final container = containerOf(tester);
    await container.read(profileProvider(myId).future);

    repo.ratingCount = 8;
    await tester.tap(find.byTooltip('Gönderi menüsü'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil').last);
    await tester.pumpAndSettle();

    final summary = await container.read(profileProvider(myId).future);
    expect(summary.stats.ratings, 8);
  });

  testWidgets('takip edince kendi profilimdeki takip sayısı yenilenir', (
    tester,
  ) async {
    await pump(tester, const ProfileScreen(userId: otherId));
    final container = containerOf(tester);
    final before = await container.read(profileProvider(myId).future);
    expect(before.stats.following, 5);

    repo.followingCount = 6;
    await tester.tap(find.text('Takip et'));
    await tester.pumpAndSettle();

    // Bakılan profil iyimser halini korur, kendi profilim sunucudan gelir.
    expect(find.text('Takibi bırak'), findsOneWidget);
    final after = await container.read(profileProvider(myId).future);
    expect(after.stats.following, 6);
  });
}
