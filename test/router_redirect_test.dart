import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/auth/data/auth_repository.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/main.dart';

// Gerçek Supabase'e gitmeden yönlendirme kararını denemek için sahte
// repository. Yalnızca yönlendiricinin baktığı "currentUser" ve oturum
// akışı anlamlı; diğerleri çağrılmamalı.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository(this.currentUser);

  @override
  final User? currentUser;

  @override
  Stream<AuthState> authStateChanges() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Future<void> pumpApp(WidgetTester tester, User? user) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(user)),
      ],
      child: const RewstaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('giriş yoksa giriş ekranına yönlendirir', (tester) async {
    await pumpApp(tester, null);

    expect(find.text('Hesabına giriş yap'), findsOneWidget);
    expect(find.text('Akış'), findsNothing);
  });

  testWidgets('giriş varsa akışa ve alt gezinme çubuğuna gider', (
    tester,
  ) async {
    final user = User(
      id: 'test-user',
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: DateTime(2026).toIso8601String(),
    );
    await pumpApp(tester, user);

    expect(find.text('Hesabına giriş yap'), findsNothing);
    // "Akış" hem sayfa başlığında hem alt çubukta görünür.
    expect(find.text('Akış'), findsWidgets);
    expect(find.text('Keşfet'), findsOneWidget);
    expect(find.text('Mesajlar'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
  });
}
