import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Uygulamanın bildirim ihtiyacı kadar küçük bir arayüz. Dinleyici paketin
// kendisini değil bu arayüzü bilir; böylece testlerde sahtesi yazılır ve
// paket değişse bile yalnızca bu dosya değişir.
abstract class NotificationService {
  // Paketi ve Android kanalını hazırlar. Birden çok kez çağrılabilir; paket
  // yalnızca ilkinde kurulur, [onTap] her çağrıda güncellenir.
  // Kullanıcı bildirime dokunursa [onTap] bildirimin rotasıyla çağrılır.
  Future<void> initialize({required void Function(String route) onTap});

  // Android 13+ için bildirim iznini ister. Uygulamanın açık kaldığı süre
  // içinde en çok bir kez sorar; izin zaten varsa hiç sormaz.
  Future<void> requestPermission();

  // Bildirimi gösterir. [key] aynı kaynaktan gelen bildirimleri tanır: aynı
  // konuşmadan üst üste mesaj gelirse tepsi dolmasın, bildirim güncellensin.
  Future<void> show({
    required String key,
    required String title,
    required String body,
    required String route,
  });

  // Tepsideki bütün bildirimleri kaldırır (çıkışta başkasının mesajı
  // kalmasın diye).
  Future<void> cancelAll();
}

// Android bildirim kanalı: kullanıcı sistem ayarlarında bildirimleri kanal
// başına kapatabilir. Tek kanal yeter; üç bildirim türü aynı önemde.
const _channelId = 'rewsta_default';
const _channelName = 'Rewsta bildirimleri';
const _channelDescription = 'Yeni mesaj, yeni takipçi ve oda mesajı bildirimleri';

// Bildirimin küçük simgesi olarak uygulama simgesi kullanılır; ayrı bir
// çizim dosyası gerekmesin.
const _androidIcon = '@mipmap/ic_launcher';

class LocalNotificationService implements NotificationService {
  LocalNotificationService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  bool _initialized = false;
  bool _permissionAsked = false;
  void Function(String route)? _onTap;

  @override
  Future<void> initialize({required void Function(String route) onTap}) async {
    _onTap = onTap;
    if (_initialized) return;
    _initialized = true;

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_androidIcon),
      ),
      // Uygulama açıkken ya da arka plandayken bir bildirime dokunulunca
      // çağrılır. Rota, bildirimi gösterirken "payload" olarak saklanmıştı.
      onDidReceiveNotificationResponse: (response) {
        final route = response.payload;
        if (route != null && route.isNotEmpty) _onTap?.call(route);
      },
    );

    // Android 8+ bildirimi ancak var olan bir kanala gönderebilir.
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.high,
      ),
    );

    // Uygulama tamamen kapatıldıktan sonra tepsede kalan eski bir bildirime
    // dokunularak açıldıysa dokunma olayı yukarıdaki geri çağrıya düşmez;
    // buradan öğrenilir. (Yeni bildirim kapalıyken gelmez, ama eskisi
    // tepside durabilir.)
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final route = launch?.notificationResponse?.payload;
    if (launch != null &&
        launch.didNotificationLaunchApp &&
        route != null &&
        route.isNotEmpty) {
      _onTap?.call(route);
    }
  }

  @override
  Future<void> requestPermission() async {
    if (_permissionAsked) return;
    _permissionAsked = true;
    final android = _android;
    if (android == null) return;
    // İzin zaten varsa (eski Android'de her zaman) kullanıcıya sormayız.
    if (await android.areNotificationsEnabled() ?? false) return;
    await android.requestNotificationsPermission();
  }

  @override
  Future<void> show({
    required String key,
    required String title,
    required String body,
    required String route,
  }) {
    return _plugin.show(
      // Paket sayısal id ister; metin anahtarından üretilir. Aynı anahtar
      // aynı id'yi verir, yani önceki bildirimin yerine geçer.
      id: key.hashCode & 0x7fffffff,
      title: title,
      body: body,
      payload: route,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  // Yalnızca Android'de var; başka platformda null döner.
  AndroidFlutterLocalNotificationsPlugin? get _android =>
      defaultTargetPlatform == TargetPlatform.android
      ? _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
      : null;
}

// Testte sahte servisle değiştirilir.
final notificationServiceProvider = Provider<NotificationService>(
  (ref) => LocalNotificationService(),
);
