/// Colouring a word must never change which pixels are drawn. A colour boundary
/// inside a shaped glyph makes Flutter clip it, and letters disappear.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/quran_models.dart';
import 'package:wanasmuslim/features/quran/mushaf_text.dart';
import 'package:wanasmuslim/theme/app_theme.dart';

import 'support.dart';

const _size = 40.0;
const _cell = Size(520, 110);
const _columns = 4;
const _rows = 40;

/// Cells of [words] whose alpha differs between the plain and coloured drawing.
Future<List<MushafWord>> _broken(List<MushafWord> words) async {
  Future<ByteData> draw(bool tajweed) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (var i = 0; i < words.length; i++) {
      final span = wordSpan(
        words[i],
        colors: AppColors.light,
        tajweed: tajweed,
        style: quranStyle(_size, const Color(0xFF000000)),
      );
      final painter = TextPainter(
        text: span,
        textDirection: TextDirection.rtl,
        locale: kQuranLocale,
        maxLines: 1,
      )..layout();
      painter.paint(
        canvas,
        Offset(
          (i % _columns) * _cell.width + 10,
          (i ~/ _columns) * _cell.height + 10,
        ),
      );
      painter.dispose();
    }
    final image = await recorder.endRecording().toImage(
      (_cell.width * _columns).toInt(),
      (_cell.height * _rows).toInt(),
    );
    final data = await image.toByteData();
    image.dispose();
    return data!;
  }

  final plain = await draw(false);
  final coloured = await draw(true);
  final width = (_cell.width * _columns).toInt();
  final differing = <int, int>{};
  for (var i = 3; i < plain.lengthInBytes; i += 4) {
    if ((plain.getUint8(i) - coloured.getUint8(i)).abs() > 96) {
      final pixel = i ~/ 4;
      final cell =
          (pixel ~/ width) ~/ _cell.height * _columns +
          (pixel % width) ~/ _cell.width;
      differing[cell] = (differing[cell] ?? 0) + 1;
    }
  }
  return [
    for (final MapEntry(:key, :value) in differing.entries)
      if (value > 6 && key < words.length) words[key],
  ];
}

void main() {
  testWidgets('tajweed colour never hides part of a word', (tester) async {
    await tester.runAsync(() async {
      final font = FontLoader(kQuranFont)
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/AmiriQuran-Regular.ttf').readAsBytesSync(),
            ),
          ),
        );
      await font.load();
      final services = await openTestServices();

      final unique = <String, MushafWord>{};
      for (var page = 1; page <= kMushafPageCount; page++) {
        for (final line in (await services.quran.page(page)).lines) {
          for (final word in line.words) {
            if (word.spans.isEmpty || word.isAyahEnd) continue;
            final key =
                '${word.text}|'
                '${word.spans.map((s) => '${s.start},${s.end},${s.group}').join(';')}';
            unique[key] ??= word;
          }
        }
      }

      final words = unique.values.toList();
      final broken = <String>[];
      for (var i = 0; i < words.length; i += _columns * _rows) {
        final batch = words.sublist(
          i,
          i + _columns * _rows > words.length
              ? words.length
              : i + _columns * _rows,
        );
        for (final w in await _broken(batch)) {
          broken.add(
            '${w.surah}:${w.ayah} ${w.text} '
            '${[for (final s in w.spans) '${s.start}-${s.end}${s.group.name}']}',
          );
        }
      }
      debugPrint('checked ${words.length} words, broken ${broken.length}');
      expect(broken, isEmpty);
    });
  });
}
