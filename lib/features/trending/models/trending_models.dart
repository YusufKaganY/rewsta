import 'package:rewsta/features/rooms/models/room.dart';

// trending_contents RPC'sinin döndürdüğü bir satır.
class TrendingContent {
  const TrendingContent({
    required this.id,
    required this.tmdbId,
    required this.mediaType,
    required this.isAnime,
    required this.title,
    required this.score,
    this.posterPath,
    this.releaseYear,
  });

  final int id;
  final int tmdbId;
  final String mediaType; // 'movie' ya da 'tv'
  final bool isAnime;
  final String title;
  final String? posterPath;
  final int? releaseYear;

  // Uygulama içi etkinlik puanı: oda mesajı 1, puan 3, etiketli gönderi 2.
  final int score;

  // Anime ayrı bir media_type değildir; is_anime bayrağı önceliklidir.
  String get typeLabel {
    if (isAnime) return 'Anime';
    return mediaType == 'movie' ? 'Film' : 'Dizi';
  }

  factory TrendingContent.fromMap(Map<String, dynamic> map) {
    return TrendingContent(
      id: (map['id'] as num).toInt(),
      tmdbId: (map['tmdb_id'] as num).toInt(),
      mediaType: map['media_type'] as String,
      isAnime: map['is_anime'] as bool? ?? false,
      title: map['title'] as String? ?? '',
      posterPath: map['poster_path'] as String?,
      releaseYear: (map['release_year'] as num?)?.toInt(),
      score: (map['score'] as num?)?.toInt() ?? 0,
    );
  }
}

// active_rooms RPC'sinin döndürdüğü bir satır.
class ActiveRoom {
  const ActiveRoom({
    required this.id,
    required this.contentId,
    required this.ownerId,
    required this.title,
    required this.lastMessageAt,
    required this.messageCount,
    required this.contentTitle,
    required this.mediaType,
    required this.tmdbId,
    this.spoilerSeason,
    this.spoilerEpisode,
    this.posterPath,
  });

  final String id;
  final int contentId;
  final String ownerId;
  final String title;
  final int? spoilerSeason;
  final int? spoilerEpisode;
  final DateTime lastMessageAt;

  // Yalnızca son 24 saatteki mesajlar sayılır.
  final int messageCount;
  final String contentTitle;
  final String? posterPath;
  final String mediaType;
  final int tmdbId;

  bool get isMovie => mediaType == 'movie';

  // Spoiler denetimi (openRoomWithSpoilerCheck) Room ister. Fonksiyon sahip
  // adını ve oluşturma zamanını döndürmez; denetim bunları kullanmadığı için
  // boş / son mesaj zamanı konur.
  Room toRoom() => Room(
    id: id,
    contentId: contentId,
    ownerId: ownerId,
    title: title,
    createdAt: lastMessageAt,
    lastMessageAt: lastMessageAt,
    spoilerSeason: spoilerSeason,
    spoilerEpisode: spoilerEpisode,
    contentTitle: contentTitle,
    mediaType: mediaType,
    tmdbId: tmdbId,
  );

  factory ActiveRoom.fromMap(Map<String, dynamic> map) {
    return ActiveRoom(
      id: map['id'] as String,
      contentId: (map['content_id'] as num).toInt(),
      ownerId: map['owner_id'] as String,
      title: map['title'] as String,
      spoilerSeason: (map['spoiler_season'] as num?)?.toInt(),
      spoilerEpisode: (map['spoiler_episode'] as num?)?.toInt(),
      lastMessageAt: DateTime.parse(map['last_message_at'] as String),
      messageCount: (map['message_count'] as num).toInt(),
      contentTitle: map['content_title'] as String? ?? '',
      posterPath: map['poster_path'] as String?,
      mediaType: map['media_type'] as String,
      tmdbId: (map['tmdb_id'] as num).toInt(),
    );
  }
}

// taste_match RPC'sinin tek satırı. Ortak içerik 3'ten azsa yüzde null gelir.
class TasteMatch {
  const TasteMatch({required this.commonCount, this.matchPercent});

  final int commonCount;
  final int? matchPercent;

  factory TasteMatch.fromMap(Map<String, dynamic> map) => TasteMatch(
    commonCount: (map['common_count'] as num?)?.toInt() ?? 0,
    matchPercent: (map['match_percent'] as num?)?.toInt(),
  );
}
