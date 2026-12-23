import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/rooms/models/room.dart';
import 'package:rewsta/features/rooms/models/room_message.dart';
import 'package:rewsta/features/rooms/providers.dart';
import 'package:rewsta/features/rooms/validators.dart';
import 'package:rewsta/features/rooms/widgets/chat_bubble.dart';
import 'package:rewsta/features/rooms/widgets/chat_input.dart';
import 'package:rewsta/features/rooms/widgets/new_messages_button.dart';
import 'package:rewsta/features/rooms/widgets/room_tile.dart';
import 'package:rewsta/features/rooms/widgets/user_card_sheet.dart';

// Oda sohbeti. Önce oda bilgisi okunur (başlık, sahibi, içerik); oda varsa
// sohbet kısmı kurulur ve Realtime aboneliği o zaman başlar.
class RoomScreen extends ConsumerWidget {
  const RoomScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roomAsync = ref.watch(roomProvider(roomId));
    final myId = ref.watch(currentUserProvider)?.id;
    final room = roomAsync.value;

    return Scaffold(
      appBar: AppBar(
        title: room == null ? const Text('Oda') : _RoomTitle(room: room),
        actions: [
          if (room != null && room.ownerId == myId) _OwnerMenu(room: room),
        ],
      ),
      body: roomAsync.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorView(
          message: 'Oda bulunamadı ya da yüklenemedi.',
          onRetry: () => ref.invalidate(roomProvider(roomId)),
        ),
        data: (room) => _ChatView(room: room, myId: myId),
      ),
    );
  }
}

