import 'package:rewsta/features/rooms/spoiler_check.dart';

// rooms tablosundaki bir oda. Oda sahibinin kullanıcı adı ve içerik bilgisi
// aynı sorguda join ile gelir; böylece liste ve sohbet üst çubuğu ayrıca
// istek atmadan çizilir.
class Room {
  const Room({
    required this.id,
    required this.contentId,
    required this.ownerId,
    required this.title,
    required this.createdAt,
    required this.lastMessageAt,
    this.spoilerSeason,
    this.spoilerEpisode,
    this.ownerUsername = '',
    this.contentTitle,
    this.mediaType,
    this.tmdbId,
  });

  final String id;
  final int contentId;
  final String ownerId;
  final String title;
  final DateTime createdAt;
  final DateTime lastMessageAt;

  // İkisi birden null ise oda spoilersızdır (veritabanında check kuralı var).
  // Filmde spoilerli oda: sezon 0, bölüm 1.
  final int? spoilerSeason;
  final int? spoilerEpisode;

  // owner:profiles(username) join'i.
  final String ownerUsername;

  // content:contents(title, media_type, tmdb_id) join'i. Oda listesinde
  // içerik zaten bilindiği için orada istenmez, null kalabilir.
  final String? contentTitle;
  final String? mediaType;
  final int? tmdbId;

  bool get isSpoilerFree => spoilerSeason == null || spoilerEpisode == null;

  // Ekrandaki etiket: "Spoilersız", "S2 B5'e kadar" ya da "Spoiler içerir".
  String spoilerLabel({required bool isMovie}) => roomSpoilerLabel(
    season: spoilerSeason,
    episode: spoilerEpisode,
    isMovie: isMovie,
  );

  factory Room.fromMap(Map<String, dynamic> map) {
    final owner = map['owner'] as Map<String, dynamic>?;
    final content = map['content'] as Map<String, dynamic>?;
    return Room(
      id: map['id'] as String,
      contentId: (map['content_id'] as num).toInt(),
      ownerId: map['owner_id'] as String,
      title: map['title'] as String,
      spoilerSeason: (map['spoiler_season'] as num?)?.toInt(),
      spoilerEpisode: (map['spoiler_episode'] as num?)?.toInt(),
      createdAt: DateTime.parse(map['created_at'] as String),
      lastMessageAt: DateTime.parse(map['last_message_at'] as String),
      ownerUsername: owner?['username'] as String? ?? '',
      contentTitle: content?['title'] as String?,
      mediaType: content?['media_type'] as String?,
      tmdbId: (content?['tmdb_id'] as num?)?.toInt(),
    );
  }
}
