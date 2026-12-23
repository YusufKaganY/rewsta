import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/dm/data/dm_repository.dart';
import 'package:rewsta/features/dm/models/conversation.dart';
import 'package:rewsta/features/dm/models/dm_message.dart';

// Riverpod 3 hata olunca kendiliğinden yeniden dener. Ekranlarda "Tekrar
// dene" düğmesi var; kullanıcı hatayı görsün diye otomatik deneme kapalı.
Duration? _noRetry(int retryCount, Object error) => null;

// Testte sahte repository ile değiştirilir. "Mesaj at" düğmesi (profil
// özelliği) de konuşmayı bu repository ile açar.
final dmRepositoryProvider = Provider<DmRepository>((ref) {
  return DmRepository(supabase);
});

// ---------------------------------------------------------------------
// Konuşma listesi
// ---------------------------------------------------------------------

// Konuşma listesi. İlk açılışta sorguyla çekilir; sonra tek bir Realtime
// kanalı (watchInbox) listeyi canlı tutar:
// - Yeni mesaj: o konuşmanın önizlemesi ve zamanı güncellenir, liste
//   yeniden sıralanır; mesaj karşı taraftansa okunmamış sayısı artar.
//   Konuşma listede yoksa (yeni açılmış) liste sorguyla yenilenir, çünkü
//   karşı tarafın adı ve avatarı bizde yok.
// - Okundu güncellemesi: karşı tarafın mesajı okundu yapıldıysa (bunu
//   yalnızca biz yapabiliriz) o konuşmanın okunmamış sayısı sıfırlanır.
// - Kanal (yeniden) bağlanınca liste sorguyla yenilenir (kopukken kaçanlar).
class ConversationsNotifier extends AsyncNotifier<List<Conversation>> {
  String? _myId;
  bool _live = false;

  DmRepository get _repo => ref.read(dmRepositoryProvider);

  @override
  Future<List<Conversation>> build() async {
    final myId = ref.watch(currentUserProvider)?.id;
    _myId = myId;
    _live = false;
    if (myId == null) return const [];

    final repo = ref.watch(dmRepositoryProvider);
    // Önce kanala abone olunur, sonra sorgu atılır (oda sohbetindeki gibi):
    // arada yazılan mesaj kaçmaz.
    final subscription = repo.watchInbox(myId).listen(_onEvent);
    // Provider atılınca (ekran kapanınca ya da kullanıcı değişince)
    // abonelik iptal edilir, kanal kapanır.
    ref.onDispose(subscription.cancel);
    return repo.fetchConversations(myId);
  }

  // Aşağı çekince ve kanal bağlanınca çağrılır. Başarılıysa true.
  Future<bool> refresh() async {
    final myId = _myId;
    if (myId == null) return true;
    try {
      // İlk yükleme sürüyorsa önce o bitsin. Yoksa geç biten ilk yükleme,
      // bu yenilemenin daha güncel sonucunun üstüne yazabilirdi.
      await future;
    } catch (_) {
      // İlk yükleme hata verdiyse yine de yeniden denenir.
    }
    if (!ref.mounted) return false;
    try {
      final list = await _repo.fetchConversations(myId);
      // Bekleme sırasında provider atılmış olabilir; atılmışa yazılmaz.
      if (!ref.mounted) return false;
      state = AsyncData(list);
      return true;
    } catch (_) {
      // Eldeki liste korunur; ekran gerekirse kullanıcıya söyler.
      return false;
    }
  }

  void _onEvent(DmEvent event) {
    switch (event) {
      case DmChannelStatusChanged(:final live):
        final wasLive = _live;
        _live = live;
        if (live && !wasLive) refresh();
      case DmMessageInserted(:final message):
        _applyNewMessage(message);
      case DmMessageUpdated(:final message):
        _applyRead(message);
    }
  }

  void _applyNewMessage(DmMessage message) {
    final list = state.value;
    final myId = _myId;
    // İlk yükleme bitmediyse bir şey yapılmaz; o sorgu bu mesajı içerir ya
    // da kanal bağlanınca yapılan yenileme getirir.
    if (list == null || myId == null) return;

    final index = list.indexWhere((c) => c.id == message.conversationId);
    if (index == -1) {
      refresh();
      return;
    }
    final old = list[index];
    // Sorgu bu mesajı zaten içeriyorsa (son mesaj zamanı onunkiyle aynı ya
    // da daha yeni) ikinci kez sayılmaz.
    if (!message.createdAt.isAfter(old.lastMessageAt)) return;

    final fromOther = message.senderId != myId;
    final updated = old.copyWith(
      lastMessageAt: message.createdAt,
      lastMessagePreview: previewOf(message.body),
      unreadCount: fromOther ? old.unreadCount + 1 : old.unreadCount,
    );
    final next = [...list]..[index] = updated;
    next.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    state = AsyncData(next);
  }