// Üst çubuk: oda başlığı, altında spoiler etiketi ve içerik adı. İçerik
// adına dokununca içerik sayfasına gidilir.
class _RoomTitle extends StatelessWidget {
  const _RoomTitle({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    final isMovie = room.mediaType == 'movie';
    final canOpenContent = room.mediaType != null && room.tmdbId != null;
    return InkWell(
      onTap: canOpenContent
          ? () => context.push('/content/${room.mediaType}/${room.tmdbId}')
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(room.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Row(
            children: [
              SpoilerChip(
                label: room.spoilerLabel(isMovie: isMovie),
                spoilerFree: room.isSpoilerFree,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  room.contentTitle ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Yalnızca oda sahibine görünen menü: başlığı değiştir, odayı sil.
// (Sunucudaki güvenlik kuralı da yalnızca sahibe izin verir; menüyü
// gizlemek yalnızca arayüz kolaylığı.)
class _OwnerMenu extends ConsumerWidget {
  const _OwnerMenu({required this.room});

  final Room room;

  // await'lerden sonra ekran kapanmış olabilir; WidgetRef o zaman
  // kullanılamaz. Bu yüzden repository ve container baştan alınır.
  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(roomsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(initial: room.title),
    );
    if (newTitle == null) return;
    try {
      await repo.updateRoomTitle(room.id, newTitle);
      container.invalidate(roomProvider(room.id));
      container.invalidate(contentRoomsProvider(room.contentId));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Başlık değiştirilemedi.')),
      );
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final repo = ref.read(roomsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Odayı sil'),
        content: const Text(
          'Oda ve içindeki bütün mesajlar kalıcı olarak silinecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await repo.deleteRoom(room.id);
      container.invalidate(contentRoomsProvider(room.contentId));
      messenger.showSnackBar(const SnackBar(content: Text('Oda silindi.')));
      // Oda bildirimden ya da bağlantıdan açıldıysa geri gidilecek sayfa
      // olmayabilir; o zaman akışa dönülür.
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/feed');
      }
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Oda silinemedi.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      tooltip: 'Oda menüsü',
      onSelected: (value) {
        if (value == 'rename') _rename(context, ref);
        if (value == 'delete') _delete(context, ref);
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'rename', child: Text('Başlığı değiştir')),
        PopupMenuItem(value: 'delete', child: Text('Odayı sil')),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Başlığı değiştir'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          maxLength: 60,
          validator: validateRoomTitle,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.of(context).pop(_controller.text.trim());
            }
          },
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

// Sohbetin kendisi: mesaj listesi + yazma kutusu.
//
// Liste ortadan ikiye bölünmüş bir kaydırma alanıdır (CustomScrollView,
// "center"). Ekran açıldığında görülen mesajlar ve sonradan yüklenen eski
// mesajlar merkezin ÜSTÜNE, açıldıktan sonra gelen yeni mesajlar merkezin
// ALTINA eklenir. Böylece liste iki uçtan da büyür ama ortadaki (okunan)
// mesajların ekrandaki yeri kaymaz: kullanıcı yukarıda eski mesajları
// okurken yeni mesaj gelse de satırlar yerinde durur.
//
// anchor: 1.0 merkezi ekranın altına koyar; açılışta en yeni mesaj en altta
// görünür. maxScrollExtent = en yeni mesaj (en alt), minScrollExtent =
// yüklenmiş en eski mesaj (en üst).
class _ChatView extends ConsumerStatefulWidget {
  const _ChatView({required this.room, required this.myId});

  final Room room;
  final String? myId;

  @override
  ConsumerState<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends ConsumerState<_ChatView> {
  final _scroll = ScrollController();
  final _centerKey = UniqueKey();
  bool _showNewButton = false;

  // Liste ilk çizildiğinde ekrandaki en yeni mesaj. Ondan eski ya da ona
  // eşit mesajlar merkezin üstünde, daha yeniler altında durur.
  RoomMessage? _pivot;

  // En alta bu kadar pikselden yakınsa "en altta" sayılır.
  static const _bottomSlack = 80.0;

  bool get _isOwner => widget.room.ownerId == widget.myId;

  bool get _atBottom {
    if (!_scroll.hasClients) return true;
    final pos = _scroll.position;
    return pos.pixels >= pos.maxScrollExtent - _bottomSlack;
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    // Kullanıcı kendisi en alta indiyse "yeni mesaj" düğmesi gereksiz.
    if (_showNewButton && _atBottom) setState(() => _showNewButton = false);
    // En üste yaklaşınca eski mesajlar istenir (notifier tekrarları eler).
    final pos = _scroll.position;
    if (pos.pixels <= pos.minScrollExtent + 200) {
      ref.read(roomChatProvider(widget.room.id).notifier).loadOlder();
    }
  }

  void _scrollToBottom() {
    setState(() => _showNewButton = false);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  // Listenin en altına yeni bir mesaj eklendiğinde çağrılır.
  void _onNewestChanged(RoomMessage newest) {
    // Kendi mesajını gönderen ya da zaten altta olan kullanıcı yeni mesajı
    // görsün diye aşağı kaydırılır. Yukarıda okuyan kullanıcının yeri
    // bozulmaz; yalnızca düğme gösterilir.
    if (newest.userId == widget.myId || _atBottom) {
      // Yeni mesaj çizilip liste uzadıktan sonra kaydır.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToBottom();
      });
    } else if (!_showNewButton) {
      setState(() => _showNewButton = true);
    }
  }

  Future<bool> _send(String text) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(roomChatProvider(widget.room.id).notifier).send(text);
      return true;
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Mesaj gönderilemedi. Tekrar dene.')),
      );
      return false;
    }
  }

  Future<void> _confirmDelete(RoomMessage message) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(roomChatProvider(widget.room.id).notifier);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.delete_outline),
          title: const Text('Mesajı sil'),
          onTap: () => Navigator.of(sheetContext).pop(true),
        ),
      ),
    );
    if (ok != true) return;
    try {
      await notifier.deleteMessage(message.id);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Mesaj silinemedi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final roomId = widget.room.id;
    final chat = ref.watch(roomChatProvider(roomId));

    // En yeni mesaj değiştiyse (yeni mesaj geldi) kaydırma kararı verilir.
    // Liste önceden boşsa karar gerekmez; ilk mesaj zaten en altta çizilir.
    ref.listen(roomChatProvider(roomId), (previous, next) {
      final before = previous?.messages ?? const <RoomMessage>[];
      if (before.isEmpty || next.messages.isEmpty) return;
      // Yalnızca daha yeni bir mesaj geldiyse; en son mesaj silindiyse değil.
      if (compareMessages(next.messages.last, before.last) > 0) {
        _onNewestChanged(next.messages.last);
      }
    });

    return Column(
      children: [
        if (!chat.live && !chat.loading)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(6),
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: const Text(
              'Canlı bağlantı kuruluyor…',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ),
        Expanded(child: _buildList(chat)),
        ChatInput(onSend: _send),
      ],
    );
  }

  Widget _buildList(RoomChatState chat) {
    final notifier = ref.read(roomChatProvider(widget.room.id).notifier);
    if (chat.loading && chat.messages.isEmpty) return const LoadingView();
    if (chat.error != null && chat.messages.isEmpty) {
      return ErrorView(
        message: 'Mesajlar yüklenemedi.',
        onRetry: notifier.loadInitial,
      );
    }
    if (chat.messages.isEmpty) {
      // Liste boşaldıysa (ör. hepsi silindi) merkez yeniden belirlenir;
      // yoksa sonraki ilk mesaj merkezin altında, ekran dışında kalırdı.
      _pivot = null;
      return const EmptyView(
        message: 'Henüz mesaj yok. İlk mesajı sen yaz.',
        icon: Icons.forum_outlined,
      );
    }

    final messages = chat.messages;
    // Merkez, liste ilk kez çizildiğinde bir kez belirlenir.
    final pivot = _pivot ??= messages.last;
    // Merkezin üstündeki liste yukarı doğru büyür: 0. sıra merkeze en
    // yakın, yani en yeni olandır. Bu yüzden ters çevrilir.
    final older = messages
        .where((m) => compareMessages(m, pivot) <= 0)
        .toList()
        .reversed
        .toList();
    final newer = messages.where((m) => compareMessages(m, pivot) > 0).toList();

    return Stack(
      children: [
        CustomScrollView(
          controller: _scroll,
          center: _centerKey,
          anchor: 1.0,
          slivers: [
            // Merkezin üstündeki parçalar ters sırayla dizilir: listede
            // önce yazılan, ekranda daha yukarıda durur.
            if (chat.loadingOlder)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            SliverList.builder(
              itemCount: older.length,
              itemBuilder: (context, i) => _bubble(older[i]),
            ),
            SliverList.builder(
              key: _centerKey,
              itemCount: newer.length,
              itemBuilder: (context, i) => _bubble(newer[i]),
            ),
          ],
        ),
        if (_showNewButton)
          Positioned(
            bottom: 12,
            left: 0,
            right: 0,
            child: Center(child: NewMessagesButton(onPressed: _scrollToBottom)),
          ),
      ],
    );
  }

  Widget _bubble(RoomMessage m) {
    final author = m.author ?? ChatAuthor.unknown;
    final isMine = m.userId == widget.myId;
    return ChatBubble(
      key: ValueKey<int>(m.id),
      body: m.body,
      createdAt: m.createdAt,
      isMine: isMine,
      username: author.username,
      avatarUrl: author.avatarUrl,
      onAuthorTap: () => showUserCard(
        context,
        userId: m.userId,
        username: author.username,
        avatarUrl: author.avatarUrl,
        isMe: isMine,
      ),
      // Kendi mesajını herkes, odadaki her mesajı oda sahibi siler.
      onLongPress: (isMine || _isOwner) ? () => _confirmDelete(m) : null,
    );
  }
}
