import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/core/env.dart';
import 'package:rewsta/core/widgets/missing_env_screen.dart';

void main() {
  // Testler --dart-define olmadan çalışır, yani anahtarlar boştur. Bu,
  // env.json'u unutmuş bir geliştiricinin durumunun aynısıdır.
  test('anahtarlar verilmezse Env yapılandırılmamış sayılır', () {
    expect(Env.isConfigured, isFalse);
    expect(
      Env.missingKeys,
      containsAll(['SUPABASE_URL', 'SUPABASE_ANON_KEY', 'TMDB_API_KEY']),
    );
  });

  testWidgets('anahtarlar boşken çökmek yerine açıklayıcı ekran görünür', (
    tester,
  ) async {
    await tester.pumpWidget(const MissingEnvApp());

    expect(find.text('env.json eksik'), findsOneWidget);
    expect(
      find.text('flutter run --dart-define-from-file=env.json'),
      findsOneWidget,
    );
    expect(find.text('• SUPABASE_URL'), findsOneWidget);
  });
}
