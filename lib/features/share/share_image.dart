/// A card shown as it will be sent, then shared as a picture through the
/// phone's share sheet.
library;

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/device.dart';
import '../../core/dates.dart';

/// Every card is drawn this wide and saved three times as large.
const double kShareCardWidth = 360;

class ShareImagePreview extends StatefulWidget {
  const ShareImagePreview({
    super.key,
    required this.title,
    required this.fileName,
    required this.cards,
    this.controls,
    this.words,
    this.onShared,
  });

  final String title;

  /// Name of the file that is sent, ending in `.png`. More than one picture
  /// are numbered after it.
  final String fileName;
  final List<Widget> cards;

  /// Choices that change the card, shown under it.
  final Widget? controls;

  /// The same content as words; offers sharing it as text too.
  final String? words;

  /// Called once the pictures have been handed over, unless the user backed
  /// out.
  final Future<void> Function()? onShared;

  @override
  State<ShareImagePreview> createState() => _ShareImagePreviewState();
}

class _ShareImagePreviewState extends State<ShareImagePreview> {
  final List<GlobalKey> _boundaries = [];
  bool _sending = false;

  Future<XFile> _picture(GlobalKey key) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return XFile.fromData(data!.buffer.asUint8List(), mimeType: 'image/png');
  }

  Future<void> _share() async {
    if (_sending) return;
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final count = widget.cards.length;
      final stem = widget.fileName.replaceFirst('.png', '');
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [
            for (var i = 0; i < count; i++) await _picture(_boundaries[i]),
          ],
          fileNameOverrides: [
            for (var i = 0; i < count; i++)
              count == 1 ? widget.fileName : '$stem-${i + 1}.png',
          ],
        ),
      );
      if (result.status != ShareResultStatus.dismissed) {
        await widget.onShared?.call();
      }
    } on Object {
      messenger.showSnackBar(
        const SnackBar(content: Text('تعذّرت مشاركة الصورة.')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _shareWords() async {
    await shareText(widget.words!);
  }

  String get _label => switch (widget.cards.length) {
    1 => 'مشاركة الصورة',
    2 => 'مشاركة الصورتين',
    final n => 'مشاركة ${arabicDigits(n)} صور',
  };

  @override
  Widget build(BuildContext context) {
    while (_boundaries.length < widget.cards.length) {
      _boundaries.add(GlobalKey());
    }
    // The picture must not change with the phone's text settings.
    final still = MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.noScaling, boldText: false);

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        // Built whole, so every picture can be captured.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            for (final (i, card) in widget.cards.indexed)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: RepaintBoundary(
                  key: _boundaries[i],
                  child: SizedBox(
                    width: kShareCardWidth,
                    child: MediaQuery(data: still, child: card),
                  ),
                ),
              ),
            ?widget.controls,
          ],
        ),
      ),
      // Always in reach, however tall the card is.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: _sending ? null : _share,
                  icon: const Icon(Icons.image_outlined),
                  label: Text(_label),
                ),
              ),
              if (widget.words != null)
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: _shareWords,
                    icon: const Icon(Icons.notes_rounded),
                    label: const Text('كنص'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
