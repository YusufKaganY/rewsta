// Akıştaki bir gönderi. Yazar ve içerik bilgisi Supabase join'i ile aynı
// sorguda geldiği için kart çizerken ekstra istek atılmaz.
class Post {
  const Post({
    required this.id,
    required this.userId,
    required this.body,
    required this.createdAt,
    required this.username,
    this.displayName = '',
    this.avatarUrl,
    this.imageUrl,
    this.contentId,
    this.contentTitle,
    this.contentPosterPath,
    this.tmdbId,
    this.mediaType,
    this.likeCount = 0,
    this.likedByMe = false,
  });

  final int id;
  final String userId;
  final String body;
  final DateTime createdAt;

  // Yazar (profiles join'i).
  final String username;
  final String displayName;
  final String? avatarUrl;

  final String? imageUrl;

  // İçerik etiketi (contents join'i); etiket yoksa hepsi null.
  final int? contentId;
  final String? contentTitle;
  final String? contentPosterPath;
  final int? tmdbId;
  final String? mediaType;

  final int likeCount;
  final bool likedByMe;

  bool get hasContentTag =>
      contentTitle != null && tmdbId != null && mediaType != null;

  // "Ben beğendim mi" bilgisi ayrı bir sorgudan geldiği için fromMap onu
  // parametre olarak alır; gönderi satırının kendisinde bu bilgi yoktur.
  factory Post.fromMap(Map<String, dynamic> map, {bool likedByMe = false}) {
    final author = (map['author'] as Map<String, dynamic>?) ?? const {};
    final content = map['content'] as Map<String, dynamic>?;

    // post_likes(count) sorgusu [{"count": 3}] biçiminde döner.
    var likeCount = 0;
    final likes = map['post_likes'];
    if (likes is List && likes.isNotEmpty) {
      likeCount = (likes.first as Map<String, dynamic>)['count'] as int? ?? 0;
    }

    return Post(
      id: map['id'] as int,
      userId: map['user_id'] as String,
      body: map['body'] as String,
      imageUrl: map['image_url'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      username: author['username'] as String? ?? '',
      displayName: author['display_name'] as String? ?? '',
      avatarUrl: author['avatar_url'] as String?,
      contentId: map['content_id'] as int?,
      contentTitle: content?['title'] as String?,
      contentPosterPath: content?['poster_path'] as String?,
      tmdbId: content?['tmdb_id'] as int?,
      mediaType: content?['media_type'] as String?,
      likeCount: likeCount,
      likedByMe: likedByMe,
    );
  }

  Post copyWith({String? body, int? likeCount, bool? likedByMe}) {
    return Post(
      id: id,
      userId: userId,
      body: body ?? this.body,
      createdAt: createdAt,
      username: username,
      displayName: displayName,
      avatarUrl: avatarUrl,
      imageUrl: imageUrl,
      contentId: contentId,
      contentTitle: contentTitle,
      contentPosterPath: contentPosterPath,
      tmdbId: tmdbId,
      mediaType: mediaType,
      likeCount: likeCount ?? this.likeCount,
      likedByMe: likedByMe ?? this.likedByMe,
    );
  }
}
