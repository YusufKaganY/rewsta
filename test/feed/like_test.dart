import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/feed/providers.dart';

import 'fakes.dart';

Future<ProviderContainer> loaded(FakeFeedRepository repo) async {
  final container = ProviderContainer(
    overrides: [
      feedRepositoryProvider.overrideWithValue(repo),
      currentUserProvider.overrideWithValue(testUser('u1')),
    ],
  );
  addTearDown(container.dispose);
  container.listen(allFeedProvider, (_, _) {});
  // build() ilk yüklemeyi kendisi başlatır; bitmesini bekliyoruz.
  container.read(allFeedProvider);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  return container;
}

void main() {
  test('beğeni iyimser güncellenir ve istek atılır', () async {
    final repo = FakeFeedRepository()..posts = [testPost(likeCount: 1)];
    final container = await loaded(repo);

    final future = container.read(allFeedProvider.notifier).toggleLike(1);
    // İstek bitmeden arayüz verisi zaten değişmiş olmalı.
    var post = container.read(allFeedProvider).posts.single;
    expect(post.likedByMe, isTrue);
    expect(post.likeCount, 2);

    await future;
    expect(repo.likeCalls, [1]);
    post = container.read(allFeedProvider).posts.single;
    expect(post.likeCount, 2);
  });

  test('beğeni geri alınınca unlike çağrılır', () async {
    final repo = FakeFeedRepository()
      ..posts = [testPost(likeCount: 5, likedByMe: true)];
    final container = await loaded(repo);

    await container.read(allFeedProvider.notifier).toggleLike(1);

    final post = container.read(allFeedProvider).posts.single;
    expect(post.likedByMe, isFalse);
    expect(post.likeCount, 4);
    expect(repo.unlikeCalls, [1]);
  });

  test('istek başarısız olursa eski hale döner', () async {
    final repo = FakeFeedRepository()
      ..posts = [testPost(likeCount: 1)]
      ..likeError = Exception('ağ yok');
    final container = await loaded(repo);

    await expectLater(
      container.read(allFeedProvider.notifier).toggleLike(1),
      throwsException,
    );

    final post = container.read(allFeedProvider).posts.single;
    expect(post.likedByMe, isFalse);
    expect(post.likeCount, 1);
  });
}
