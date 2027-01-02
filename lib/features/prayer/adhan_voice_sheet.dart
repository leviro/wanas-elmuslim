import 'package:material_ui/material_ui.dart';

import '../../data/reminders/adhan_voices.dart';
import '../../data/reminders/reminder_settings.dart';

/// What the shared voice sheet returns. [voice] is a bundled or file URI.
class VoicePick {
  const VoicePick._(this.kind, [this.voice]);

  const VoicePick.followGeneral() : this._(VoicePickKind.followGeneral);
  const VoicePick.appDefault() : this._(VoicePickKind.appDefault);
  const VoicePick.otherDefault() : this._(VoicePickKind.otherDefault);
  const VoicePick.file() : this._(VoicePickKind.file);
  const VoicePick.voice(String uri) : this._(VoicePickKind.voice, uri);

  final VoicePickKind kind;
  final String? voice;
}

enum VoicePickKind { followGeneral, appDefault, otherDefault, voice, file }

/// The voice bottom sheet shared by the general section and each prayer.
///
/// [selectedSound] is the raw stored sound (null follows the general voice
/// when [allowFollowGeneral] is true). Returns null when dismissed.
Future<VoicePick?> showAdhanVoiceSheet(
  BuildContext context, {
  required AlertEvent event,
  required bool isFajr,
  required bool reciter,
  required String? selectedSound,
  bool allowFollowGeneral = false,
  String? followSubtitle,
  bool showFile = true,
  String title = 'الصوت',
}) {
  return showModalBottomSheet<VoicePick>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (BuildContext context) {
      final ColorScheme scheme = Theme.of(context).colorScheme;
      Widget? check(bool selected) =>
          selected ? Icon(Icons.check_outlined, color: scheme.primary) : null;
      final bool followsGeneral = allowFollowGeneral && selectedSound == null;
      final bool defaultSelected = allowFollowGeneral
          ? selectedSound == kAppDefaultSound
          : selectedSound == null || selectedSound == kAppDefaultSound;
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            if (allowFollowGeneral)
              ListTile(
                minTileHeight: 56,
                leading: const Icon(Icons.link_rounded),
                title: const Text('يتبع الإعداد العام'),
                subtitle: followSubtitle == null
                    ? null
                    : Text(
                        followSubtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                trailing: check(followsGeneral),
                onTap: () =>
                    Navigator.of(context).pop(const VoicePick.followGeneral()),
              ),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.music_note_outlined),
              title: Text(defaultSoundName(event, reciter)),
              trailing: check(defaultSelected),
              onTap: () =>
                  Navigator.of(context).pop(const VoicePick.appDefault()),
            ),
            // Beside the reciter's, the other adhan or iqama the app carries.
            if (reciter && event == AlertEvent.adhan)
              ListTile(
                minTileHeight: 56,
                leading: const Icon(Icons.music_note_outlined),
                title: Text(kCc0Adhan.name),
                trailing: check(selectedSound == kCc0Adhan.uri),
                onTap: () =>
                    Navigator.of(context).pop(const VoicePick.otherDefault()),
              ),
            if (reciter && event == AlertEvent.iqama)
              ListTile(
                minTileHeight: 56,
                leading: const Icon(Icons.music_note_outlined),
                title: Text(kBundledIqama.name),
                trailing: check(selectedSound == kBundledIqama.uri),
                onTap: () =>
                    Navigator.of(context).pop(const VoicePick.otherDefault()),
              ),
            if (event == AlertEvent.adhan)
              for (final voice in kAdhanVoices)
                if (voice.fajr == isFajr)
                  ListTile(
                    minTileHeight: 56,
                    leading: const Icon(Icons.record_voice_over_outlined),
                    title: Text(voice.name),
                    trailing: check(selectedSound == voice.uri),
                    onTap: () =>
                        Navigator.of(context).pop(VoicePick.voice(voice.uri)),
                  ),
            if (showFile)
              ListTile(
                minTileHeight: 56,
                leading: const Icon(Icons.folder_open_outlined),
                title: const Text('اختر ملفاً من الهاتف'),
                onTap: () => Navigator.of(context).pop(const VoicePick.file()),
              ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
}
