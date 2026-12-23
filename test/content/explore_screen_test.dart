import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/content/data/content_repository.dart';
import 'package:rewsta/features/content/data/tmdb_api.dart';
import 'package:rewsta/features/content/models/content_models.dart';
import 'package:rewsta/features/content/providers.dart';
import 'package:rewsta/features/content/widgets/trending_placeholder.dart';
import 'package:rewsta/features/trending/screens/explore_screen.dart';

class FakeContentRepository implements ContentRepository {
  FakeContentRepository({this.error});

  final TmdbException? error;
  final List<String> queries = [];

  @override
  Future<List<ContentSummary>> search(String query) async {
    queries.add(query);
    if (error != null) throw error!;
    return const [
      ContentSummary(
        tmdbId: 1,
        mediaType: 'movie',
        isAnime: false,
        title: 'Başlangıç',
        releaseYear: 2010,
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Future<void> pumpExplore(WidgetTester tester, FakeContentRepository repo) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [contentRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: ExploreScreen()),
    ),
  );
}

void main() {
  testWidgets('kutu boşken trend yer tutucusu görünür, arama yapılmaz', (
    tester,
  ) async {
    final repo = FakeContentRepository();
    await pumpExplore(tester, repo);

    expect(find.byType(TrendingPlaceholder), findsOneWidget);
    expect(repo.queries, isEmpty);
  });

  testWidgets('yazmayı bırakınca 400 ms sonra tek arama yapar', (tester) async {
    final repo = FakeContentRepository();
    await pumpExplore(tester, repo);

    await tester.enterText(find.byType(TextField), 'ba');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(find.byType(TextField), 'baş');
    await tester.pump(const Duration(milliseconds: 200));
    expect(repo.queries, isEmpty); // sayaç sıfırlandı, henüz aranmadı

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(repo.queries, ['baş']);
    expect(find.text('Başlangıç'), findsOneWidget);
    expect(find.text('Film · 2010'), findsOneWidget);
  });

  testWidgets('TMDB hatası ekranda mesaj ve tekrar dene ile görünür', (
    tester,
  ) async {
    final repo = FakeContentRepository(
      error: const TmdbException('TMDB anahtarı eksik.'),
    );
    await pumpExplore(tester, repo);

    await tester.enterText(find.byType(TextField), 'x');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    expect(find.text('TMDB anahtarı eksik.'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
  });
}
