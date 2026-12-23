import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/feed/providers.dart';
import 'package:rewsta/features/feed/screens/new_post_screen.dart';

import 'fakes.dart';

Future<void> pumpNewPost(
  WidgetTester tester,
  FakeFeedRepository repo, {
  int? contentId,
  String? title,
}) async {
  // context.pop() go_router ister; bu yüzden küçük bir yönlendirici kurulur.
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: TextButton(
            onPressed: () => context.push('/new'),
            child: const Text('aç'),
          ),
        ),
      ),
      GoRoute(
        path: '/new',
        builder: (context, state) =>
            NewPostScreen(contentId: contentId, contentTitle: title),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [feedRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.tap(find.text('aç'));
  await tester.pumpAndSettle();
}

bool shareEnabled(WidgetTester tester) {
  final button = tester.widget<TextButton>(
    find.widgetWithText(TextButton, 'Paylaş'),
  );
  return button.onPressed != null;
}

void main() {
  testWidgets('boş metinle paylaşılamaz', (tester) async {
    final repo = FakeFeedRepository();
    await pumpNewPost(tester, repo);

    expect(shareEnabled(tester), isFalse);

    // Yalnızca boşluk da boş sayılır (sunucu kuralıyla aynı).
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(shareEnabled(tester), isFalse);
    expect(repo.created, isEmpty);
  });

  testWidgets('en çok 500 karakter girilir', (tester) async {
    final repo = FakeFeedRepository();
    await pumpNewPost(tester, repo);

    await tester.enterText(find.byType(TextField), 'a' * 501);
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text.length, 500);
    expect(find.text('500/500'), findsOneWidget);
    expect(shareEnabled(tester), isTrue);
  });

  testWidgets('metin yazılınca paylaşılır ve ekran kapanır', (tester) async {
    final repo = FakeFeedRepository();
    await pumpNewPost(tester, repo, contentId: 12, title: 'The Matrix');

    expect(find.text('The Matrix'), findsOneWidget);

    await tester.enterText(find.byType(TextField), ' merhaba ');
    await tester.pump();
    await tester.tap(find.text('Paylaş'));
    await tester.pumpAndSettle();

    expect(repo.created.single.body, 'merhaba');
    expect(repo.created.single.contentId, 12);
    expect(find.text('aç'), findsOneWidget);
  });

  testWidgets('etiket çipi kaldırılırsa içerik gönderilmez', (tester) async {
    final repo = FakeFeedRepository();
    await pumpNewPost(tester, repo, contentId: 12, title: 'The Matrix');

    await tester.tap(
      find
          .descendant(
            of: find.byType(InputChip),
            matching: find.byType(Icon),
          )
          .last,
    );
    await tester.pump();
    expect(find.text('The Matrix'), findsNothing);

    await tester.enterText(find.byType(TextField), 'etiketsiz');
    await tester.pump();
    await tester.tap(find.text('Paylaş'));
    await tester.pumpAndSettle();

    expect(repo.created.single.contentId, isNull);
  });
}
