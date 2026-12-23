// Anahtarlar koda yazılmaz: derleme sırasında `--dart-define-from-file=env.json`
// ile verilir. Böylece anahtarlar git'e girmez ve her geliştirici kendi
// env.json dosyasını kullanır.
class Env {
  // String.fromEnvironment derleme anında okunur; değer verilmezse boş metin
  // döner. Bu yüzden "const" olabilirler ve uygulama çalışırken değişmezler.
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const tmdbApiKey = String.fromEnvironment('TMDB_API_KEY');

  // Eksik anahtarları adıyla döndürür; uyarı ekranında hangisinin
  // unutulduğunu göstermek için.
  static List<String> get missingKeys {
    final missing = <String>[];
    if (supabaseUrl.isEmpty) missing.add('SUPABASE_URL');
    if (supabaseAnonKey.isEmpty) missing.add('SUPABASE_ANON_KEY');
    if (tmdbApiKey.isEmpty) missing.add('TMDB_API_KEY');
    return missing;
  }

  static bool get isConfigured => missingKeys.isEmpty;
}
