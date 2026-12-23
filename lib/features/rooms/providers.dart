import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/rooms/data/rooms_repository.dart';
import 'package:rewsta/features/rooms/models/room.dart';
import 'package:rewsta/features/rooms/models/room_message.dart';

// Riverpod 3 hata olunca kendiliğinden yeniden dener. Ekranlarda "Tekrar
// dene" düğmesi var; kullanıcı hatayı görsün diye otomatik deneme kapalı.
Duration? _noRetry(int retryCount, Object error) => null;

// Testte sahte repository ile değiştirilir.
final roomsRepositoryProvider = Provider<RoomsRepository>((ref) {
  return RoomsRepository(supabase);
});

// İçerik sayfasındaki oda listesi. Odadan dönünce ve oda açılınca
// ref.invalidate ile yenilenir (sıra son mesaja göre değişmiş olabilir).
final contentRoomsProvider = FutureProvider.family<List<Room>, int>(
  (ref, contentId) => ref.watch(roomsRepositoryProvider).fetchRooms(contentId),
  retry: _noRetry,
);

// Sohbet ekranının üst çubuğu için oda bilgisi. autoDispose: ekran kapanınca
// bellekten atılır, yeniden girince güncel hali okunur.
final roomProvider = FutureProvider.autoDispose.family<Room, String>(
  (ref, roomId) => ref.watch(roomsRepositoryProvider).fetchRoom(roomId),
  retry: _noRetry,
);

// Sohbet ekranının durumu.
class RoomChatState {
  const RoomChatState({
    this.messages = const [],
    this.loading = true,
    this.loadingOlder = false,
    this.hasMore = true,
    this.live = false,
    this.error,
  });

  // Her zaman eskiden yeniye, created_at + id sırasında.
  final List<RoomMessage> messages;
  final bool loading; // ilk yükleme
  final bool loadingOlder; // yukarı kaydırınca eski sayfa
  final bool hasMore; // daha eski mesaj var mı
  final bool live; // Realtime kanalı şu an bağlı mı
  final Object? error; // ilk yükleme hatası

