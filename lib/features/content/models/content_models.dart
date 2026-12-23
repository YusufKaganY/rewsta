// TMDB'den gelen içerik modelleri. Düz Dart sınıfları; kod üretimi yok.

// Arama listesindeki tek satır.
class ContentSummary {
  const ContentSummary({
    required this.tmdbId,
    required this.mediaType,
    required this.isAnime,
    required this.title,
    this.posterPath,
    this.releaseYear,
  });

  final int tmdbId;
  final String mediaType; // 'movie' ya da 'tv'
  final bool isAnime;
  final String title;
  final String? posterPath;
  final int? releaseYear;

  // search/multi yanıtındaki bir kayıt. Film ve dizide başlık/tarih alan adları
  // farklıdır (title/release_date ve name/first_air_date).
  factory ContentSummary.fromSearchJson(Map<String, dynamic> json) {
    final mediaType = json['media_type'] as String;
    final isMovie = mediaType == 'movie';
    final genreIds = (json['genre_ids'] as List? ?? const []).cast<int>();
    return ContentSummary(
      tmdbId: json['id'] as int,
      mediaType: mediaType,
      isAnime: detectAnime(genreIds, json['original_language'] as String?),
      title: (isMovie ? json['title'] : json['name']) as String? ?? '',
      posterPath: json['poster_path'] as String?,
      releaseYear: yearFromDate(
        (isMovie ? json['release_date'] : json['first_air_date']) as String?,
      ),
    );
  }

  // Ekranda "Anime / Dizi / Film" etiketi.
  String get typeLabel {
    if (isAnime) return 'Anime';
    return mediaType == 'tv' ? 'Dizi' : 'Film';
  }
}

// Dizinin bir sezonu. Bölüm seçicisi için bölüm sayısı gerekir.
class SeasonInfo {
  const SeasonInfo({required this.number, required this.episodeCount});

  final int number;
  final int episodeCount;
}

// İçerik detay sayfasının verisi.
class ContentDetail {
  const ContentDetail({
    required this.tmdbId,
    required this.mediaType,
    required this.isAnime,
    required this.title,
    required this.overview,
    required this.genres,
    this.posterPath,
    this.releaseYear,
    this.runtimeMinutes,
    this.seasons = const [],
  });

  final int tmdbId;
  final String mediaType;
  final bool isAnime;
  final String title;
  final String overview;
  final String? posterPath;
  final int? releaseYear;
  final List<String> genres;
  final int? runtimeMinutes; // film süresi; dizide bölüm süresi
  final List<SeasonInfo> seasons; // yalnızca dizide dolu

  factory ContentDetail.fromJson(String mediaType, Map<String, dynamic> json) {
    final isMovie = mediaType == 'movie';
    final genreList = (json['genres'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final genreIds = genreList.map((g) => g['id'] as int).toList();

    // Dizide süre "episode_run_time" listesinde gelir, boş olabilir.
    int? runtime;
    if (isMovie) {
      runtime = json['runtime'] as int?;
    } else {
      final runTimes = json['episode_run_time'] as List? ?? const [];
      if (runTimes.isNotEmpty) runtime = runTimes.first as int;
    }

    // Sezon 0 TMDB'de "Özel bölümler"dir; izleme ilerlemesinde film için 0
    // kullandığımızdan karışmasın diye listeye almıyoruz.
    final seasons = <SeasonInfo>[];
    if (!isMovie) {
      for (final s in (json['seasons'] as List? ?? const [])) {
        final map = s as Map<String, dynamic>;
        final number = map['season_number'] as int;
        if (number < 1) continue;
        seasons.add(
          SeasonInfo(
            number: number,
            episodeCount: map['episode_count'] as int? ?? 0,
          ),
        );
      }
    }

    return ContentDetail(
      tmdbId: json['id'] as int,
      mediaType: mediaType,
      isAnime: detectAnime(genreIds, json['original_language'] as String?),
      title: (isMovie ? json['title'] : json['name']) as String? ?? '',
      overview: json['overview'] as String? ?? '',
      posterPath: json['poster_path'] as String?,
      releaseYear: yearFromDate(
        (isMovie ? json['release_date'] : json['first_air_date']) as String?,
      ),
      genres: genreList.map((g) => g['name'] as String).toList(),
      runtimeMinutes: runtime,
      seasons: seasons,
    );
  }

  String get typeLabel {
    if (isAnime) return 'Anime';
    return mediaType == 'tv' ? 'Dizi' : 'Film';
  }
}

// TMDB'de anime ayrı bir tür değil: türü Animasyon (16) ve orijinal dili
// Japonca olan içeriği anime sayıyoruz.
bool detectAnime(List<int> genreIds, String? originalLanguage) {
  return genreIds.contains(16) && originalLanguage == 'ja';
}

// "2021-05-14" -> 2021. Tarih boş ya da bozuksa null.
int? yearFromDate(String? date) {
  if (date == null || date.length < 4) return null;
  return int.tryParse(date.substring(0, 4));
}
