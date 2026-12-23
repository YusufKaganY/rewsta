import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/profile/models/profile.dart';
import 'package:rewsta/features/profile/screens/edit_profile_screen.dart';
import 'package:rewsta/features/profile/validators.dart';

import 'test_helpers.dart';

const _profile = Profile(
  id: myId,
  username: 'ben',
  displayName: 'Ben Ben',
  bio: 'Merhaba',
);

Future<FakeProfileRepository> _pumpForm(WidgetTester tester) async {
  final repo = FakeProfileRepository();
  await tester.pumpWidget(
    wrap(
      const Scaffold(
        body: EditProfileForm(userId: myId, profile: _profile),
      ),
      repo,
      loggedInAs: myId,
    ),
  );
  return repo;
}

void main() {
  group('doğrulayıcılar', () {
    test('görünen ad 1-40 karakter', () {
      expect(validateDisplayName(''), isNotNull);
      expect(validateDisplayName('   '), isNotNull);
      expect(validateDisplayName('a'), isNull);
      expect(validateDisplayName('a' * 40), isNull);
      expect(validateDisplayName('a' * 41), isNotNull);
    });

    test('biyografi en çok 200 karakter, boş olabilir', () {
      expect(validateBio(''), isNull);
      expect(validateBio('a' * 200), isNull);
      expect(validateBio('a' * 201), isNotNull);
    });

    test('kullanıcı adı 3-20 karakter, küçük harf rakam alt çizgi', () {
      expect(validateProfileUsername('ab'), isNotNull);
      expect(validateProfileUsername('abc'), isNull);
      expect(validateProfileUsername('a' * 21), isNotNull);
      expect(validateProfileUsername('Ali'), isNotNull);
      expect(validateProfileUsername('ali veli'), isNotNull);
      expect(validateProfileUsername('ali_veli9'), isNull);
    });
  });

  group('düzenleme formu', () {
    testWidgets('mevcut değerlerle açılır', (tester) async {
      await _pumpForm(tester);
      expect(find.text('Ben Ben'), findsOneWidget);
      expect(find.text('ben'), findsOneWidget);
      expect(find.text('Merhaba'), findsOneWidget);
    });

    testWidgets('geçersiz alanlarla kaydetmez, hata gösterir', (tester) async {
      final repo = await _pumpForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Görünen ad'),
        '',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kullanıcı adı'),
        'A b',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pump();

      expect(find.text('Görünen ad gerekli.'), findsOneWidget);
      expect(
        find.text(
          'Yalnızca küçük harf, rakam ve alt çizgi (_) kullanılabilir.',
        ),
        findsOneWidget,
      );
      expect(repo.saveCalls, 0);
    });

    testWidgets('alınmış kullanıcı adı Türkçe hata verir', (tester) async {
      final repo = await _pumpForm(tester);
      repo.usernameTaken = true;

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kullanıcı adı'),
        'alinmis',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(repo.saveCalls, 1);
      expect(find.text('Bu kullanıcı adı alınmış.'), findsOneWidget);
    });

    testWidgets('geçerli form kaydedilir', (tester) async {
      final repo = await _pumpForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Biyografi'),
        'Yeni biyografi',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(repo.saveCalls, 1);
    });
  });
}
