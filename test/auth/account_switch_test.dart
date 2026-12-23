import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/auth/data/auth_repository.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/feed/data/feed_repository.dart';
import 'package:rewsta/features/feed/models/post.dart';
import 'package:rewsta/features/feed/providers.dart';
import 'package:rewsta/features/trending/data/trending_repository.dart';
import 'package:rewsta/features/trending/models/trending_models.dart';
import 'package:rewsta/features/trending/providers.dart';

import '../feed/fakes.dart' show testPost;

// Çıkış yapıp başka hesapla girince önceki kullanıcının verisi kalmamalı.

User user(String id, {String? updatedAt}) => User(
  id: id,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-01-01T00:00:00Z',
  updatedAt: updatedAt,
);

// Oturumu test sırasında değiştirilebilen sahte.
class SwitchableAuth implements AuthRepository {
  final _events = StreamController<AuthState>.broadcast();

  @override
  User? currentUser = user('ayse');

  void change(User? next, AuthChangeEvent event) {
    currentUser = next;
    _events.add(AuthState(event, null));
  }

  @override
  Stream<AuthState> authStateChanges() => _events.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

// Gerçek repository gibi "ben kimim" bilgisini oturumdan okur.
class PerUserFeed implements FeedRepository {
  PerUserFeed(this.auth);

  final SwitchableAuth auth;
  int calls = 0;
  // Doluysa o kullanıcının isteği bu tamamlanana kadar bekler.
  final gates = <String, Completer<void>>{};

  @override
  Future<List<Post>> fetchPosts({
    required bool onlyFollowing,
    required int offset,
  }) async {
    calls++;
    final me = auth.currentUser!.id;
    await gates[me]?.future;
    return [testPost(body: '$me akışı')];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class PerUserTaste implements TrendingRepository {
  PerUserTaste(this.auth);

  final SwitchableAuth auth;
  int calls = 0;

  @override
  Future<TasteMatch> tasteMatch(String otherUserId) async {
    calls++;
    return TasteMatch(
      commonCount: 5,
      matchPercent: auth.currentUser?.id == 'ayse' ? 90 : 40,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  late SwitchableAuth auth;
  late PerUserFeed feed;
  late PerUserTaste taste;
  late ProviderContainer container;

  setUp(() {
    auth = SwitchableAuth();
    feed = PerUserFeed(auth);
    taste = PerUserTaste(auth);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        feedRepositoryProvider.overrideWithValue(feed),
        trendingRepositoryProvider.overrideWithValue(taste),
      ],
    );
    addTearDown(container.dispose);
    // Uygulamada yönlendirici oturumu sürekli dinler; burada da öyle.
    container.listen(currentUserProvider, (_, _) {});
  });

  Future<void> switchTo(String id) async {
    auth.change(null, AuthChangeEvent.signedOut);
    await pumpEventQueue();
    auth.change(user(id), AuthChangeEvent.signedIn);
    await pumpEventQueue();
  }

  for (final (name, provider) in [
    ('Takip', followingFeedProvider),
    ('Herkes', allFeedProvider),
  ]) {
    test('$name akışı hesap değişince yeniden yüklenir', () async {
      // Çıkışta akış ekranı kapanır; dinleyici de kapanıp yeniden açılır.
      final screen = container.listen(provider, (_, _) {});
      await pumpEventQueue();
      expect(container.read(provider).posts.single.body, 'ayse akışı');
      screen.close();

      await switchTo('mehmet');
      container.listen(provider, (_, _) {});
      // Yeni liste gelene kadar eskisi değil, yükleniyor durumu görünür.
      expect(container.read(provider).posts, isEmpty);
      await pumpEventQueue();
      expect(container.read(provider).posts.single.body, 'mehmet akışı');
    });
  }

  test('önceki hesabın geç gelen cevabı yeni akışa yazılmaz', () async {
    feed.gates['ayse'] = Completer();
    container.listen(allFeedProvider, (_, _) {});
    await pumpEventQueue();

    await switchTo('mehmet');
    feed.gates['ayse']!.complete();
    await pumpEventQueue();

    expect(container.read(allFeedProvider).posts.single.body, 'mehmet akışı');
  });

  test('zevk uyumu hesap değişince yeniden hesaplanır', () async {
    container.listen(tasteMatchProvider('kaan'), (_, _) {});
    await pumpEventQueue();
    expect(container.read(tasteMatchProvider('kaan')).value?.matchPercent, 90);

    await switchTo('mehmet');
    expect(container.read(tasteMatchProvider('kaan')).value?.matchPercent, 40);
  });

  test('oturum anahtarı yenilenince yeniden yükleme olmaz', () async {
    container.listen(allFeedProvider, (_, _) {});
    container.listen(tasteMatchProvider('kaan'), (_, _) {});
    await pumpEventQueue();

    auth.change(
      user('ayse', updatedAt: '2026-01-02T00:00:00Z'),
      AuthChangeEvent.tokenRefreshed,
    );
    await pumpEventQueue();

    expect(feed.calls, 1);
    expect(taste.calls, 1);
  });
}
