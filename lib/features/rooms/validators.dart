// Oda formlarının doğrulamaları. Veritabanındaki check kuralıyla aynı sınır
// (btrim(title) 3-60); kullanıcı sunucu hatası yerine anlaşılır mesaj görsün.

String? validateRoomTitle(String? value) {
  final text = (value ?? '').trim();
  if (text.length < 3) return 'Başlık en az 3 karakter olmalı.';
  if (text.length > 60) return 'Başlık en çok 60 karakter olabilir.';
  return null;
}

// Dizide "bölüme kadar" seçildiyse sezon ve bölüm ikisi de seçilmiş olmalı.
String? validateSpoilerLevel({
  required bool hasSpoiler,
  required int? season,
  required int? episode,
}) {
  if (!hasSpoiler) return null;
  if (season == null || episode == null) return 'Sezon ve bölüm seç.';
  return null;
}

// Mesaj gövdesi: boşluktan ibaret olamaz, en çok 1000 karakter.
bool isValidMessageBody(String text) {
  final trimmed = text.trim();
  return trimmed.isNotEmpty && trimmed.length <= 1000;
}
