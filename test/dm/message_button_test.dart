import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/dm/providers.dart';
import 'package:rewsta/features/profile/widgets/message_button.dart';

import 'fakes.dart';

void main() {
  // Düğme bir sayfada; /messages/:id rotası açılan id'yi yazar.
  Future<void> pumpButton(WidgetTester tester, FakeDmRepository repo) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: Center(child: MessageButton(userId: otherId)),
          ),
        ),
        GoRoute(
          path: '/messages/:conversationId',
          builder: (_, state) => Scaffold(
            body: Text('sohbet ${state.pathParameters['conversationId']}'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dmRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('başarıda konuşmanın rotasına gider', (tester) async {
    final repo = FakeDmRepository();
    await pumpButton(tester, repo);

    await tester.tap(find.text('Mesaj at'));
    await tester.pumpAndSettle();

    expect(repo.openedWith, [otherId]);
    expect(find.text('sohbet c-$otherId'), findsOneWidget);
  });

  testWidgets('istek sürerken bekleme gösterir ve ikinci basış yok', (
    tester,
  ) async {
    final repo = FakeDmRepository()..openGate = Completer<void>();
    await pumpButton(tester, repo);

    await tester.tap(find.text('Mesaj at'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Mesaj at'));
    await tester.pump();
    expect(repo.openedWith, [otherId]);

    repo.openGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('sohbet c-$otherId'), findsOneWidget);
  });

  testWidgets('hatada bilgi çubuğu gösterir, sayfada kalır', (tester) async {
    final repo = FakeDmRepository()..openError = true;
    await pumpButton(tester, repo);

    await tester.tap(find.text('Mesaj at'));
    await tester.pumpAndSettle();

    expect(find.text('Konuşma açılamadı. Tekrar dene.'), findsOneWidget);
    expect(find.text('Mesaj at'), findsOneWidget);
  });
}
