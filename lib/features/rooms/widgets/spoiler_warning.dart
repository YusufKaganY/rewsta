import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/auth/providers.dart';
import 'package:rewsta/features/ratings/models/rating_models.dart';
import 'package:rewsta/features/ratings/providers.dart';
import 'package:rewsta/features/rooms/models/room.dart';
import 'package:rewsta/features/rooms/spoiler_check.dart';

// Odaya girmenin tek yolu. Girmeden önce kullanıcının izleme ilerlemesi
// odanın spoiler seviyesiyle karşılaştırılır; gerideyse onay sorulur.
// Kullanıcı odaya girdiyse true döner.
//
// Odayı başka bir ekrandan açacak kod da (ör. Keşfet'teki aktif odalar)
// doğrudan context.push yerine bunu çağırmalı; yoksa uyarı atlanır.
Future<bool> openRoomWithSpoilerCheck(
  BuildContext context,
  WidgetRef ref, {
  required Room room,
  required bool isMovie,
}) async {
  final router = GoRouter.of(context);
  final myId = ref.read(currentUserProvider)?.id;

  // Spoilersız odada ve kendi açtığın odada soru sorulmaz.
  if (!room.isSpoilerFree && room.ownerId != myId) {
    WatchProgress? progress;
    try {
      progress = await ref.read(watchProgressProvider(room.contentId).future);
    } catch (_) {
      // İlerleme okunamadıysa "bilinmiyor" sayılır ve uyarı gösterilir.
      progress = null;
    }
    final warn = needsSpoilerWarning(
      roomSeason: room.spoilerSeason,
      roomEpisode: room.spoilerEpisode,
      progress: progress,
    );
    if (warn) {
      if (!context.mounted) return false;
      final go = await showDialog<bool>(
        context: context,
        builder: (_) => SpoilerWarningDialog(
          roomLevel: room.spoilerLabel(isMovie: isMovie),
          userLevel: progressLabel(progress, isMovie: isMovie),
        ),
      );
      if (go != true) return false;
    }
  }

  await router.push('/room/${room.id}');
  return true;
}

// "Bu odada spoiler olabilir" penceresi. "Yine de gir" true, "Vazgeç" false
// döner.
class SpoilerWarningDialog extends StatelessWidget {
  const SpoilerWarningDialog({
    super.key,
    required this.roomLevel,
    required this.userLevel,
  });

  final String roomLevel; // ör. "S2 B5'e kadar"
  final String userLevel; // ör. "S1 B3" ya da "İlerleme işaretlemedin"

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded),
      title: const Text('Spoiler uyarısı'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bu odada henüz izlemediğin yerlerden konuşuluyor olabilir.',
          ),
          const SizedBox(height: 12),
          Text('Oda seviyesi: $roomLevel'),
          Text('Senin yerin: $userLevel'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Yine de gir'),
        ),
      ],
    );
  }
}
