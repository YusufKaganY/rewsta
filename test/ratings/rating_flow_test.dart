import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/ratings/data/ratings_repository.dart';
import 'package:rewsta/features/ratings/models/rating_models.dart';
import 'package:rewsta/features/ratings/providers.dart';
import 'package:rewsta/features/ratings/widgets/rating_section.dart';

// Bellekte çalışan sahte repository: Supabase'e bağlanmaz.
class FakeRatingsRepository implements RatingsRepository {
  final Map<int, MyRating> mine = {}; // contentId -> kendi puanım

  @override
  Future<MyRating?> fetchMyRating(String userId, int contentId) async =>
      mine[contentId];

  @override
  Future<void> saveRating({
    required String userId,
    required int contentId,
    required int score,
    String? review,
  }) async {
    final text = review?.trim();
    mine[contentId] = MyRating(
      score: score,
      review: (text == null || text.isEmpty) ? null : text,
    );
  }

  @override
  Future<void> deleteRating(String userId, int contentId) async {
    mine.remove(contentId);
  }

  @override
  Future<ContentStats> fetchStats(int contentId) async {
    final r = mine[contentId];
    if (r == null) return const ContentStats();
    return ContentStats(average: r.score.toDouble(), count: 1);
  }

  @override
  Future<List<ReviewItem>> fetchReviews(int contentId) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

// İçerik "contents'te yok" durumunu taklit eder: id ilk kaydetmede oluşur,
// tıpkı gerçek ekrandaki _ensureContentId gibi.
class Harness extends StatefulWidget {
  const Harness({super.key});

  @override
  State<Harness> createState() => _HarnessState();
}

class _HarnessState extends State<Harness> {
  int? contentId;
  int upsertCalls = 0;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: RatingSection(
        contentId: contentId,
        ensureContentId: () async {
          upsertCalls++;
          return 42;
        },
        onContentCreated: () => setState(() => contentId = 42),
      ),
    );
  }
}

void main() {
  final user = User(
    id: 'u1',
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: DateTime(2026).toIso8601String(),
  );

  Future<FakeRatingsRepository> pumpHarness(WidgetTester tester) async {
    final repo = FakeRatingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ratingsRepositoryProvider.overrideWithValue(repo),
          currentUserProvider.overrideWithValue(user),
        ],
        child: const MaterialApp(home: Scaffold(body: Harness())),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('içerik contents\'te yokken "Henüz puan yok" gösterir', (
    tester,
  ) async {
    await pumpHarness(tester);

    expect(find.text('Henüz puan yok'), findsOneWidget);
    // Puan seçilmeden Kaydet kapalıdır.
    final save = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(save.onPressed, isNull);
  });

  testWidgets('puan ver, güncelle, sil', (tester) async {
    final repo = await pumpHarness(tester);

    // 1) İlk puan: içerik de bu sırada oluşturulur.
    await tester.tap(find.byKey(const ValueKey('score-7')));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Güzeldi');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(repo.mine[42]?.score, 7);
    expect(repo.mine[42]?.review, 'Güzeldi');
    expect(find.text('7.0 / 10  (1 puan)'), findsOneWidget);
    expect(find.text('Güncelle'), findsOneWidget);

    // 2) Güncelle.
    await tester.tap(find.byKey(const ValueKey('score-9')));
    await tester.pump();
    await tester.tap(find.text('Güncelle'));
    await tester.pumpAndSettle();

    expect(repo.mine[42]?.score, 9);
    expect(find.text('9.0 / 10  (1 puan)'), findsOneWidget);

    // 3) Sil.
    await tester.tap(find.text('Puanı sil'));
    await tester.pumpAndSettle();

    expect(repo.mine, isEmpty);
    expect(find.text('Henüz puan yok'), findsOneWidget);
    expect(find.text('Kaydet'), findsOneWidget);
  });
}
