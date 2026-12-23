import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/feed/providers.dart';
import 'package:rewsta/features/feed/widgets/post_list.dart';

// Akış: iki sekme. "Takip" takip ettiklerimin ve kendi gönderilerim,
// "Herkes" tüm gönderiler (yeni kullanıcının akışı boş kalmasın diye).
class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Akış'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Takip'),
              Tab(text: 'Herkes'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            PostList(
              provider: followingFeedProvider,
              emptyMessage:
                  'Henüz gönderi yok.\nBirini takip et ya da ilk gönderiyi sen paylaş.',
            ),
            PostList(
              provider: allFeedProvider,
              emptyMessage: 'Henüz kimse bir şey paylaşmadı.',
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Yeni gönderi',
          onPressed: () => context.push('/post/new'),
          child: const Icon(Icons.edit_outlined),
        ),
      ),
    );
  }
}
