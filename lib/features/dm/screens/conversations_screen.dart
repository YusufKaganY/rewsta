import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/widgets/empty_view.dart';
import 'package:rewsta/core/widgets/error_view.dart';
import 'package:rewsta/core/widgets/loading_view.dart';
import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/dm/models/conversation.dart';
import 'package:rewsta/features/dm/providers.dart';
import 'package:rewsta/features/dm/widgets/conversation_tile.dart';

// Mesajlar sekmesi: kullanıcının konuşmaları, son mesaja göre sıralı.
// Liste conversationsProvider'ın tek Realtime kanalıyla kendiliğinden
// güncellenir; aşağı çekince elle de yenilenir.
class ConversationsScreen extends ConsumerWidget {
  const ConversationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(conversationsProvider);
    final myId = ref.watch(currentUserProvider)?.id ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Mesajlar')),
      body: conversations.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorView(
          message: 'Konuşmalar yüklenemedi.',
          onRetry: () => ref.invalidate(conversationsProvider),
        ),
        data: (list) => _ConversationList(conversations: list, myId: myId),
      ),
    );
  }
}

class _ConversationList extends ConsumerWidget {
  const _ConversationList({required this.conversations, required this.myId});

  final List<Conversation> conversations;
  final String myId;

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref.read(conversationsProvider.notifier).refresh();
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Konuşmalar yenilenemedi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // AlwaysScrollable: liste kısa ya da boşken de aşağı çekip yenilenebilsin.
    const physics = AlwaysScrollableScrollPhysics();
    return RefreshIndicator(
      onRefresh: () => _refresh(context, ref),
      child: conversations.isEmpty
          ? ListView(
              physics: physics,
              children: const [
                SizedBox(height: 80),
                EmptyView(
                  message:
                      'Henüz mesajın yok.\nBir profilde ya da oda sohbetinde '
                      'bir kullanıcıya dokunup "Mesaj at" ile konuşma '
                      'başlatabilirsin.',
                  icon: Icons.chat_bubble_outline,
                ),
              ],
            )
          : ListView.separated(
              physics: physics,
              itemCount: conversations.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final c = conversations[i];
                return ConversationTile(
                  key: ValueKey(c.id),
                  conversation: c,
                  myId: myId,
                  onTap: () => context.push('/messages/${c.id}'),
                );
              },
            ),
    );
  }
}
