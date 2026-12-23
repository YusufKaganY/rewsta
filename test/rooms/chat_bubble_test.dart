import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rewsta/core/theme.dart';
import 'package:rewsta/features/rooms/widgets/chat_bubble.dart';

// WCAG kontrast oranı: 1 (aynı renk) ile 21 (siyah-beyaz) arası.
// Normal boydaki yazı için sınır 4.5'tir.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  for (final isMine in [true, false]) {
    testWidgets('mesaj ve saat okunur (isMine: $isMine)', (tester) async {
      final createdAt = DateTime(2026, 1, 1, 14, 30);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ChatBubble(
              body: 'merhaba',
              createdAt: createdAt,
              isMine: isMine,
              username: 'ayse',
            ),
          ),
        ),
      );

      final box = tester.widget<Container>(
        find.ancestor(
          of: find.text('merhaba'),
          matching: find.byWidgetPredicate(
            (w) => w is Container && w.decoration is BoxDecoration,
          ),
        ),
      );
      final background = (box.decoration! as BoxDecoration).color!;

      for (final text in [
        'merhaba',
        DateFormat('HH:mm').format(createdAt),
        if (!isMine) '@ayse',
      ]) {
        // Ekrana çizilen asıl renk; temadan miras alınan da dahil.
        final paragraph = tester.widget<RichText>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        );
        expect(
          contrast(paragraph.text.style!.color!, background),
          greaterThanOrEqualTo(4.5),
          reason: text,
        );
      }
    });
  }

  testWidgets('yuvarlak ekleme düğmesi vurgu renginde kalır', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          floatingActionButton: FloatingActionButton(
            onPressed: () {},
            child: const Icon(Icons.add),
          ),
        ),
      ),
    );
    final material = tester.widget<Material>(
      find.descendant(
        of: find.byType(FloatingActionButton),
        matching: find.byType(Material),
      ),
    );
    expect(material.color, AppColors.accent);
  });
}
