import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/tmdb_image.dart';

// Afiş görseli. Afiş yoksa ya da yüklenemezse film simgesi gösterilir; boş
// bir kutu yerine "burada bir afiş olmalıydı" hissi verir.
class PosterImage extends StatelessWidget {
  const PosterImage({super.key, required this.posterPath, this.width = 56});

  final String? posterPath;
  final double width;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // TMDB afişleri 2:3 oranındadır.
    final height = width * 1.5;
    final url = tmdbPosterUrl(posterPath);

    final placeholder = Container(
      width: width,
      height: height,
      color: colors.surfaceContainerHighest,
      child: Icon(Icons.movie_outlined, color: colors.onSurfaceVariant),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: url == null
          ? placeholder
          : CachedNetworkImage(
              imageUrl: url,
              width: width,
              height: height,
              fit: BoxFit.cover,
              placeholder: (_, _) => placeholder,
              errorWidget: (_, _, _) => placeholder,
            ),
    );
  }
}
