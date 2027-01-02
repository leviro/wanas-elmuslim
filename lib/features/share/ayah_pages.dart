/// An ayah and its commentary laid out over as many pictures as they need.
/// Nothing is shortened: the words are only cut between pictures.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';
import '../quran/tafsir_sheet.dart' show kTafsirCredit;
import 'ayah_card.dart';
import 'share_image.dart';

/// One picture is 4:5 with [kShareCardWidth]. Content that needs more than
/// one gets taller pictures, so there are fewer of them.
const double kAyahPageHeight = 450;
const double kTallAyahPageHeight = 600;

const EdgeInsets _padding = EdgeInsets.fromLTRB(28, 22, 28, 16);
const double _headerHeight = 30;
const double _footerHeight = 70;
const double _headingHeight = 46;

/// What a page of [height] leaves for the words, less a point for rounding.
double _bodyOf(double height) =>
    height - _padding.vertical - _headerHeight - _footerHeight - 1;

const TextStyle _ayahStyle = TextStyle(
  decoration: TextDecoration.none,
  fontFamily: kMushafFont,
  fontSize: 21,
  height: 2.05,
  color: BrandPalette.cream,
);

const TextStyle _tafsirStyle = TextStyle(
  decoration: TextDecoration.none,
  fontFamily: kUiFont,
  fontSize: 14.5,
  height: 1.9,
  color: BrandPalette.cream,
);

/// A stop mark of the mushaf, or the punctuation of the commentary.
final RegExp _ayahStop = RegExp('[\u06D6-\u06DC]\$');
final RegExp _tafsirStop = RegExp(r'[.،؛؟:]$');
final RegExp _onlyMarks = RegExp('^[\u06D6-\u06DC\u06E9]+\$');

/// Part of the ayah or of its commentary on one page. [heading] starts the
/// commentary.
typedef AyahPiece = ({String text, bool tafsir, bool heading});

/// [text] as words. A stop mark stays with the word before it.
List<String> shareWords(String text) {
  final words = <String>[];
  for (final word in text.split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    if (words.isNotEmpty && _onlyMarks.hasMatch(word)) {
      words.last = '${words.last} $word';
    } else {
      words.add(word);
    }
  }
  return words;
}

double _heightOf(String text, TextStyle style, TextAlign align) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textAlign: align,
    textDirection: TextDirection.rtl,
  )..layout(minWidth: _width, maxWidth: _width);
  final height = painter.height;
  painter.dispose();
  return height;
}

double get _width => kShareCardWidth - _padding.horizontal;

/// Where the piece starting at [from] ends so that it fits in [room].
int _fit(
  List<String> words,
  int from,
  double room,
  TextStyle style,
  TextAlign align,
) {
  var low = from;
  var high = words.length;
  while (low < high) {
    final middle = (low + high + 1) ~/ 2;
    if (_heightOf(words.sublist(from, middle).join(' '), style, align) <=
        room) {
      low = middle;
    } else {
      high = middle - 1;
    }
  }
  return low;
}

/// The pictures [ayah] and its [tafsir] go on, and how tall each is.
({double height, List<List<AyahPiece>> pages}) layOutAyah(
  String ayah,
  String tafsir,
) {
  final one = paginateAyah(ayah, tafsir);
  return one.length == 1
      ? (height: kAyahPageHeight, pages: one)
      : (
          height: kTallAyahPageHeight,
          pages: paginateAyah(ayah, tafsir, height: kTallAyahPageHeight),
        );
}

/// The pages of [ayah] followed by its [tafsir], each [height] tall. A page
/// ends at a stop when one falls in its last third.
List<List<AyahPiece>> paginateAyah(
  String ayah,
  String tafsir, {
  double height = kAyahPageHeight,
}) {
  final pages = <List<AyahPiece>>[<AyahPiece>[]];
  var room = _bodyOf(height);

  void turn() {
    pages.add(<AyahPiece>[]);
    room = _bodyOf(height);
  }

  for (final (text, isTafsir) in [(ayah, false), (tafsir, true)]) {
    final style = isTafsir ? _tafsirStyle : _ayahStyle;
    final align = isTafsir ? TextAlign.start : TextAlign.center;
    final stop = isTafsir ? _tafsirStop : _ayahStop;
    final words = shareWords(text);
    var from = 0;
    while (from < words.length) {
      final heading = isTafsir && from == 0;
      final top = heading ? _headingHeight : 0.0;
      var end = _fit(words, from, room - top, style, align);
      // Two lines at least, so a page never ends on a stray one.
      final cramped =
          pages.last.isNotEmpty &&
          end < words.length &&
          room - top < 2 * style.fontSize! * style.height!;
      if (end == from || cramped) {
        if (pages.last.isNotEmpty) {
          turn();
          continue;
        }
        end = from + 1;
      }
      if (end < words.length) {
        final earliest = from + ((end - from) * 2 / 3).ceil();
        for (var i = end; i > earliest; i--) {
          if (stop.hasMatch(words[i - 1])) {
            end = i;
            break;
          }
        }
      }
      final piece = words.sublist(from, end).join(' ');
      pages.last.add((text: piece, tafsir: isTafsir, heading: heading));
      room -= top + _heightOf(piece, style, align);
      from = end;
      if (from < words.length) turn();
    }
  }
  return pages;
}

/// One picture of [paginateAyah].
class AyahPage extends StatelessWidget {
  const AyahPage({
    super.key,
    required this.pieces,
    required this.surahName,
    required this.ref,
    required this.page,
    required this.pages,
    this.height = kAyahPageHeight,
  });

  final List<AyahPiece> pieces;
  final String surahName;
  final AyahRef ref;

  /// From 1.
  final int page;
  final int pages;
  final double height;

  @override
  Widget build(BuildContext context) {
    const amber = TextStyle(
      fontFamily: kUiFont,
      fontSize: 13,
      color: BrandPalette.amber,
    );
    return DefaultTextStyle(
      style: const TextStyle(decoration: TextDecoration.none),
      child: ColoredBox(
        color: BrandPalette.navy,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: _padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: _headerHeight,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          'سورة $surahName · ${arabicDigits(ref.ayah)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: amber,
                        ),
                      ),
                      if (pages > 1)
                        Text(
                          '${arabicDigits(page)} من ${arabicDigits(pages)}',
                          style: amber,
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final piece in pieces) ...[
                        if (piece.heading)
                          const SizedBox(
                            height: _headingHeight,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 60,
                                  height: 1,
                                  child: ColoredBox(color: BrandPalette.amber),
                                ),
                                SizedBox(height: 8),
                                Text('التفسير الميسر', style: amber),
                              ],
                            ),
                          ),
                        Text(
                          piece.text,
                          textAlign: piece.tafsir
                              ? TextAlign.start
                              : TextAlign.center,
                          style: piece.tafsir ? _tafsirStyle : _ayahStyle,
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(
                  height: _footerHeight,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        kTafsirCredit,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          fontFamily: kUiFont,
                          fontSize: 9,
                          height: 1.5,
                          color: BrandPalette.cream.withValues(alpha: 0.6),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const CardSignature(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
