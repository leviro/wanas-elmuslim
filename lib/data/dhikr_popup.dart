/// The floating dhikr reminder. These are its settings; Android keeps the time
/// and draws it over whatever is on the screen.
library;

import 'dart:convert';

import 'package:flutter/widgets.dart' show StringCharacters;

import '../core/dates.dart';
import 'user_store.dart';

/// What it shows out of the box.
const List<String> kPopupPhrases = [
  'سبحان الله',
  'الحمد لله',
  'الله أكبر',
  'لا إله إلا الله',
  'صلِّ على النبي',
];

const int kMaxPhraseLength = 100;
const int kMaxOwnPhrases = 30;

/// Minutes between reminders; 0 picks one from 1 to 15 each time.
const List<int> kPopupIntervals = [0, 1, 5, 15, 30, 60];

/// How long one stays on screen, in seconds.
const int kMinPopupSeconds = 5;
const int kMaxPopupSeconds = 30;

class DhikrPopup {
  const DhikrPopup({
    this.on = false,
    this.every = 0,
    this.seconds = kMaxPopupSeconds,
    this.left = false,
    this.own = const [],
    this.voice = false,
    this.sounds = const {},
  });

  /// Off until the user turns it on.
  final bool on;
  final int every;
  final int seconds;

  /// Which top corner it appears in, until dragged elsewhere.
  final bool left;

  /// The user's own additions.
  final List<String> own;

  /// Whether a phrase is also heard. Off until the user turns it on.
  final bool voice;

  /// The sound file the user picked for a phrase, over the reciter's voice.
  final Map<String, String> sounds;

  DhikrPopup copyWith({
    bool? on,
    int? every,
    int? seconds,
    bool? left,
    List<String>? own,
    bool? voice,
    Map<String, String>? sounds,
  }) => DhikrPopup(
    on: on ?? this.on,
    every: every ?? this.every,
    seconds: seconds ?? this.seconds,
    left: left ?? this.left,
    own: own ?? this.own,
    voice: voice ?? this.voice,
    sounds: sounds ?? this.sounds,
  );

  /// What Android is told.
  String encodeForAndroid() => jsonEncode({
    'on': on,
    'every': every,
    'seconds': seconds,
    'left': left,
    'phrases': [...kPopupPhrases, ...own],
    'voice': voice,
    'sounds': voice ? sounds : const <String, String>{},
  });

  String encode() => jsonEncode({
    'on': on,
    'every': every,
    'seconds': seconds,
    'left': left,
    'own': own,
    'voice': voice,
    'sounds': sounds,
  });

  static DhikrPopup decode(String? raw) {
    if (raw == null) return const DhikrPopup();
    try {
      final j = jsonDecode(raw) as Map<String, Object?>;
      final every = j['every'] as int? ?? 0;
      final own = [
        for (final p in j['own'] as List? ?? const [])
          if (phraseProblem(p as String) == null) p,
      ].take(kMaxOwnPhrases).toList();
      return DhikrPopup(
        on: j['on'] == true,
        every: kPopupIntervals.contains(every) ? every : 0,
        seconds: (j['seconds'] as int? ?? kMaxPopupSeconds).clamp(
          kMinPopupSeconds,
          kMaxPopupSeconds,
        ),
        left: j['left'] == true,
        own: own,
        voice: j['voice'] == true,
        sounds: {
          for (final MapEntry(:key, :value)
              in (j['sounds'] as Map<String, Object?>? ?? const {}).entries)
            if (value is String &&
                (kPopupPhrases.contains(key) || own.contains(key)))
              key: value,
        },
      );
    } on FormatException {
      return const DhikrPopup();
    } on TypeError {
      return const DhikrPopup();
    }
  }
}

/// Why [text] cannot be added, or null when it can.
String? phraseProblem(String text) {
  final value = text.trim();
  if (value.isEmpty) return 'اكتب الذكر أولًا.';
  if (value.characters.length > kMaxPhraseLength) {
    return 'الحد الأقصى ${arabicDigits(kMaxPhraseLength)} حرف.';
  }
  return null;
}

extension DhikrPopupStore on UserStore {
  DhikrPopup get dhikrPopup => DhikrPopup.decode(setting('dhikr_popup'));

  Future<void> setDhikrPopup(DhikrPopup value) =>
      setSetting('dhikr_popup', value.encode());
}
