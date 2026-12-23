import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/features/profile/models/profile.dart';
import 'package:rewsta/features/profile/screens/profile_screen.dart';

import 'test_helpers.dart';

void main() {
  group('modeller', () {
    test('Profile.fromMap alanları çözer, boş alanlara varsayılan verir', () {
      final profile = Profile.fromMap({
        'id': 'u1',
        'username': 'ali',
        'display_name': 'Ali',
        'bio': null,
        'avatar_url': null,
      });
      expect(profile.username, 'ali');
      expect(profile.displayName, 'Ali');
      expect(profile.bio, '');
      expect(profile.avatarUrl, isNull);
    });

    test('ProfileStats.fromMap sayaçları çözer', () {
      final stats = ProfileStats.fromMap({
        'followers': 4,
        'following': 3,
        'ratings': 2,
        'posts': 1,
      });
      expect(
        [stats.followers, stats.following, stats.ratings, stats.posts],
        [4, 3, 2, 1],
      );
    });

    test('ProfileRating.fromMap içerik join\'ini çözer', () {
      final rating = ProfileRating.fromMap({
        'score': 9,
        'contents': {
          'tmdb_id': 603,
          'media_type': 'movie',
          'title': 'The Matrix',
          'poster_path': '/a.jpg',
        },
      });
      expect(rating.score, 9);
      expect(rating.tmdbId, 603);
      expect(rating.mediaType, 'movie');
      expect(rating.title, 'The Matrix');
    });

    test('takip durumu değişince takipçi sayısı da değişir', () {
      final summary = ProfileSummary(
        profile: const Profile(
          id: 'u',
          username: 'u',
          displayName: 'U',
          bio: '',
        ),
        stats: const ProfileStats(
          followers: 10,
          following: 0,
          ratings: 0,
          posts: 0,
        ),
        isFollowing: false,
      );
      expect(summary.withFollowing(true).stats.followers, 11);
      expect(summary.withFollowing(false).stats.followers, 10);
    });
  });

  group('profil ekranı', () {
    testWidgets('kendi profilinde düzenle ve çıkış var, takip düğmesi yok', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const ProfileScreen(userId: myId),
          FakeProfileRepository(),
          loggedInAs: myId,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Profili düzenle'), findsOneWidget);
      expect(find.text('Çıkış yap'), findsOneWidget);
      expect(find.text('Takip et'), findsNothing);
      expect(find.text('Takibi bırak'), findsNothing);
      expect(find.text('Mesaj at'), findsNothing);
      expect(find.text('@ben'), findsOneWidget);
      expect(find.text('Puanlar'), findsOneWidget);
      expect(find.text('Gönderiler'), findsOneWidget);
    });

    testWidgets('başkasının profilinde takip ve mesaj var, düzenle yok', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const ProfileScreen(userId: otherId),
          FakeProfileRepository(),
          loggedInAs: myId,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Takip et'), findsOneWidget);
      expect(find.text('Mesaj at'), findsOneWidget);
      expect(find.text('Profili düzenle'), findsNothing);
      expect(find.text('Çıkış yap'), findsNothing);
    });
  });

  group('takip et / bırak', () {
    testWidgets('iyimser: sunucu cevap vermeden düğme ve sayaç değişir', (
      tester,
    ) async {
      final repo = FakeProfileRepository()..followGate = Completer<void>();
      await tester.pumpWidget(
        wrap(const ProfileScreen(userId: otherId), repo, loggedInAs: myId),
      );
      await tester.pumpAndSettle();
      expect(find.text('10'), findsOneWidget);

      await tester.tap(find.text('Takip et'));
      await tester.pump();

      // İstek hâlâ bekliyor ama ekran şimdiden güncel.
      expect(repo.followCalls, 1);
      expect(find.text('Takibi bırak'), findsOneWidget);
      expect(find.text('11'), findsOneWidget);

      repo.followGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Takibi bırak'), findsOneWidget);
      expect(find.text('11'), findsOneWidget);
    });

    testWidgets('takibi bırakınca sayaç azalır', (tester) async {
      final repo = FakeProfileRepository(following: true);
      await tester.pumpWidget(
        wrap(const ProfileScreen(userId: otherId), repo, loggedInAs: myId),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Takibi bırak'));
      await tester.pumpAndSettle();

      expect(repo.unfollowCalls, 1);
      expect(find.text('Takip et'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
    });

    testWidgets('hata olursa eski duruma döner ve uyarı gösterir', (
      tester,
    ) async {
      final repo = FakeProfileRepository(followError: true);
      await tester.pumpWidget(
        wrap(const ProfileScreen(userId: otherId), repo, loggedInAs: myId),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Takip et'));
      await tester.pumpAndSettle();

      expect(repo.followCalls, 1);
      expect(find.text('Takip et'), findsOneWidget);
      expect(find.text('Takibi bırak'), findsNothing);
      expect(find.text('10'), findsOneWidget);
      expect(
        find.text('İşlem tamamlanamadı. İnternetini kontrol et.'),
        findsOneWidget,
      );
    });
  });
}
