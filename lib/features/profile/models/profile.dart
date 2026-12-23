// Profil ekranının ihtiyaç duyduğu düz veri sınıfları. Supabase'ten gelen
// Map'ler burada Dart nesnesine çevrilir; ekranlar ham Map görmez.

// profiles tablosundaki bir satır.
class Profile {
  const Profile({
    required this.id,
    required this.username,
    required this.displayName,
    required this.bio,
    this.avatarUrl,
  });

  final String id;
  final String username;
  final String displayName;
  final String bio;
  final String? avatarUrl;

  factory Profile.fromMap(Map<String, dynamic> map) {
    return Profile(
      id: map['id'] as String,
      username: map['username'] as String,
      displayName: (map['display_name'] as String?) ?? '',
      bio: (map['bio'] as String?) ?? '',
      avatarUrl: map['avatar_url'] as String?,
    );
  }
}

// profile_stats(user_id) fonksiyonunun döndürdüğü sayaçlar.
class ProfileStats {
  const ProfileStats({
    required this.followers,
    required this.following,
    required this.ratings,
    required this.posts,
  });

  final int followers;
  final int following;
  final int ratings;
  final int posts;

  factory ProfileStats.fromMap(Map<String, dynamic> map) {
    return ProfileStats(
      followers: (map['followers'] as num?)?.toInt() ?? 0,
      following: (map['following'] as num?)?.toInt() ?? 0,
      ratings: (map['ratings'] as num?)?.toInt() ?? 0,
      posts: (map['posts'] as num?)?.toInt() ?? 0,
    );
  }

  ProfileStats copyWith({int? followers}) {
    return ProfileStats(
      followers: followers ?? this.followers,
      following: following,
      ratings: ratings,
      posts: posts,
    );
  }
}

// Ekranın bir seferde gösterdiği her şey: profil + sayaçlar + "ben bu kişiyi
// takip ediyor muyum". Tek nesne olunca iyimser takip güncellemesi (sayaç ve
// düğme birlikte değişir) tek yerde yapılabiliyor.
class ProfileSummary {
  const ProfileSummary({
    required this.profile,
    required this.stats,
    required this.isFollowing,
  });

  final Profile profile;
  final ProfileStats stats;
  final bool isFollowing;

  // Takip durumu değişince takipçi sayısı da bir artar ya da azalır.
  ProfileSummary withFollowing(bool value) {
    final delta = value == isFollowing ? 0 : (value ? 1 : -1);
    return ProfileSummary(
      profile: profile,
      stats: stats.copyWith(followers: stats.followers + delta),
      isFollowing: value,
    );
  }
}

// "Puanlar" sekmesindeki bir satır: ratings satırı + contents'ten birkaç alan.
class ProfileRating {
  const ProfileRating({
    required this.score,
    required this.tmdbId,
    required this.mediaType,
    required this.title,
    this.posterPath,
  });

  final int score;
  final int tmdbId;
  final String mediaType;
  final String title;
  final String? posterPath;

  // Beklenen biçim: {score: 8, contents: {tmdb_id, media_type, title, poster_path}}
  factory ProfileRating.fromMap(Map<String, dynamic> map) {
    final content = map['contents'] as Map<String, dynamic>;
    return ProfileRating(
      score: (map['score'] as num).toInt(),
      tmdbId: (content['tmdb_id'] as num).toInt(),
      mediaType: content['media_type'] as String,
      title: content['title'] as String,
      posterPath: content['poster_path'] as String?,
    );
  }
}

// "Gönderiler" sekmesindeki bir satır.
class ProfilePost {
  const ProfilePost({
    required this.id,
    required this.body,
    required this.createdAt,
    this.imageUrl,
  });

  final int id;
  final String body;
  final String? imageUrl;
  final DateTime createdAt;

  factory ProfilePost.fromMap(Map<String, dynamic> map) {
    return ProfilePost(
      id: (map['id'] as num).toInt(),
      body: map['body'] as String,
      imageUrl: map['image_url'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

// Takipçi / takip listesindeki kullanıcı. Profil modelinin küçük hali.
class FollowUser {
  const FollowUser({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl,
  });

  final String id;
  final String username;
  final String displayName;
  final String? avatarUrl;

  factory FollowUser.fromMap(Map<String, dynamic> map) {
    return FollowUser(
      id: map['id'] as String,
      username: map['username'] as String,
      displayName: (map['display_name'] as String?) ?? '',
      avatarUrl: map['avatar_url'] as String?,
    );
  }
}