  void _applyRead(DmMessage message) {
    final list = state.value;
    final myId = _myId;
    if (list == null || myId == null) return;
    // Kendi mesajımızın okunması (karşı taraf okudu) bizim okunmamış
    // sayımızı etkilemez.
    if (message.readAt == null || message.senderId == myId) return;

    final index = list.indexWhere((c) => c.id == message.conversationId);
    if (index == -1 || list[index].unreadCount == 0) return;
    // Sohbet ekranı açılınca konuşmadaki bütün okunmamışlar tek seferde
    // okundu yapılır; bu yüzden sayı doğrudan sıfırlanır.
    final next = [...list]..[index] = list[index].copyWith(unreadCount: 0);
    state = AsyncData(next);
  }
}

// autoDispose: Mesajlar sekmesi kapanınca (ör. çıkış yapınca) kanal kapanır.
final conversationsProvider =
    AsyncNotifierProvider.autoDispose<ConversationsNotifier, List<Conversation>>(
      ConversationsNotifier.new,
      retry: _noRetry,
    );

// ---------------------------------------------------------------------
// DM sohbeti
// ---------------------------------------------------------------------

// Sohbet ekranının üst çubuğu için konuşma. null: konuşma yok ya da taraf
// değilsin (güvenlik kuralı satırı göstermedi).
final conversationProvider = FutureProvider.autoDispose
    .family<Conversation?, String>(
      (ref, conversationId) =>
          ref.watch(dmRepositoryProvider).fetchConversation(conversationId),
      retry: _noRetry,
    );

// Sohbet ekranının durumu (oda sohbetindekiyle aynı alanlar).
class DmChatState {
  const DmChatState({
    this.messages = const [],
    this.loading = true,
    this.loadingOlder = false,
    this.hasMore = true,
    this.live = false,
    this.error,
  });

  // Her zaman eskiden yeniye, created_at + id sırasında.
  final List<DmMessage> messages;
  final bool loading; // ilk yükleme
  final bool loadingOlder; // yukarı kaydırınca eski sayfa
  final bool hasMore; // daha eski mesaj var mı
  final bool live; // Realtime kanalı şu an bağlı mı
  final Object? error; // ilk yükleme hatası