  RoomChatState copyWith({
    List<RoomMessage>? messages,
    bool? loading,
    bool? loadingOlder,
    bool? hasMore,
    bool? live,
    Object? error,
    bool clearError = false,
  }) {
    return RoomChatState(
      messages: messages ?? this.messages,
      loading: loading ?? this.loading,
      loadingOlder: loadingOlder ?? this.loadingOlder,
      hasMore: hasMore ?? this.hasMore,
      live: live ?? this.live,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

// Gerçek zamanlı oda sohbeti:
// 1. Açılışta son 50 mesaj sorguyla çekilir.
// 2. Realtime kanalı bu odanın INSERT olaylarını dinler; gelen mesaj eklenir.
// 3. Göndermek yalnızca tabloya insert'tür; kendi mesajımız da kanaldan düşer.
// 4. Ekran kapanınca (autoDispose) abonelik iptal edilir, kanal kapanır.
//
// Aynı mesaj iki yoldan gelebilir (ilk sorgu + kanal, yeniden bağlanma
// sorgusu + kanal). Hepsi _merge'den geçer; _merge id'ye göre tekilleştirir.
class RoomChatNotifier extends Notifier<RoomChatState> {
  RoomChatNotifier(this.roomId);

  final String roomId;

  // Küçük profil önbelleği: user_id -> ad + avatar. Realtime mesajında
  // yalnızca user_id olduğu için yazar buradan tamamlanır; her kullanıcı
  // için en çok bir kez profiles tablosuna gidilir.
  final _authors = <String, ChatAuthor>{};

  RoomsRepository get _repo => ref.read(roomsRepositoryProvider);

  @override
  RoomChatState build() {
    // Önce kanala abone olunur, sonra ilk sorgu atılır. Böylece sorgu ile
    // abonelik arasındaki kısa sürede yazılan mesaj kaçmaz (kanaldan gelir;
    // sorguda da varsa id ile elenir).
    final subscription = ref
        .watch(roomsRepositoryProvider)
        .watchRoom(roomId)
        .listen(_onEvent);
    // Ekran kapanınca provider atılır; abonelik iptali kanalı da kapatır.
    ref.onDispose(subscription.cancel);

    // build içinde state değiştirilemez; yükleme bir sonraki turda başlar.
    Future.microtask(loadInitial);
    return const RoomChatState();
  }

  Future<void> loadInitial() async {
    if (!ref.mounted) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final rows = await _repo.fetchLatestMessages(roomId);
      // Bekleme sırasında ekran kapanmış olabilir; atılmış provider'ın
      // state'ine yazılmaz.
      if (!ref.mounted) return;
      _merge(rows);
      state = state.copyWith(
        loading: false,
        hasMore: rows.length >= RoomsRepository.pageSize,
      );
    } catch (e) {
      if (!ref.mounted) return;
      // Kanal bu arada mesaj getirdiyse liste gösterilir, hata gösterilmez.
      state = state.copyWith(
        loading: false,
        error: state.messages.isEmpty ? e : null,
      );
    }
  }

  // Liste en üstüne gelince çağrılır.
  Future<void> loadOlder() async {
    if (state.loading || state.loadingOlder || !state.hasMore) return;
    if (state.messages.isEmpty) return;
    state = state.copyWith(loadingOlder: true);
    try {
      final rows = await _repo.fetchOlderMessages(roomId, state.messages.first);
      if (!ref.mounted) return;
      _merge(rows);
      state = state.copyWith(
        loadingOlder: false,
        hasMore: rows.length >= RoomsRepository.pageSize,
      );
    } catch (_) {
      if (!ref.mounted) return;
      // Eski sayfa yüklenemediyse sohbet bozulmasın; bir sonraki
      // kaydırmada yeniden denenir.
      state = state.copyWith(loadingOlder: false);
    }
  }

  // Göndermek yalnızca insert. Hata olursa ekran kullanıcıya söyler ve
  // yazdığı metni kutuda bırakır.
  Future<void> send(String body) async {
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null) throw StateError('Giriş yapılmamış');
    await _repo.sendMessage(roomId: roomId, userId: userId, body: body);
  }

  // Silen kişinin ekranından mesaj hemen kalkar. Diğerlerinde DELETE olayı
  // gelince kalkar (bkz. RoomsRepository.watchRoom).
  Future<void> deleteMessage(int messageId) async {
    await _repo.deleteMessage(messageId);
    if (!ref.mounted) return;
    _remove(messageId);
  }

  void _onEvent(RoomChatEvent event) {
    switch (event) {
      case MessageInserted(:final message):
        _addIncoming(message);
      case MessageDeleted(:final messageId):
        _remove(messageId);
      case ChannelStatusChanged(:final live):
        final wasLive = state.live;
        state = state.copyWith(live: live);
        // Kanal (yeniden) bağlandı: kopukken yazılmış mesajları sorguyla al.
        if (live && !wasLive) _catchUp();
    }
  }

  Future<void> _addIncoming(RoomMessage message) async {
    if (_contains(message.id)) return;
    var author = _authors[message.userId];
    if (author == null) {
      try {
        author = await _repo.fetchAuthor(message.userId);
        _authors[message.userId] = author;
      } catch (_) {
        // Profil okunamazsa mesajı kaybetmek yerine yedek adla göster.
        author = ChatAuthor.unknown;
      }
      if (!ref.mounted) return;
    }
    _merge([message.withAuthor(author)]);
  }

  // Kanal bağlandığında çağrılır. İlk bağlantıda da çalışır: ilk sorgu
  // kanal canlı olmadan önce atıldıysa aradaki boşluk böyle kapanır.
  Future<void> _catchUp() async {
    try {
      final newest = state.messages.isEmpty ? null : state.messages.last;
      final rows = newest == null
          ? await _repo.fetchLatestMessages(roomId)
          : await _repo.fetchMessagesSince(roomId, newest);
      if (!ref.mounted) return;
      _merge(rows);
    } catch (_) {
      // Kaçan mesajlar alınamadıysa sohbet çalışmaya devam eder; bir
      // sonraki yeniden bağlanmada tekrar denenir.
    }
  }

  bool _contains(int id) => state.messages.any((m) => m.id == id);

  // Yeni mesajları listeye katar: id'ye göre tekilleştirir ve sıralar.
  void _merge(List<RoomMessage> incoming) {
    if (incoming.isEmpty) return;
    final byId = {for (final m in state.messages) m.id: m};
    for (final m in incoming) {
      final author = m.author;
      if (author != null) _authors[m.userId] = author;
      // Zaten listede olan mesaja dokunulmaz.
      byId.putIfAbsent(m.id, () => m);
    }
    final merged = byId.values.toList()..sort(compareMessages);
    state = state.copyWith(messages: merged);
  }

  void _remove(int messageId) {
    if (!_contains(messageId)) return;
    state = state.copyWith(
      messages: state.messages.where((m) => m.id != messageId).toList(),
    );
  }
}

// autoDispose: sohbet ekranı kapanınca notifier atılır, onDispose çalışır ve
// Realtime kanalı kapanır. family: her oda için ayrı durum.
final roomChatProvider = NotifierProvider.autoDispose
    .family<RoomChatNotifier, RoomChatState, String>(RoomChatNotifier.new);
