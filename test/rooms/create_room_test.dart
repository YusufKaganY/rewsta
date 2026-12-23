import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/rooms/validators.dart';
import 'package:rewsta/features/rooms/widgets/create_room_sheet.dart';

void main() {
  group('validateRoomTitle', () {
    test('3-60 karakter, baştaki/sondaki boşluk sayılmaz', () {
      expect(validateRoomTitle(null), isNotNull);
      expect(validateRoomTitle('ab'), isNotNull);
      expect(validateRoomTitle('  ab  '), isNotNull);
      expect(validateRoomTitle('abc'), isNull);
      expect(validateRoomTitle('a' * 60), isNull);
      expect(validateRoomTitle('a' * 61), isNotNull);
    });
  });

  group('validateSpoilerLevel', () {
    test('spoilersızda seçim gerekmez, bölüme kadarda ikisi de gerekir', () {
      expect(
        validateSpoilerLevel(hasSpoiler: false, season: null, episode: null),
        isNull,
      );
      expect(
        validateSpoilerLevel(hasSpoiler: true, season: 2, episode: null),
        isNotNull,
      );
      expect(
        validateSpoilerLevel(hasSpoiler: true, season: 2, episode: 5),
        isNull,
      );
    });
  });

  // Formu bir düğmeyle açar ve dönen sonucu saklar.
  Future<List<NewRoomInput?>> pumpHost(
    WidgetTester tester, {
    required bool isMovie,
    Map<int, int> counts = const {1: 10, 2: 8},
  }) async {
    final results = <NewRoomInput?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                results.add(
                  await showCreateRoomSheet(
                    context,
                    isMovie: isMovie,
                    seasonEpisodeCounts: counts,
                  ),
                );
              },
              child: const Text('aç'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('kısa başlık reddedilir', (tester) async {
    final results = await pumpHost(tester, isMovie: false);

    await tester.tap(find.text('Odayı aç'));
    await tester.pumpAndSettle();
    expect(find.text('Başlık en az 3 karakter olmalı.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('room-title')), 'ab');
    await tester.tap(find.text('Odayı aç'));
    await tester.pumpAndSettle();
    expect(find.text('Başlık en az 3 karakter olmalı.'), findsOneWidget);
    expect(results, isEmpty);
  });

  testWidgets('dizide "bölüme kadar" seçilip sezon/bölüm seçilmezse hata', (
    tester,
  ) async {
    final results = await pumpHost(tester, isMovie: false);

    await tester.enterText(find.byKey(const ValueKey('room-title')), 'Final');
    await tester.tap(find.text('Bölüme kadar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odayı aç'));
    await tester.pumpAndSettle();

    expect(find.text('Sezon ve bölüm seç.'), findsOneWidget);
    expect(results, isEmpty);
  });

  testWidgets('dizide sezon 2 bölüm 5 seçilir', (tester) async {
    final results = await pumpHost(tester, isMovie: false);

    await tester.enterText(find.byKey(const ValueKey('room-title')), ' Final ');
    await tester.tap(find.text('Bölüme kadar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('room-season')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sezon 2').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('room-episode-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bölüm 5').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Odayı aç'));
    await tester.pumpAndSettle();

    expect(results.single, (title: 'Final', season: 2, episode: 5));
  });

  testWidgets('dizide varsayılan spoilersız', (tester) async {
    final results = await pumpHost(tester, isMovie: false);

    await tester.enterText(find.byKey(const ValueKey('room-title')), 'Genel');
    await tester.tap(find.text('Odayı aç'));
    await tester.pumpAndSettle();

    expect(results.single, (title: 'Genel', season: null, episode: null));
  });

  testWidgets('filmde "spoiler içerir" sezon 0 bölüm 1 olur', (tester) async {
    final results = await pumpHost(tester, isMovie: true, counts: const {});

    expect(find.text('Bölüme kadar'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('room-title')), 'Son');
    await tester.tap(find.text('Spoiler içerir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odayı aç'));
    await tester.pumpAndSettle();

    expect(results.single, (title: 'Son', season: 0, episode: 1));
  });
}