  DmChatState copyWith({
    List<DmMessage>? messages,
    bool? loading,
    bool? loadingOlder,
    bool? hasMore,
    bool? live,
    Object? error,
    bool clearError = false,
  }) {
    return DmChatState(
      messages: messages ?? this.messages,
      loading: loading ?? this.loading,
      loadingOlder: loadingOlder ?? this.loadingOlder,
      hasMore: hasMore ?? this.hasMore,
      live: live ?? this.live,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

// İki kişilik gerçek zamanlı sohbet. Oda sohbetiyle (RoomChatNotifier) aynı
// kalıp: önce kanal, sonra son 50 mesaj; mesajlar id ile tekilleştirilir;
// kanal yeniden bağlanınca kaçanlar sorgulanır; ekran kapanınca kanal
// kapanır. Farkları:
// - Yazar önbelleği yok: iki kişi var, ikisinin bilgisi konuşmadan bilinir.
// - Silme yok (veritabanı da izin vermiyor).
// - Okundu: sohbet açıkken karşıdan gelen okunmamış mesajlar okundu yapılır;
//   kanal UPDATE olaylarını da dinler, böylece kendi mesajımızın okunduğu
//   ("Görüldü") ekrana yansır.
class DmChatNotifier extends Notifier<DmChatState> {
  DmChatNotifier(this.conversationId);

  final String conversationId;

  DmRepository get _repo => ref.read(dmRepositoryProvider);

  String? get _myId => ref.read(currentUserProvider)?.id;

  @override
  DmChatState build() {
    final subscription = ref
        .watch(dmRepositoryProvider)
        .watchConversation(conversationId)
        .listen(_onEvent);
    // Ekran kapanınca provider atılır; abonelik iptali kanalı da kapatır.
    ref.onDispose(subscription.cancel);

    // build içinde state değiştirilemez; yükleme bir sonraki turda başlar.
    Future.microtask(loadInitial);
    return const DmChatState();
  }

  Future<void> loadInitial() async {
    if (!ref.mounted) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final rows = await _repo.fetchLatestMessages(conversationId);
      if (!ref.mounted) return;
      _merge(rows);
      state = state.copyWith(
        loading: false,
        hasMore: rows.length >= DmRepository.pageSize,
      );
      await _markRead();
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        loading: false,
        error: state.messages.isEmpty ? e : null,
      );
    }
  }

  Future<void> loadOlder() async {
    if (state.loading || state.loadingOlder || !state.hasMore) return;
    if (state.messages.isEmpty) return;
    state = state.copyWith(loadingOlder: true);
    try {
      final rows = await _repo.fetchOlderMessages(
        conversationId,
        state.messages.first,
      );
      if (!ref.mounted) return;
      _merge(rows);
      state = state.copyWith(
        loadingOlder: false,
        hasMore: rows.length >= DmRepository.pageSize,
      );
    } catch (_) {
      if (!ref.mounted) return;
      // Bir sonraki kaydırmada yeniden denenir.
      state = state.copyWith(loadingOlder: false);
    }
  }

  // Göndermek yalnızca insert; mesaj kanaldan düşer. Hata olursa ekran
  // kullanıcıya söyler ve metni kutuda bırakır.
  Future<void> send(String body) async {
    final myId = _myId;
    if (myId == null) throw StateError('Giriş yapılmamış');
    await _repo.sendMessage(
      conversationId: conversationId,
      senderId: myId,
      body: body,
    );
  }

  void _onEvent(DmEvent event) {
    switch (event) {
      case DmMessageInserted(:final message):
        if (_contains(message.id)) return;
        _merge([message]);
        // Sohbet açıkken gelen mesaj görülmüş sayılır.
        if (message.senderId != _myId) _markRead();
      case DmMessageUpdated(:final message):
        _replace(message);
      case DmChannelStatusChanged(:final live):
        final wasLive = state.live;
        state = state.copyWith(live: live);
        if (live && !wasLive) _catchUp();
    }
  }

  // Kanal bağlandığında çağrılır (ilk bağlantıda da).
  Future<void> _catchUp() async {
    try {
      final newest = state.messages.isEmpty ? null : state.messages.last;
      final rows = newest == null
          ? await _repo.fetchLatestMessages(conversationId)
          : await _repo.fetchMessagesSince(conversationId, newest);
      if (!ref.mounted) return;
      _merge(rows);
      await _markRead();
    } catch (_) {
      // Bir sonraki yeniden bağlanmada tekrar denenir.
    }
  }

  // Karşı taraftan gelen okunmamış mesaj varsa sunucuda okundu yapılır.
  // Yerel liste burada değiştirilmez; sunucunun UPDATE olayı kanaldan gelir
  // ve _replace ile yansır (tek yol).
  Future<void> _markRead() async {
    final myId = _myId;
    if (myId == null || !ref.mounted) return;
    final hasUnread = state.messages.any(
      (m) => m.senderId != myId && m.readAt == null,
    );
    if (!hasUnread) return;
    try {
      await _repo.markAsRead(conversationId: conversationId, readerId: myId);
    } catch (_) {
      // Okundu bilgisi yazılamazsa sohbet etkilenmez; sonraki mesajda ya da
      // ekran yeniden açılınca tekrar denenir.
    }
  }

  bool _contains(int id) => state.messages.any((m) => m.id == id);

  // Yeni mesajları listeye katar: id'ye göre tekilleştirir ve sıralar.
  void _merge(List<DmMessage> incoming) {
    if (incoming.isEmpty) return;
    final byId = {for (final m in state.messages) m.id: m};
    for (final m in incoming) {
      byId.putIfAbsent(m.id, () => m);
    }
    final merged = byId.values.toList()..sort(compareDmMessages);
    state = state.copyWith(messages: merged);
  }

  // Güncellenen mesajı (read_at dolmuş hali) listede yerine koyar. Listede
  // olmayan (henüz yüklenmemiş eski) mesajın güncellemesi yok sayılır.
  void _replace(DmMessage updated) {
    if (!_contains(updated.id)) return;
    state = state.copyWith(
      messages: [
        for (final m in state.messages) m.id == updated.id ? updated : m,
      ],
    );
  }
}

// autoDispose: sohbet ekranı kapanınca notifier atılır ve kanal kapanır.
// family: her konuşma için ayrı durum.
final dmChatProvider = NotifierProvider.autoDispose
    .family<DmChatNotifier, DmChatState, String>(DmChatNotifier.new);
