import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'package:rewsta/core/widgets/user_avatar.dart';
import 'package:rewsta/features/feed/models/post.dart';

// timeago varsayılan olarak İngilizce konuşur; Türkçe dil paketi bir kez
// kaydedilir.
bool _trRegistered = false;
String timeAgoTr(DateTime time) {
  if (!_trRegistered) {
    timeago.setLocaleMessages('tr', timeago.TrMessages());
    _trRegistered = true;
  }
  return timeago.format(time, locale: 'tr');
}

// Tek bir gönderinin kartı. Veri ve tıklama davranışları dışarıdan verilir;
// kart kendisi provider ya da rota bilmez, bu yüzden tek başına denenebilir.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.isMine,
    required this.onAuthorTap,
    required this.onContentTap,
    required this.onLike,
    this.onEdit,
    this.onDelete,
  });

  final Post post;
  final bool isMine;
  final VoidCallback onAuthorTap;
  final VoidCallback onContentTap;
  final VoidCallback onLike;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final imageUrl = post.imageUrl;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InkWell(
                  onTap: onAuthorTap,
                  borderRadius: BorderRadius.circular(24),
                  child: UserAvatar(
                    username: post.username,
                    avatarUrl: post.avatarUrl,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: onAuthorTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '@${post.username}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          timeAgoTr(post.createdAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Menü yalnızca kendi gönderimde görünür.
                if (isMine)
                  PopupMenuButton<String>(
                    tooltip: 'Gönderi menüsü',
                    onSelected: (value) {
                      if (value == 'edit') onEdit?.call();
                      if (value == 'delete') onDelete?.call();
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                      PopupMenuItem(value: 'delete', child: Text('Sil')),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(post.body),
            ),
            if (imageUrl != null && imageUrl.isNotEmpty) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    width: double.infinity,
                    height: 220,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => const SizedBox(
                      height: 220,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    errorWidget: (context, url, error) => const SizedBox(
                      height: 220,
                      child: Center(child: Icon(Icons.broken_image_outlined)),
                    ),
                  ),
                ),
              ),
            ],
            if (post.hasContentTag) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(Icons.movie_outlined, size: 18),
                  label: Text(post.contentTitle!),
                  onPressed: onContentTap,
                ),
              ),
            ],
            Row(
              children: [
                IconButton(
                  tooltip: post.likedByMe ? 'Beğeniyi geri al' : 'Beğen',
                  onPressed: onLike,
                  icon: Icon(
                    post.likedByMe ? Icons.favorite : Icons.favorite_border,
                    color: post.likedByMe ? colors.error : null,
                  ),
                ),
                Text('${post.likeCount}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
