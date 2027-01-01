/// What the two Sahihs report about the worth of dhikr, exactly as stored.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/report_dialog.dart';
import '../../data/adhkar_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/async_states.dart';

class DhikrHadithsScreen extends StatefulWidget {
  const DhikrHadithsScreen({super.key});

  @override
  State<DhikrHadithsScreen> createState() => _DhikrHadithsScreenState();
}

class _DhikrHadithsScreenState extends State<DhikrHadithsScreen> {
  Future<List<Hadith>>? _hadiths;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hadiths ??= AppScope.of(context).adhkar.hadiths('dhikr');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('فضل الذكر')),
      body: FutureBuilder<List<Hadith>>(
        future: _hadiths,
        builder: (context, snapshot) {
          if (snapshot.hasError &&
              snapshot.connectionState == ConnectionState.done) {
            return const ErrorState(message: 'تعذّر تحميل الأحاديث.');
          }
          final hadiths = snapshot.data;
          if (hadiths == null) {
            return const LoadingState();
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: hadiths.length + 1,
            itemBuilder: (context, index) {
              if (index == hadiths.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'النص من ويكي مصدر العربية برخصة CC BY-SA 4.0، دون '
                    'أسانيده، وترقيم الأحاديث فيه غير مطابق على نسخة مطبوعة.',
                    textAlign: TextAlign.center,
                    style: muted,
                  ),
                );
              }
              final hadith = hadiths[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        hadith.text,
                        style: theme.textTheme.bodyLarge?.copyWith(height: 1.9),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${hadith.book}، ${hadith.chapter}',
                              style: muted,
                            ),
                          ),
                          IconButton(
                            tooltip: 'إبلاغ عن خطأ',
                            icon: const Icon(Icons.flag_outlined),
                            onPressed: () => showReportDialog(
                              context,
                              ref: 'hadith ${hadith.book} ${hadith.number}',
                              text: hadith.text,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
