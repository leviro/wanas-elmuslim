/// Purification: washing and its sunnah for everyone, then what men or women
/// need. Women also keep their days of excuse here. Ahadith from HadeethEnc.
library;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_scope.dart';
import '../../app/report_dialog.dart';
import '../../core/dates.dart';
import '../../data/adhkar_repository.dart';
import '../../data/app_settings.dart';
import '../../data/companion.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/tahara.dart';
import '../../theme/app_theme.dart';
import '../prayer/prayer_format.dart';
import '../profile/profile_screen.dart';
import '../../widgets/async_states.dart';

const String _credit =
    'الأحاديث وشرحها من موسوعة الأحاديث النبوية HadeethEnc.com، الإصدار 2.';

Future<void> openTahara(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const TaharaScreen()));

class TaharaScreen extends StatefulWidget {
  const TaharaScreen({super.key});

  @override
  State<TaharaScreen> createState() => _TaharaScreenState();
}

class _TaharaScreenState extends State<TaharaScreen> {
  Future<List<TaharaHadith>>? _hadiths;

  /// When she said she became pure, once she has.
  DateTime? _pureAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hadiths ??= AppScope.of(context).adhkar.tahara();
  }

  /// Asks the time, today, and works out what is due from it.
  Future<DateTime?> _askTime() async {
    final now = AppScope.of(context).clock();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
      helpText: 'متى طهرتِ؟',
    );
    if (picked == null) return null;
    final at = DateTime(
      now.year,
      now.month,
      now.day,
      picked.hour,
      picked.minute,
    );
    // A later hour than now is last night's.
    return at.isAfter(now) ? at.subtract(const Duration(days: 1)) : at;
  }

  Future<void> _pure() async {
    final at = await _askTime();
    if (at == null || !mounted) return;
    final scope = AppScope.of(context);
    await scope.user.setExcused(false, logicalDay(scope.user.prayerConfig, at));
    await scope.notifications?.reschedule();
    if (mounted) setState(() => _pureAt = at);
  }

  Future<void> _start() async {
    final scope = AppScope.of(context);
    await scope.user.setExcused(
      true,
      logicalDay(scope.user.prayerConfig, scope.clock()),
    );
    await scope.notifications?.reschedule();
    if (mounted) setState(() => _pureAt = null);
  }

  Future<void> _setDays(int days) async {
    final scope = AppScope.of(context);
    await scope.user.setExcuseDays(days);
    await scope.notifications?.reschedule();
  }

  Future<void> _source(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } on Exception {
      // No browser to show it.
    }
  }

  Widget _card(List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: children,
      ),
    ),
  );

  Widget _state(AppScope scope) {
    final theme = Theme.of(context);
    final started = scope.user.excuseStarted;
    final days = scope.user.excuseDays;
    final today = logicalDay(scope.user.prayerConfig, scope.clock());
    final day = started == null
        ? 0
        : DateTime.utc(today.year, today.month, today.day)
                  .difference(
                    DateTime.utc(started.year, started.month, started.day),
                  )
                  .inDays +
              1;
    return _card([
      Text(
        started == null
            ? 'لا عذر الآن'
            : 'اليوم ${arabicDigits(day)} من العذر، والمعتاد ${arabicDigits(days)} أيام',
        style: theme.textTheme.titleMedium,
      ),
      Row(
        children: [
          Expanded(
            child: Text('مدتك المعتادة', style: theme.textTheme.bodyMedium),
          ),
          IconButton(
            tooltip: 'يوم أقل',
            icon: const Icon(Icons.remove_rounded),
            onPressed: days > 3 ? () => _setDays(days - 1) : null,
          ),
          Text(arabicDigits(days), style: theme.textTheme.titleMedium),
          IconButton(
            tooltip: 'يوم أكثر',
            icon: const Icon(Icons.add_rounded),
            onPressed: days < 15 ? () => _setDays(days + 1) : null,
          ),
        ],
      ),
      started == null
          ? OutlinedButton(onPressed: _start, child: const Text('عندي عذر'))
          : FilledButton(onPressed: _pure, child: const Text('طهرتُ')),
    ]);
  }

  Widget _due(AppScope scope, DateTime at) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    final (:current, :earlier) = owedAt(
      at,
      prayerDayFor(scope.user.prayerConfig, at).times,
    );
    return _card([
      Text('طهرتِ ${formatPrayerTime(at)}', style: theme.textTheme.titleMedium),
      if (current == null)
        const Text('لا صلاة عليكِ الآن، وصلاتك القادمة الظهر.')
      else ...[
        Text(
          'اغتسلي ثم صلّي ${current.arabicName}.',
          style: theme.textTheme.titleSmall,
        ),
        if (earlier != null) ...[
          Text(
            'عند جمهور الفقهاء تقضين ${earlier.arabicName} معها، '
            'ولو ضاق الوقت.',
          ),
          Text(
            'وعند الحنفية لا يلزمك إلا ${current.arabicName}، إن بقي من الوقت '
            'ما يسع الغسل وتكبيرة الإحرام.',
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => _source(kMajoritySource),
                child: const Text('دار الإفتاء الأردنية'),
              ),
              TextButton(
                onPressed: () => _source(kHanafiSource),
                child: const Text('الدرر السنية'),
              ),
            ],
          ),
        ],
      ],
      Text('واتبعي ما تعملين به، أو اسألي من تثقين بعلمه.', style: muted),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('الطهارة')),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (context, _) => FutureBuilder<List<TaharaHadith>>(
          future: _hadiths,
          builder: (context, snapshot) {
            final hadiths = snapshot.data ?? const <TaharaHadith>[];
            Widget section(String title, String topic) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                SectionHeader(title: title),
                for (final h in hadiths)
                  if (h.topic == topic) _HadithCard(hadith: h),
              ],
            );
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (scope.user.gender == Gender.woman) ...[
                  _state(scope),
                  if (_pureAt case final at?) ...[
                    const SizedBox(height: 10),
                    _due(scope, at),
                  ],
                  const SizedBox(height: 16),
                ],
                if (scope.user.gender == null) ...[
                  _card([
                    const Text('اختر الجنس في «ملفي» ليظهر القسم المناسب.'),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ProfileScreen(),
                        ),
                      ),
                      child: const Text('ملفي'),
                    ),
                  ]),
                  const SizedBox(height: 16),
                ],
                if (snapshot.connectionState == ConnectionState.waiting)
                  const LoadingState()
                else if (snapshot.hasError)
                  const ErrorState(message: 'تعذّر تحميل أحاديث الطهارة.')
                else if (hadiths.isEmpty)
                  const EmptyState(message: 'لا توجد أحاديث متاحة.')
                else ...[
                  section('صفة الغسل', 'ghusl'),
                  const SizedBox(height: 16),
                  section('متى يجب الغسل', 'causes'),
                  const SizedBox(height: 16),
                  section('آداب وسنن', 'manners'),
                  if (scope.user.gender case final gender?) ...[
                    const SizedBox(height: 16),
                    gender == Gender.man
                        ? section('للرجال', 'men')
                        : section('للنساء', 'women'),
                  ],
                  const SizedBox(height: 12),
                  Text(_credit, style: muted),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HadithCard extends StatelessWidget {
  const _HadithCard({required this.hadith});

  final TaharaHadith hadith;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        title: Text(hadith.title, style: theme.textTheme.titleSmall),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            hadith.text,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.9),
          ),
          const SizedBox(height: 6),
          Text('${hadith.attribution} · ${hadith.grade}', style: muted),
          const SizedBox(height: 10),
          Text(hadith.explanation, style: const TextStyle(height: 1.8)),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => showReportDialog(
                context,
                ref: 'tahara ${hadith.topic}',
                text: hadith.title,
              ),
              icon: const Icon(Icons.flag_outlined),
              label: const Text('إبلاغ عن خطأ'),
            ),
          ),
        ],
      ),
    );
  }
}
