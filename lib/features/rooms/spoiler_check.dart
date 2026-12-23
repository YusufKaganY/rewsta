import 'package:rewsta/features/ratings/models/rating_models.dart';

// Spoiler kararları. Arayüzden bağımsız saf fonksiyonlar: ekran açmadan
// tek başına test edilebilirler (test/rooms/spoiler_check_test.dart).

// Kullanıcı odaya girmeden önce uyarılmalı mı?
//
// Oda seviyesi (sezon, bölüm) ile kullanıcının izleme ilerlemesi
// karşılaştırılır: önce sezon, sezonlar eşitse bölüm. Kullanıcı odanın
// seviyesine ulaşmamışsa uyarılır. Film de aynı kuralla çalışır: oda (0, 1),
// "izlemedim" (0, 0) ondan geride, "izledim" (0, 1) eşittir.
//
// İlerleme hiç işaretlenmemişse (null) nerede olduğunu bilmediğimiz için
// uyarırız; yanlışlıkla spoiler yemek, bir kez fazladan onay vermekten kötü.
bool needsSpoilerWarning({
  required int? roomSeason,
  required int? roomEpisode,
  required WatchProgress? progress,
}) {
  if (roomSeason == null || roomEpisode == null) return false; // spoilersız
  if (progress == null) return true;
  if (progress.season != roomSeason) return progress.season < roomSeason;
  return progress.episode < roomEpisode;
}

// Oda etiketi: "Spoilersız", filmde "Spoiler içerir", dizide "S2 B5'e kadar".
String roomSpoilerLabel({
  required int? season,
  required int? episode,
  required bool isMovie,
}) {
  if (season == null || episode == null) return 'Spoilersız';
  if (isMovie) return 'Spoiler içerir';
  return 'S$season B${withDative(episode)} kadar';
}

// Uyarı penceresinde "sen buradasın" metni.
String progressLabel(WatchProgress? progress, {required bool isMovie}) {
  if (progress == null) return 'İlerleme işaretlemedin';
  if (isMovie) {
    return progress.episode >= 1 ? 'İzledin' : 'İzlemedin olarak işaretli';
  }
  return 'S${progress.season} B${progress.episode}';
}

// Sayıya Türkçe yönelme eki: 5 -> "5'e", 6 -> "6'ya", 40 -> "40'a".
// Ek, sayının okunuşundaki son kelimeye göre seçilir (beş-e, altı-ya, kırk-a).
String withDative(int n) {
  const ones = ["'e", "'ye", "'e", "'e", "'e", "'ya", "'ye", "'e", "'a"];
  const tens = ["'a", "'ye", "'a", "'a", "'ye", "'a", "'e", "'e", "'a"];
  final suffix = n % 10 != 0
      ? ones[n % 10 - 1] // bir, iki, üç ... dokuz
      : n % 100 != 0
      ? tens[(n % 100) ~/ 10 - 1] // on, yirmi ... doksan
      : "'e"; // yüz, bin
  return '$n$suffix';
}
