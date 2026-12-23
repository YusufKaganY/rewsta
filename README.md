# Rewsta

Film, dizi ve anime puanlama uygulaması. Her içeriğin altında gerçek zamanlı
tartışma odaları vardır; odalar spoiler seviyesine göre etiketlenir ve henüz
izlemediğiniz bir bölüm konuşuluyorsa uygulama sizi içeri girmeden uyarır.

Atatürk Üniversitesi Bilgisayar Mühendisliği Bölümü, Mobil Programlama dersi
dönem projesidir (2026-2027 Güz).

## Katkıda Bulunanlar (Contributors)

* [@emre661](https://github.com/emre661) - Geliştirici
* [@YusufKaganY](https://github.com/YusufKaganY) - Geliştirici

## Ekran görüntüleri

| Akış | Keşfet | İçerik ve puanlama | Spoiler uyarısı |
|:---:|:---:|:---:|:---:|
| <img src="ekran_goruntuleri/akis.png" width="190" alt="Takip edilenlerin gönderileri"> | <img src="ekran_goruntuleri/kesfet.png" width="190" alt="Şu an popüler listesi"> | <img src="ekran_goruntuleri/icerik.png" width="190" alt="İçerik sayfası ve puan verme"> | <img src="ekran_goruntuleri/spoiler_uyarisi.png" width="190" alt="Odaya girmeden çıkan spoiler uyarısı"> |

| Tartışma odası | Zevk uyumu | Özel mesaj | Bildirim |
|:---:|:---:|:---:|:---:|
| <img src="ekran_goruntuleri/oda_sohbeti.png" width="190" alt="Oda sohbeti"> | <img src="ekran_goruntuleri/zevk_uyumu.png" width="190" alt="Profilde zevk uyumu yüzdesi"> | <img src="ekran_goruntuleri/ozel_mesaj.png" width="190" alt="Birebir mesajlaşma"> | <img src="ekran_goruntuleri/bildirim.png" width="190" alt="Yeni mesaj bildirimi"> |

Görüntülerdeki kullanıcılar ve mesajlar kurgusaldır.

## Özellikler

- E-posta ve şifreyle kayıt, giriş
- TMDB üzerinden film, dizi ve anime arama
- 1-10 arası puan ve yorum; ekleme, güncelleme, silme
- Dizilerde "hangi bölümdeyim" takibi
- İçeriğe bağlı, gerçek zamanlı tartışma odaları
- Fotoğraflı gönderi, beğeni ve takip akışı
- Profil, takip ve birebir mesajlaşma
- Yeni mesaj, takipçi ve oda mesajı için yerel bildirim

### Öne çıkanlar

| Özellik | Nasıl çalışır |
|---|---|
| Spoiler seviyeli odalar | Oda "2. sezon 10. bölüme kadar" gibi etiketlenir. Kullanıcının izleme ilerlemesi geride ise girişte uyarı çıkar. |
| Odadan özele geçiş | Odadaki bir kullanıcıya dokununca kartı açılır, tek dokunuşla özel mesaja geçilir. |
| Uygulama içi trend | Popülerlik dışarıdan alınmaz: `oda mesajı × 1 + puan × 3 + etiketli gönderi × 2` (son 24 saat ya da 7 gün). |
| Zevk uyumu | En az 3 ortak puan varsa `100 − ortalama puan farkı × 100 / 9` ile yüzde hesaplanır. |

## Kullanılan teknolojiler

| Alan | Teknoloji |
|---|---|
| Uygulama | Flutter 3.50, Dart (Android 7.0 ve üstü) |
| Durum yönetimi | Riverpod |
| Sayfa geçişleri | go_router |
| Sunucu | Supabase: Auth, Postgres, Realtime, Storage |
| İçerik bilgisi | TMDB API |
| Cihaz özellikleri | image_picker (kamera, galeri), flutter_local_notifications |

## Klasör yapısı

```
lib/
  core/            tema, rotalar, Supabase bağlantısı, ortak widget'lar
  features/        her özellik kendi klasöründe
    auth/          giriş, kayıt
    content/       arama, içerik sayfası, izleme ilerlemesi
    ratings/       puan ve yorum
    rooms/         tartışma odaları, spoiler uyarısı
    trending/      popüler listesi, zevk uyumu
    feed/          akış, gönderi, beğeni
    profile/       profil, takip
    dm/            özel mesajlar
    notifications/ yerel bildirimler
supabase/
  migrations/      tablolar, güvenlik kuralları (RLS), SQL fonksiyonları
  seed_demo.sql    isteğe bağlı demo verisi
test/              birim ve widget testleri
```

Veri her özellikte aynı yolu izler: ekran → provider → repository → Supabase / TMDB.

## Kurulum

Gerekenler: [Flutter SDK](https://docs.flutter.dev/get-started/install), Android
SDK, bir [Supabase](https://supabase.com) projesi ve bir
[TMDB](https://www.themoviedb.org/settings/api) API anahtarı (v3).

1. Bağımlılıkları indirin:

   ```bash
   flutter pub get
   ```

2. `env.example.json` dosyasını `env.json` adıyla kopyalayıp doldurun:

   ```json
   {
     "SUPABASE_URL": "https://PROJE_KIMLIGI.supabase.co",
     "SUPABASE_ANON_KEY": "publishable (anon) anahtar",
     "TMDB_API_KEY": "v3 API anahtarı"
   }
   ```

   Supabase'in `service_role` anahtarını buraya yazmayın. `env.json`
   `.gitignore` içindedir, depoya gönderilmez.

3. Supabase panelinde **SQL Editor**'ü açıp `supabase/migrations/0001_init.sql`
   dosyasının tamamını çalıştırın.

4. E-posta onayı olmadan denemek için **Authentication** ayarlarında
   **Confirm email** seçeneğini kapatın.

5. İsteğe bağlı: ekranları kurgusal kullanıcılarla doldurmak için
   `supabase/seed_demo.sql` dosyasını çalıştırın. Adımlar dosyanın başındadır.

## Çalıştırma

```bash
flutter run --dart-define-from-file=env.json
```

APK oluşturma:

```bash
flutter build apk --release --dart-define-from-file=env.json
```

APK `build/app/outputs/flutter-apk/app-release.apk` yoluna yazılır. Anahtarlar
derleme sırasında APK'nın içine girer; dosyayı paylaşırken bunu göz önünde
bulundurun.

## Testler

```bash
flutter analyze
flutter test
```

Testler sahte veriyle çalışır, Supabase ya da internet gerektirmez.

## Bilinen sınırlar

- Yalnızca Android hedeflenmiştir.
- Bildirimler uygulama tamamen kapalıyken gelmez.
- Release sürümü debug anahtarıyla imzalanır.

## Teşekkür

İçerik bilgileri ve afişler [TMDB](https://www.themoviedb.org)'den alınmıştır.

> This product uses the TMDB API but is not endorsed or certified by TMDB.
