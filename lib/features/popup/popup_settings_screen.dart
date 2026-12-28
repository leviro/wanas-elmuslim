/// Settings of the floating dhikr reminder.
library;

import 'dart:async';

import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/device.dart';
import '../../core/dates.dart';
import '../../data/dhikr_popup.dart';
import '../../data/reminders/adhan_backend.dart';

class PopupSettingsScreen extends StatefulWidget {
  const PopupSettingsScreen({super.key});

  @override
  State<PopupSettingsScreen> createState() => _PopupSettingsScreenState();
}

class _PopupSettingsScreenState extends State<PopupSettingsScreen>
    with WidgetsBindingObserver {
  /// Whether Android still has to be asked to draw over other apps.
  bool _needsPermission = false;
  bool _recorded = false;

  AdhanBackend get _android =>
      AppScope.of(context).notifications?.adhan ?? const ChannelAdhanBackend();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the system page where it is allowed.
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  Future<void> _check() async {
    if (!mounted) return;
    final backend = _android;
    final missing = await backend.missing();
    final recorded = await backend.hasDhikrVoice();
    if (!mounted) return;
    setState(() {
      _needsPermission = missing.contains(AdhanPermission.overlay);
      _recorded = recorded;
    });
  }

  Future<void> _save(DhikrPopup value) async {
    final user = AppScope.of(context).user;
    await user.setDhikrPopup(value);
    await configureDhikrPopup(value.encodeForAndroid());
  }

  Future<void> _turn(DhikrPopup popup, {bool? screen, bool? voice}) async {
    await _save(popup.copyWith(screen: screen, voice: voice));
    if (screen == true && _needsPermission) {
      await _android.request(AdhanPermission.overlay);
    }
  }

  Future<void> _pickSound(String phrase) async {
    final picked = await _android.pickSound();
    if (picked == null || !mounted) return;
    final popup = AppScope.of(context).user.dhikrPopup;
    await _save(popup.copyWith(sounds: {...popup.sounds, phrase: picked.uri}));
  }

  /// The sound button of one phrase, shown while the voice is on.
  Widget _sound(DhikrPopup popup, String phrase) =>
      popup.sounds.containsKey(phrase)
      ? IconButton(
          tooltip: 'إزالة الصوت',
          icon: const Icon(Icons.volume_up_rounded),
          onPressed: () =>
              _save(popup.copyWith(sounds: {...popup.sounds}..remove(phrase))),
        )
      : IconButton(
          tooltip: 'اختيار صوت',
          icon: const Icon(Icons.library_music_outlined),
          onPressed: () => _pickSound(phrase),
        );

  Future<void> _add(DhikrPopup popup) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _PhraseDialog(),
    );
    if (text == null || !mounted) return;
    await _save(popup.copyWith(own: [...popup.own, text]));
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('تذكير الذكر العائم')),
      body: ListenableBuilder(
        listenable: user,
        builder: (context, _) {
          final popup = user.dhikrPopup;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('على الشاشة'),
                      subtitle: const Text(
                        'نافذة صغيرة وأنت تستخدم الهاتف. تُغلق بلمسة وتُسحب لأي مكان.',
                      ),
                      value: popup.screen,
                      onChanged: (on) => _turn(popup, screen: on),
                    ),
                    SwitchListTile(
                      title: const Text('بالصوت'),
                      subtitle: Text(
                        'مع النافذة يقول الذكر المكتوب، ووحده أي ذكر. يسكت في الصامت وعدم الإزعاج والمكالمات. '
                        '${_recorded ? 'بصوت الشيخ حسام حسنين، ولك أن تختار ملفًا آخر لأي ذكر.' : 'اختر ملفًا لكل ذكر تريد سماعه.'}',
                      ),
                      value: popup.voice,
                      onChanged: (on) => _turn(popup, voice: on),
                    ),
                    if (popup.voice)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('يُسمع والهاتف', style: text.titleSmall),
                            const SizedBox(height: 6),
                            SegmentedButton<SoundWhen>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: SoundWhen.unlocked,
                                  label: Text('مفتوح'),
                                ),
                                ButtonSegment(
                                  value: SoundWhen.locked,
                                  label: Text('مقفل'),
                                ),
                                ButtonSegment(
                                  value: SoundWhen.both,
                                  label: Text('في الحالتين'),
                                ),
                              ],
                              selected: {popup.soundWhen},
                              onSelectionChanged: (s) =>
                                  _save(popup.copyWith(soundWhen: s.first)),
                            ),
                            const SizedBox(height: 14),
                            Text('يتبع مستوى صوت', style: text.titleSmall),
                            const SizedBox(height: 6),
                            SegmentedButton<SoundPath>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: SoundPath.notification,
                                  label: Text('الإشعارات'),
                                ),
                                ButtonSegment(
                                  value: SoundPath.media,
                                  label: Text('الوسائط'),
                                ),
                              ],
                              selected: {popup.path},
                              onSelectionChanged: (s) =>
                                  _save(popup.copyWith(path: s.first)),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              popup.path == SoundPath.media
                                  ? 'كالفيديوهات، ويُسمع ولو كان صوت الإشعارات مكتومًا.'
                                  : 'كالتنبيهات، وهو الأنسب.',
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (popup.screen && _needsPermission)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber_rounded),
                    title: const Text('يلزم إذن الظهور فوق التطبيقات'),
                    // Some phones open a list of all apps here.
                    subtitle: const Text(
                      'إن ظهرت قائمة، اختر «ونس المسلم» ثم اسمح.',
                    ),
                    trailing: TextButton(
                      onPressed: () =>
                          _android.request(AdhanPermission.overlay),
                      child: const Text('السماح'),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('كل كم من الوقت', style: text.titleSmall),
                      ),
                      DropdownButton<int>(
                        value: popup.every,
                        underline: const SizedBox(),
                        items: [
                          for (final every in kPopupIntervals)
                            DropdownMenuItem(
                              value: every,
                              child: Text(switch (every) {
                                0 => 'عشوائي ١ إلى ١٥ د',
                                1 => 'كل دقيقة',
                                60 => 'كل ساعة',
                                5 => 'كل ٥ دقائق',
                                _ => 'كل ${arabicDigits(every)} دقيقة',
                              }),
                            ),
                        ],
                        onChanged: (every) =>
                            _save(popup.copyWith(every: every)),
                      ),
                    ],
                  ),
                ),
              ),
              if (popup.screen) ...[
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Row(
                      children: [
                        Text('مدة ظهوره', style: text.titleSmall),
                        Expanded(
                          child: Slider(
                            value: popup.seconds.toDouble(),
                            min: kMinPopupSeconds.toDouble(),
                            max: kMaxPopupSeconds.toDouble(),
                            divisions: 5,
                            label: arabicDigits(popup.seconds),
                            onChanged: (v) =>
                                _save(popup.copyWith(seconds: v.round())),
                          ),
                        ),
                        Text(
                          '${arabicDigits(popup.seconds)} ث',
                          style: text.titleSmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('مكان ظهوره', style: text.titleSmall),
                const SizedBox(height: 4),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('أعلى اليمين')),
                    ButtonSegment(value: true, label: Text('أعلى اليسار')),
                  ],
                  selected: {popup.left},
                  onSelectionChanged: (s) =>
                      _save(popup.copyWith(left: s.first)),
                ),
              ],
              const SizedBox(height: 16),
              Text('الأذكار', style: text.titleSmall),
              const SizedBox(height: 4),
              Card(
                child: Column(
                  children: [
                    for (final phrase in kPopupPhrases)
                      ListTile(
                        dense: true,
                        title: Text(phrase),
                        trailing: popup.voice ? _sound(popup, phrase) : null,
                      ),
                    for (final phrase in popup.own)
                      ListTile(
                        dense: true,
                        title: Text(phrase),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (popup.voice) _sound(popup, phrase),
                            IconButton(
                              tooltip: 'حذف',
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: () => _save(
                                popup.copyWith(
                                  own: [...popup.own]..remove(phrase),
                                  sounds: {...popup.sounds}..remove(phrase),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (popup.own.length < kMaxOwnPhrases)
                      ListTile(
                        leading: const Icon(Icons.add_rounded),
                        title: const Text('أضف ذكرًا'),
                        onTap: () => _add(popup),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: !popup.on || (popup.screen && _needsPermission)
                    ? null
                    : testDhikrPopup,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('تجربة'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PhraseDialog extends StatefulWidget {
  const _PhraseDialog();

  @override
  State<_PhraseDialog> createState() => _PhraseDialogState();
}

class _PhraseDialogState extends State<_PhraseDialog> {
  final _text = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _text.text.trim();
    final problem = phraseProblem(value);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('ذكر جديد'),
    content: TextField(
      controller: _text,
      autofocus: true,
      minLines: 1,
      maxLines: 5,
      maxLength: kMaxPhraseLength,
      // A pasted text is never cut short; adding it is refused instead.
      maxLengthEnforcement: MaxLengthEnforcement.none,
      decoration: InputDecoration(errorText: _problem),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('إلغاء'),
      ),
      FilledButton(onPressed: _submit, child: const Text('إضافة')),
    ],
  );
}
