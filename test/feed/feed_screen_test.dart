import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/feed/providers.dart';
import 'package:rewsta/features/feed/screens/feed_screen.dart';

import 'fakes.dart';

Widget app(FakeFeedRepository repo) {
  return ProviderScope(
    overrides: [
      feedRepositoryProvider.overrideWithValue(repo),
      authRepositoryProvider.overrideWithValue(
        FakeAuthRepository(testUser('u1')),
      ),
    ],
    child: const MaterialApp(home: FeedScreen()),
  );
}

void main() {
  testWidgets('yüklenirken gösterge çıkar', (tester) async {
    final repo = FakeFeedRepository()..pending = Completer();
    await tester.pumpWidget(app(repo));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('gönderi yoksa boş durum çıkar', (tester) async {
    final repo = FakeFeedRepository();
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();

    expect(find.textContaining('Henüz gönderi yok'), findsOneWidget);
  });

  testWidgets('gönderiler listelenir', (tester) async {
    final repo = FakeFeedRepository()
      ..posts = [
        testPost(id: 2, body: 'ikinci gönderi', contentTitle: 'The Matrix'),
        testPost(id: 1, body: 'birinci gönderi', likeCount: 4),
      ];
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();

    expect(find.text('ikinci gönderi'), findsOneWidget);
    expect(find.text('birinci gönderi'), findsOneWidget);
    expect(find.text('The Matrix'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('@ayse'), findsNWidgets(2));
  });

  testWidgets('hata olursa tekrar dene ile düzelir', (tester) async {
    final repo = FakeFeedRepository()..fetchError = Exception('ağ yok');
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();

    expect(find.text('Tekrar dene'), findsOneWidget);

    repo
      ..fetchError = null
      ..posts = [testPost(body: 'geldi')];
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('geldi'), findsOneWidget);
  });

  testWidgets('kendi gönderimde menü var, başkasınınkinde yok', (tester) async {
    final repo = FakeFeedRepository()
      ..posts = [
        testPost(id: 1, userId: 'u1', body: 'benim'),
        testPost(id: 2, userId: 'u2', body: 'başkası'),
      ];
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Gönderi menüsü'), findsOneWidget);
  });

  testWidgets('beğeni düğmesine basınca sayı hemen artar', (tester) async {
    final repo = FakeFeedRepository()..posts = [testPost(likeCount: 2)];
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Beğen'));
    await tester.pumpAndSettle();

    expect(find.text('3'), findsOneWidget);
    expect(repo.likeCalls, [1]);
  });
}
