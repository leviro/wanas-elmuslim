/// Plays downloaded ayahs one after another, under the mushaf.
library;

import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';

class RecitationBar extends StatefulWidget {
  const RecitationBar({
    super.key,
    required this.ayahs,
    required this.files,
    required this.start,
    required this.label,
    required this.onAyah,
    required this.onClose,
    this.onPlayingChanged,
  });

  final List<AyahRef> ayahs;

  /// One file for each of [ayahs].
  final List<File> files;
  final int start;
  final String Function(AyahRef) label;

  /// The ayah now being recited.
  final ValueChanged<AyahRef> onAyah;

  /// The end of the list, the close button, or a file that cannot be played.
  final void Function({bool failed}) onClose;

  /// Called when playback switches between playing and paused.
  final ValueChanged<bool>? onPlayingChanged;

  @override
  State<RecitationBar> createState() => _RecitationBarState();
}

class _RecitationBarState extends State<RecitationBar> {
  final _player = AudioPlayer();
  final List<StreamSubscription<Object?>> _listening = [];
  late int _index = widget.start;
  bool _playing = true;
  bool _started = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _listening.addAll([
      _player.currentIndexStream.listen((index) {
        if (index == null || !mounted) return;
        setState(() => _index = index);
        widget.onAyah(widget.ayahs[index]);
      }),
      _player.playingStream.listen((playing) {
        if (!mounted) return;
        if (!_started && !playing) return;
        setState(() => _playing = playing);
        widget.onPlayingChanged?.call(playing);
      }),
      _player.processingStateStream.listen((state) {
        if (state == ProcessingState.completed) _close();
      }),
      _player.errorStream.listen((_) => _close(failed: true)),
    ]);
    _start();
  }

  Future<void> _start() async {
    try {
      await _player.setAudioSources([
        for (final file in widget.files) AudioSource.file(file.path),
      ], initialIndex: widget.start);
      if (!mounted) return;
      _started = true;
      await _player.play();
    } on PlayerInterruptedException {
      // Closed or replaced while loading.
    } on Exception catch (error) {
      debugPrint('Recitation playback failed: $error');
      _close(failed: true);
    }
  }

  void _close({bool failed = false}) {
    if (_closed || !mounted) return;
    _closed = true;
    widget.onClose(failed: failed);
  }

  @override
  void dispose() {
    for (final subscription in _listening) {
      subscription.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.of(context).mushafBar,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                widget.label(widget.ayahs[_index]),
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Media controls run left to right in Arabic apps too.
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'الآية السابقة',
                    icon: const Icon(Icons.skip_previous),
                    onPressed: _player.seekToPrevious,
                  ),
                  IconButton(
                    tooltip: _playing ? 'إيقاف مؤقت' : 'تشغيل',
                    icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                    onPressed: _playing ? _player.pause : _player.play,
                  ),
                  IconButton(
                    tooltip: 'الآية التالية',
                    icon: const Icon(Icons.skip_next),
                    onPressed: _player.seekToNext,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'إغلاق التلاوة',
              icon: const Icon(Icons.close),
              onPressed: _close,
            ),
          ],
        ),
      ),
    ),
  );
}
