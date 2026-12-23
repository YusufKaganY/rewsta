import 'package:material_ui/material_ui.dart';

// Uygulamanın bütün renkleri burada. Bir rengi değiştirmek için yalnızca bu
// dosyaya bakmak yeterli olsun diye ekranlarda sabit renk yazılmaz;
// ekranlar Theme.of(context).colorScheme üzerinden okur.
class AppColors {
  // Sinema salonu hissi için neredeyse siyah, hafif mavimsi koyu tonlar.
  static const background = Color(0xFF0E0E12);
  static const surface = Color(0xFF17171D);
  static const surfaceHigh = Color(0xFF22222A);
  static const outline = Color(0xFF34343F);

  // Tek vurgu rengi: perde ışığını andıran kehribar. Düğmeler, seçili sekme,
  // puan yıldızları gibi "dikkat çekmesi gereken" her şey bu renktir.
  static const accent = Color(0xFFF5B83D);
  static const onAccent = Color(0xFF1A1300);

  // Kendi mesaj balonunun zemini: vurgu renginin koyu tonu. Hem mesaj metni
  // hem soluk saat yazısı (textSecondary) üstünde okunacak kadar koyu.
  static const accentDark = Color(0xFF3D2B0C);
  static const onAccentDark = Color(0xFFFFEBC2);

  static const textPrimary = Color(0xFFF2F2F5);
  static const textSecondary = Color(0xFF9A9AA5);

  // Hata rengi vurgudan ayrı tutuldu; yoksa kullanıcı uyarıyı düğme sanabilir.
  static const error = Color(0xFFEF5350);
}

class AppTheme {
  static ThemeData get dark {
    const colorScheme = ColorScheme.dark(
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      primaryContainer: AppColors.accentDark,
      onPrimaryContainer: AppColors.onAccentDark,
      secondary: AppColors.accent,
      onSecondary: AppColors.onAccent,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerHighest: AppColors.surfaceHigh,
      outline: AppColors.outline,
      error: AppColors.error,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.surfaceHigh,
        // Varsayılan seçili simge rengi koyu gösterge üzerinde görünmüyor.
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppColors.accent
                : AppColors.textSecondary,
          ),
        ),
      ),
      // Varsayılan sekme ayırıcısı koyu zeminde parlak beyaz bir çizgi oluyor.
      tabBarTheme: const TabBarThemeData(dividerColor: AppColors.outline),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      // Bu düğme varsayılan olarak primaryContainer rengini alır; vurgu
      // renginde kalması için açıkça yazılır.
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: TextStyle(color: AppColors.textPrimary),
      ),
    );
  }
}
