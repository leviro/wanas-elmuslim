/// The floating dhikr reminder. These are its settings; Android keeps the time
/// and draws it over whatever is on the screen.
library;

import 'dart:convert';

import 'package:flutter/widgets.dart' show StringCharacters;

import '../core/dates.dart';
import 'user_store.dart';

/// What it shows out of the box, in the words the reciter's recordings say
/// (TASBIH_ORDER in tools/audio/seal.py counts from this list).
const List<String> kPopupPhrases = [
  'سبحان الله',
  'الحمد لله',
  'الله أكبر',
  'لا إله إلا الله',
  'اللهم صلِّ على نبينا محمد',
  'لا حول ولا قوة إلا بالله',
];

/// The fifth phrase before it was written as the reciter says it.
const String _oldSalawat = 'صلِّ على النبي';

const int kMaxPhraseLength = 100;
const int kMaxOwnPhrases = 30;

/// Minutes between reminders; 0 picks one from 1 to 15 each time.
const List<int> kPopupIntervals = [0, 1, 5, 15, 30, 60];

/// How long one stays on screen, in seconds.
const int kMinPopupSeconds = 5;
const int kMaxPopupSeconds = 30;

/// When the voice may be heard: with the phone open, locked, or either.
enum SoundWhen { unlocked, locked, both }

/// Whose volume the voice follows: the notifications' or the media's.
enum SoundPath { notification, media }

class DhikrPopup {
  const DhikrPopup({
    this.screen = false,
    this.every = 0,
    this.seconds = kMaxPopupSeconds,
    this.left = false,
    this.own = const [],
    this.voice = false,
    this.soundWhen = SoundWhen.unlocked,
    this.path = SoundPath.notification,
    this.sounds = const {},
  });

  /// Whether a window shows the dhikr. Off until the user turns it on.
  final bool screen;
  final int every;
  final int seconds;

  /// Which top corner it appears in, until dragged elsewhere.
  final bool left;

  /// The user's own additions.
  final List<String> own;

  /// Whether a dhikr is heard, with the window or alone. Off until the user
  /// turns it on.
  final bool voice;

  final SoundWhen soundWhen;

  final SoundPath path;

  /// Whether the reminder runs at all.
  bool get on => screen || voice;

  /// The sound file the user picked for a phrase, over the reciter's voice.
  final Map<String, String> sounds;

  DhikrPopup copyWith({
    bool? screen,
    int? every,
    int? seconds,
    bool? left,
    List<String>? own,
    bool? voice,
    SoundWhen? soundWhen,
    SoundPath? path,
    Map<String, String>? sounds,
  }) => DhikrPopup(
    screen: screen ?? this.screen,
    every: every ?? this.every,
    seconds: seconds ?? this.seconds,
    left: left ?? this.left,
    own: own ?? this.own,
    voice: voice ?? this.voice,
    soundWhen: soundWhen ?? this.soundWhen,
    path: path ?? this.path,
    sounds: sounds ?? this.sounds,
  );

  /// What Android is told.
  String encodeForAndroid() => jsonEncode({
    'screen': screen,
    'soundWhen': soundWhen.name,
    'path': path.name,
    'every': every,
    'seconds': seconds,
    'left': left,
    'phrases': [...kPopupPhrases, ...own],
    'voice': voice,
    'sounds': voice ? sounds : const <String, String>{},
  });

  String encode() => jsonEncode({
    'screen': screen,
    'soundWhen': soundWhen.name,
    'path': path.name,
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
      // Saved before the two switches: "on" was the window, and the voice came
      // only with it.
      final screen = j['screen'] as bool? ?? j['on'] == true;
      return DhikrPopup(
        screen: screen,
        soundWhen:
            SoundWhen.values.asNameMap()[j['soundWhen']] ?? SoundWhen.unlocked,
        path: SoundPath.values.asNameMap()[j['path']] ?? SoundPath.notification,
        every: kPopupIntervals.contains(every) ? every : 0,
        seconds: (j['seconds'] as int? ?? kMaxPopupSeconds).clamp(
          kMinPopupSeconds,
          kMaxPopupSeconds,
        ),
        left: j['left'] == true,
        own: own,
        voice: j['voice'] == true && (j.containsKey('screen') || screen),
        sounds: {
          for (final MapEntry(:key, :value)
              in (j['sounds'] as Map<String, Object?>? ?? const {}).entries)
            if (value is String)
              if (key == _oldSalawat ? kPopupPhrases[4] : key case final phrase
                  when kPopupPhrases.contains(phrase) || own.contains(phrase))
                phrase: value,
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
