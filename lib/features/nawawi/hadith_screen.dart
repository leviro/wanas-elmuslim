/// One hadith of the Forty with its explanation and lessons.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/report_dialog.dart';
import '../../core/dates.dart';
import '../../data/adhkar_repository.dart';
import '../../theme/app_theme.dart';
import 'memorize.dart';
import 'memorize_screen.dart';

/// Shown under every explanation, as the publisher's terms ask.
const String kFortyCredit =
    'النص والشرح من موسوعة الأحاديث النبوية HadeethEnc.com، الإصدار 2';

class HadithScreen extends StatelessWidget {
  const HadithScreen({super.key, required this.hadith});

  final FortyHadith hadith;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    Widget heading(String title) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 6),
      child: Text(title, style: theme.textTheme.titleMedium),
    );
    final body = theme.textTheme.bodyLarge?.copyWith(height: 1.9);

    return Scaffold(
      appBar: AppBar(
        title: Text('الحديث ${arabicDigits(hadith.number)}'),
        actions: [
          IconButton(
            tooltip: 'إبلاغ عن خطأ',
            icon: const Icon(Icons.flag_outlined),
            onPressed: () => showReportDialog(
              context,
              ref: 'nawawi ${hadith.number}',
              text: hadith.text,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Text(hadith.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 10),
          Text(hadith.text, style: body?.copyWith(fontSize: 20, height: 2)),
          const SizedBox(height: 8),
          Text('${hadith.attribution} · ${hadith.grade}', style: muted),
          heading('الشرح'),
          Text(hadith.explanation, style: body),
          if (hadith.hints.isNotEmpty) ...[
            heading('من فوائد الحديث'),
            for (final hint in hadith.hints)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('• $hint', style: body),
              ),
          ],
          const SizedBox(height: 14),
          Text(kFortyCredit, style: muted),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: ListenableBuilder(
            listenable: scope.user,
            builder: (context, _) {
              final state =
                  decodeProgress(
                    scope.user.setting(kNawawiSettingKey),
                  )[hadith.number] ??
                  const HadithProgress();
              return FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        MemorizeScreen(hadith: hadith, review: state.memorised),
                  ),
                ),
                icon: const Icon(Icons.psychology_alt_rounded),
                label: Text(switch (state.level) {
                  0 => 'ابدأ الحفظ',
                  4 => 'راجع الحفظ',
                  _ => 'أكمل الحفظ',
                }),
              );
            },
          ),
        ),
      ),
    );
  }
}
