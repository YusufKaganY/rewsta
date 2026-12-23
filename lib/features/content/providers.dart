import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:rewsta/core/env.dart';
import 'package:rewsta/core/supabase.dart';
import 'package:rewsta/features/content/data/content_repository.dart';
import 'package:rewsta/features/content/data/tmdb_api.dart';
import 'package:rewsta/features/content/models/content_models.dart';

// Testte bu provider sahte bir repository ile değiştirilir.
final contentRepositoryProvider = Provider<ContentRepository>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return ContentRepository(
    tmdb: TmdbApi(client: client, apiKey: Env.tmdbApiKey),
    db: supabase,
  );
});

// Arama metni -> sonuçlar. family kullanıldığı için her metin ayrı önbelleğe
// alınır; aynı kelimeyi tekrar yazınca TMDB'ye yeniden gidilmez.
final searchResultsProvider =
    FutureProvider.family<List<ContentSummary>, String>(
      (ref, query) => ref.watch(contentRepositoryProvider).search(query),
    );

// Detay sayfasının anahtarı: (tür, TMDB id). Record'lar eşitlik karşılaştırması
// kendiliğinden yaptığı için family anahtarı olarak kullanılabilir.
typedef ContentKey = ({String mediaType, int tmdbId});

final contentDetailProvider = FutureProvider.family<ContentDetail, ContentKey>(
  (ref, key) => ref
      .watch(contentRepositoryProvider)
      .fetchDetail(key.mediaType, key.tmdbId),
);

// İçeriğin contents tablosundaki id'si; henüz yazılmamışsa null.
final contentIdProvider = FutureProvider.family<int?, ContentKey>(
  (ref, key) => ref
      .watch(contentRepositoryProvider)
      .findContentId(key.mediaType, key.tmdbId),
);
