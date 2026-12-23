/// TMDB afiş yolundan tam adres üretir. Yol boşsa null döner; çağıran
/// taraf bu durumda yer tutucu simge gösterir.
/// w342: liste ve kart için yeterli, mobil veriyi gereksiz yormayan boyut.
String? tmdbPosterUrl(String? posterPath) {
  if (posterPath == null || posterPath.isEmpty) return null;
  return 'https://image.tmdb.org/t/p/w342$posterPath';
}
