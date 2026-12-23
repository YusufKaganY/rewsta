import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/features/ratings/models/rating_models.dart';
import 'package:rewsta/features/rooms/spoiler_check.dart';

void main() {
  bool warn(int? season, int? episode, WatchProgress? progress) =>
      needsSpoilerWarning(
        roomSeason: season,
        roomEpisode: episode,
        progress: progress,
      );

  group('needsSpoilerWarning (dizi, oda S2 B5)', () {
    test('önceki sezondaysa geride: uyarı', () {
      expect(warn(2, 5, const WatchProgress(season: 1, episode: 9)), isTrue);
    });

    test('aynı sezon, önceki bölüm: uyarı', () {
      expect(warn(2, 5, const WatchProgress(season: 2, episode: 4)), isTrue);
    });

    test('tam o bölümde: uyarı yok', () {
      expect(warn(2, 5, const WatchProgress(season: 2, episode: 5)), isFalse);
    });

    test('ileride (aynı sezon sonraki bölüm): uyarı yok', () {
      expect(warn(2, 5, const WatchProgress(season: 2, episode: 8)), isFalse);
    });

    test('ileride (sonraki sezonun ilk bölümü): uyarı yok', () {
      // Bölüm numarası küçük olsa da sezon önce karşılaştırılır.
      expect(warn(2, 5, const WatchProgress(season: 3, episode: 1)), isFalse);
    });

    test('ilerleme işaretlenmemiş: uyarı', () {
      expect(warn(2, 5, null), isTrue);
    });
  });

  group('spoilersız oda', () {
    test('ilerleme ne olursa olsun uyarı yok', () {
      expect(warn(null, null, null), isFalse);
      expect(
        warn(null, null, const WatchProgress(season: 1, episode: 1)),
        isFalse,
      );
    });
  });

  group('film (oda: sezon 0, bölüm 1)', () {
    test('izlemedim (0, 0): uyarı', () {
      expect(warn(0, 1, const WatchProgress(season: 0, episode: 0)), isTrue);
    });

    test('izledim (0, 1): uyarı yok', () {
      expect(warn(0, 1, const WatchProgress(season: 0, episode: 1)), isFalse);
    });

    test('hiç işaretlenmemiş: uyarı', () {
      expect(warn(0, 1, null), isTrue);
    });
  });

  group('etiketler', () {
    test('oda etiketi', () {
      expect(
        roomSpoilerLabel(season: null, episode: null, isMovie: false),
        'Spoilersız',
      );
      expect(
        roomSpoilerLabel(season: 2, episode: 5, isMovie: false),
        "S2 B5'e kadar",
      );
      expect(
        roomSpoilerLabel(season: 0, episode: 1, isMovie: true),
        'Spoiler içerir',
      );
    });

    test('Türkçe yönelme eki', () {
      expect(withDative(1), "1'e");
      expect(withDative(2), "2'ye");
      expect(withDative(6), "6'ya");
      expect(withDative(9), "9'a");
      expect(withDative(10), "10'a");
      expect(withDative(20), "20'ye");
      expect(withDative(40), "40'a");
      expect(withDative(100), "100'e");
      expect(withDative(12), "12'ye");
    });

    test('kullanıcının yeri', () {
      expect(progressLabel(null, isMovie: false), 'İlerleme işaretlemedin');
      expect(
        progressLabel(
          const WatchProgress(season: 1, episode: 3),
          isMovie: false,
        ),
        'S1 B3',
      );
      expect(
        progressLabel(
          const WatchProgress(season: 0, episode: 0),
          isMovie: true,
        ),
        'İzlemedin olarak işaretli',
      );
    });
  });
}
