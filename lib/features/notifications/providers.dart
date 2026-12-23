import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rewsta/core/notifications.dart';
import 'package:rewsta/core/router.dart';
import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/notifications/data/notifications_repository.dart';
import 'package:rewsta/features/notifications/notification_coordinator.dart';

final notificationSourceProvider = Provider<NotificationSource>(
  (ref) => NotificationsRepository(() => supabase),
);

// Uygulamanın en üstünde bir kez izlenir (main.dart). Kullanıcı giriş
// yapınca dinleyici başlar; çıkış yapınca ya da kullanıcı değişince provider
// yeniden hesaplanır, eskisi onDispose ile durdurulur.
final notificationCoordinatorProvider = Provider<NotificationCoordinator?>((
  ref,
) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;

  final router = ref.read(routerProvider);
  final coordinator = NotificationCoordinator(
    source: ref.watch(notificationSourceProvider),
    service: ref.watch(notificationServiceProvider),
    myId: user.id,
    openLocation: () {
      // Uygulama arka plandaysa hiçbir sayfa "ekranda" sayılmaz; bildirim
      // gösterilmeli. (inactive kısa geçiş durumudur, görünür sayılır.)
      final state = WidgetsBinding.instance.lifecycleState;
      final inBackground =
          state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden ||
          state == AppLifecycleState.detached;
      if (inBackground) return null;
      // push ile açılan sayfalar da dahil, en üstteki sayfanın yolu.
      return router.routerDelegate.currentConfiguration.last.matchedLocation;
    },
    // push: geri tuşu bildirimden önceki sayfaya döner.
    onOpenRoute: (route) => router.push(route),
  );
  ref.onDispose(coordinator.stop);
  // start() kendi hatalarını yakalar; beklemeden başlatılır.
  unawaited(coordinator.start());
  return coordinator;
});
