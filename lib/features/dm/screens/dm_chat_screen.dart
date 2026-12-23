import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/core/widgets/user_avatar.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/dm/models/conversation.dart';
import 'package:rewsta/features/dm/models/dm_message.dart';
import 'package:rewsta/features/dm/providers.dart';
import 'package:rewsta/features/rooms/widgets/chat_bubble.dart';
import 'package:rewsta/features/rooms/widgets/chat_input.dart';
import 'package:rewsta/features/rooms/widgets/new_messages_button.dart';

// İki kişilik sohbet. Önce konuşma okunur (karşı taraf kim); taraf
// olmadığın konuşmada güvenlik kuralı satırı göstermez ve "bulunamadı"
// yazılır. Konuşma varsa sohbet kısmı kurulur ve Realtime aboneliği o zaman
// başlar.
class DmChatScreen extends ConsumerWidget {
  const DmChatScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversationAsync = ref.watch(conversationProvider(conversationId));
    final myId = ref.watch(currentUserProvider)?.id ?? '';
    final other = conversationAsync.value?.otherUser(myId);

    return Scaffold(
      appBar: AppBar(
        title: other == null ? const Text('Sohbet') : _DmTitle(user: other),
      ),
      body: conversationAsync.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorView(
          message: 'Konuşma yüklenemedi.',
          onRetry: () => ref.invalidate(conversationProvider(conversationId)),
        ),
        data: (conversation) => conversation == null
            ? const EmptyView(
                message: 'Konuşma bulunamadı.',
                icon: Icons.search_off,
              )
            : _DmChatView(
                conversationId: conversation.id,
                other: conversation.otherUser(myId),
                myId: myId,
              ),
      ),
    );
  }
}

// Üst çubuk: karşı tarafın avatarı ve adı; dokununca profili açılır.
class _DmTitle extends StatelessWidget {
  const _DmTitle({required this.user});

  final DmUser user;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/profile/${user.id}'),
      child: Row(
        children: [
          UserAvatar(
            username: user.username,
            avatarUrl: user.avatarUrl,
            radius: 16,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '@${user.username}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// Mesaj listesi + yazma kutusu. Kaydırma düzeni oda sohbetiyle aynıdır
// (bkz. room_screen.dart _ChatView): liste
// ortadan ikiye bölünmüş bir CustomScrollView; açılışta görülen ve sonradan
// yüklenen eski mesajlar merkezin üstüne, sonradan gelenler altına eklenir.
// Böylece yukarıda okurken yeni mesaj gelse de satırlar yerinde durur.
class _DmChatView extends ConsumerStatefulWidget {
  const _DmChatView({
    required this.conversationId,
    required this.other,
    required this.myId,
  });

  final String conversationId;
  final DmUser other;
  final String myId;

  @override
  ConsumerState<_DmChatView> createState() => _DmChatViewState();
}

class _DmChatViewState extends ConsumerState<_DmChatView> {
  final _scroll = ScrollController();
  final _centerKey = UniqueKey();
  bool _showNewButton = false;

  // Liste ilk çizildiğinde ekrandaki en yeni mesaj (merkez).
  DmMessage? _pivot;

  // En alta bu kadar pikselden yakınsa "en altta" sayılır.
  static const _bottomSlack = 80.0;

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
    if (_showNewButton && _atBottom) setState(() => _showNewButton = false);
    final pos = _scroll.position;
    if (pos.pixels <= pos.minScrollExtent + 200) {
      ref.read(dmChatProvider(widget.conversationId).notifier).loadOlder();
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

  // Liste uzadıktan (yeni mesaj ya da "Görüldü" yazısı) sonra en alta iner.
  void _scrollToBottomAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToBottom();
    });
  }

  Future<bool> _send(String text) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(dmChatProvider(widget.conversationId).notifier).send(text);
      return true;
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Mesaj gönderilemedi. Tekrar dene.')),
      );
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = dmChatProvider(widget.conversationId);
    final chat = ref.watch(provider);

    ref.listen(provider, (previous, next) {
      final before = previous?.messages ?? const <DmMessage>[];
      if (before.isEmpty || next.messages.isEmpty) return;
      final newest = next.messages.last;
      if (compareDmMessages(newest, before.last) > 0) {
        // Yeni mesaj geldi: kendi mesajımızsa ya da alttaysak aşağı inilir;
        // yukarıda okuyorsak yer bozulmaz, düğme çıkar.
        if (newest.senderId == widget.myId || _atBottom) {
          _scrollToBottomAfterFrame();
        } else if (!_showNewButton) {
          setState(() => _showNewButton = true);
        }
      } else if (newest.readAt != null &&
          before.last.readAt == null &&
          _atBottom) {
        // Son mesaj okundu: altına "Görüldü" eklendi; alttaysak görünsün.
        _scrollToBottomAfterFrame();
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

  Widget _buildList(DmChatState chat) {
    final notifier = ref.read(dmChatProvider(widget.conversationId).notifier);
    if (chat.loading && chat.messages.isEmpty) return const LoadingView();
    if (chat.error != null && chat.messages.isEmpty) {
      return ErrorView(
        message: 'Mesajlar yüklenemedi.',
        onRetry: notifier.loadInitial,
      );
    }
    if (chat.messages.isEmpty) {
      _pivot = null;
      return EmptyView(
        message: '@${widget.other.username} ile henüz mesajlaşmadınız. '
            'İlk mesajı sen yaz.',
        icon: Icons.chat_bubble_outline,
      );
    }

    final messages = chat.messages;
    final latest = messages.last;
    final pivot = _pivot ??= latest;
    final older = messages
        .where((m) => compareDmMessages(m, pivot) <= 0)
        .toList()
        .reversed
        .toList();
    final newer =
        messages.where((m) => compareDmMessages(m, pivot) > 0).toList();

    return Stack(
      children: [
        CustomScrollView(
          controller: _scroll,
          center: _centerKey,
          anchor: 1.0,
          slivers: [
            if (chat.loadingOlder)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            SliverList.builder(
              itemCount: older.length,
              itemBuilder: (context, i) => _bubble(older[i], latest),
            ),
            SliverList.builder(
              key: _centerKey,
              itemCount: newer.length,
              itemBuilder: (context, i) => _bubble(newer[i], latest),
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

  Widget _bubble(DmMessage m, DmMessage latest) {
    final isMine = m.senderId == widget.myId;
    final bubble = ChatBubble(
      body: m.body,
      createdAt: m.createdAt,
      isMine: isMine,
      username: widget.other.username,
      avatarUrl: widget.other.avatarUrl,
      // İki kişilik sohbette ad ve avatar üst çubukta; her balonda tekrar
      // gerekmez.
      showAuthor: false,
    );
    // "Görüldü" yalnızca en son mesaj bizimse ve karşı taraf okuduysa,
    // onun altında gösterilir (her mesajın altında tekrar etmesin).
    final seen = isMine && m.id == latest.id && m.readAt != null;
    if (!seen) return KeyedSubtree(key: ValueKey<int>(m.id), child: bubble);
    return Column(
      key: ValueKey<int>(m.id),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        bubble,
        Padding(
          padding: const EdgeInsets.only(right: 16, bottom: 4),
          child: Text(
            'Görüldü',
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
