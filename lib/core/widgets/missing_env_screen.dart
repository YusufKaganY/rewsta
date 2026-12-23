import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/env.dart';
import 'package:rewsta/core/theme.dart';

// Anahtarlar verilmeden çalıştırılırsa Supabase başlatılamaz ve uygulama
// çöker. Çökme yerine ne yapılması gerektiğini anlatan bu ekran açılır.
// Kendi MaterialApp'i vardır çünkü yönlendirici (router) ve Supabase hiç
// başlatılmadan gösterilir.
class MissingEnvApp extends StatelessWidget {
  const MissingEnvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rewsta',
      theme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      home: const MissingEnvScreen(),
    );
  }
}

class MissingEnvScreen extends StatelessWidget {
  const MissingEnvScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final missing = Env.missingKeys;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(Icons.key_off_outlined, size: 56, color: colors.error),
            const SizedBox(height: 16),
            Text('env.json eksik', style: textTheme.headlineSmall),
            const SizedBox(height: 12),
            const Text(
              'Uygulama Supabase ve TMDB anahtarları olmadan çalışamaz. '
              'Proje kökünde env.example.json dosyasını env.json adıyla '
              'kopyalayın, anahtarları doldurun ve uygulamayı şu komutla '
              'çalıştırın:',
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const SelectableText(
                'flutter run --dart-define-from-file=env.json',
                style: TextStyle(fontFamily: 'monospace'),
              ),
            ),
            const SizedBox(height: 16),
            Text('Eksik anahtarlar:', style: textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final key in missing) Text('• $key'),
          ],
        ),
      ),
    );
  }
}
