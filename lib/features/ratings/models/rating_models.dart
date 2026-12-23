// Puanlama ve izleme ilerlemesi modelleri.

// Kullanıcının bir içeriğe verdiği puan ve yorum.
class MyRating {
  const MyRating({required this.score, this.review});

  final int score; // 1-10
  final String? review;

  factory MyRating.fromMap(Map<String, dynamic> map) =>
      MyRating(score: map['score'] as int, review: map['review'] as String?);
}

// İçeriğin Rewsta ortalaması. avg null ise henüz kimse puanlamamıştır.
class ContentStats {
  const ContentStats({this.average, this.count = 0});

  final double? average;
  final int count;

  bool get hasRatings => count > 0 && average != null;

  factory ContentStats.fromMap(Map<String, dynamic> map) => ContentStats(
    average: (map['avg_score'] as num?)?.toDouble(),
    count: (map['rating_count'] as num?)?.toInt() ?? 0,
  );
}

// Yorumlar listesindeki bir satır: puanı veren kişi + puan + yorum.
class ReviewItem {
  const ReviewItem({
    required this.userId,
    required this.username,
    required this.score,
    required this.review,
    this.avatarUrl,
  });

  final String userId;
  final String username;
  final String? avatarUrl;
  final int score;
  final String review;

  // ratings satırı, profiles tablosuyla birleştirilmiş (join) gelir:
  // { user_id, score, review, profiles: { username, avatar_url } }
  factory ReviewItem.fromMap(Map<String, dynamic> map) {
    final profile = map['profiles'] as Map<String, dynamic>?;
    return ReviewItem(
      userId: map['user_id'] as String,
      username: profile?['username'] as String? ?? 'kullanıcı',
      avatarUrl: profile?['avatar_url'] as String?,
      score: map['score'] as int,
      review: map['review'] as String? ?? '',
    );
  }
}

// Nereye kadar izlendi. Film için season = 0, episode = 0 (izlemedi) / 1 (izledi).
class WatchProgress {
  const WatchProgress({required this.season, required this.episode});

  final int season;
  final int episode;

  factory WatchProgress.fromMap(Map<String, dynamic> map) => WatchProgress(
    season: map['season'] as int,
    episode: map['episode'] as int,
  );
}
