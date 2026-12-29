/// Choose a reciter and how much of the Quran, then download or listen.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/quran_models.dart';
import '../../data/recitations.dart';
import '../../theme/app_theme.dart';
import 'reader_sheets.dart';

/// What to play: [ayahs] in order, beginning at [start].
typedef RecitationRequest = ({String reciter, List<AyahRef> ayahs, int start});

enum RecitationUnit {
  ayah('آية'),
  surah('سورة'),
  page('صفحة'),
  juz('جزء'),
  all('المصحف كامل');

  const RecitationUnit(this.label);

  final String label;
}

/// Opens the choice around [anchor]. Null when nothing is to be played.
Future<RecitationRequest?> showRecitationSheet(
  BuildContext context,
  AyahRef anchor,
) => showModalBottomSheet<RecitationRequest>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => RecitationSheet(anchor: anchor),
);

/// `١٢ ميجا`, or `١٫٢ جيجا` from a thousand.
String recitationSize(int bytes) {
  final megabytes = bytes / 1000000;
  if (megabytes < 1) return 'أقل من ١ ميجا';
  if (megabytes < 1000) return '${arabicDigits(megabytes.round())} ميجا';
  final tenths = (megabytes / 100).round();
  return '${arabicDigits(tenths ~/ 10)}٫${arabicDigits(tenths % 10)} جيجا';
}

class RecitationSheet extends StatefulWidget {
  const RecitationSheet({super.key, required this.anchor});

  final AyahRef anchor;

  @override
  State<RecitationSheet> createState() => _RecitationSheetState();
}

class _RecitationSheetState extends State<RecitationSheet> {
  AppScope? _scope;
  late String _reciter;
  RecitationUnit _unit = RecitationUnit.surah;
  late int _surah = widget.anchor.surah;
  late int _ayah = widget.anchor.ayah;
  int _page = 1;
  int _juz = 1;

  List<Surah>? _surahs;
  List<AyahRef> _chosen = const [];
  Set<AyahRef> _have = const {};

  /// Null while it loads, or when there is no connection to load it.
  ReciterIndex? _index;
  bool _failed = false;
  bool _wasBusy = false;
  int _request = 0;

  Recitations get _recitations => _scope!.recitations;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scope != null) return;
    final scope = _scope = AppScope.of(context);
    _reciter = scope.user.reciter;
    _wasBusy = scope.recitations.job != null;
    scope.recitations.addListener(_onJob);
    _open();
  }

  @override
  void dispose() {
    _scope?.recitations.removeListener(_onJob);
    super.dispose();
  }

  Future<void> _open() async {
    final quran = _scope!.quran;
    final surahs = await quran.surahs();
    final page = await quran.pageOf(widget.anchor);
    final juz = await quran.juzOf(widget.anchor);
    if (!mounted) return;
    setState(() {
      _surahs = surahs;
      _page = page;
      _juz = juz;
    });
    _loadIndex();
    await _refresh();
  }

  Future<void> _loadIndex() async {
    final reciter = _reciter;
    try {
      final index = await _recitations.index(reciter);
      if (mounted && reciter == _reciter) setState(() => _index = index);
    } on Object catch (error) {
      // Only the size is missing; downloading says so if it still cannot.
      debugPrint('No recitation index: $error');
    }
  }

  /// The chosen ayahs and which of them are on the phone.
  Future<void> _refresh() async {
    final request = ++_request;
    final quran = _scope!.quran;
    final chosen = switch (_unit) {
      RecitationUnit.ayah => [AyahRef(_surah, _ayah)],
      RecitationUnit.surah => await quran.ayahs(surah: _surah),
      RecitationUnit.page => await quran.ayahs(page: _page),
      RecitationUnit.juz => await quran.ayahs(juz: _juz),
      RecitationUnit.all => await quran.ayahs(),
    };
    final have = await _recitations.downloaded(_reciter);
    if (!mounted || request != _request) return;
    setState(() {
      _chosen = chosen;
      _have = {
        for (final ayah in chosen)
          if (have.contains(ayah)) ayah,
      };
    });
  }

  void _onJob() {
    final busy = _recitations.job != null;
    // The folder is read again only when a download ends or files are removed,
    // not for every ayah that arrives.
    if (!busy) _refresh();
    if (busy || _wasBusy) setState(() {});
    _wasBusy = busy;
  }

  void _choose(VoidCallback change) {
    setState(() {
      change();
      _failed = false;
    });
    _refresh();
  }

  void _chooseReciter(String id) {
    _scope!.user.setReciter(id);
    _choose(() {
      _reciter = id;
      _index = null;
      _chosen = const [];
    });
    _loadIndex();
  }

  Future<void> _download() async {
    // The app's own messenger: it can still speak after the sheet is closed.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _failed = false);
    final ok = await _recitations.download(_reciter, _chosen);
    if (mounted) {
      setState(() => _failed = !ok);
      if (ok && _index == null) _loadIndex();
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(ok ? 'انتهى تحميل التلاوة' : _failure)),
      );
    }
  }

  static const _failure =
      'تعذّر إكمال التحميل. تأكد من الإنترنت ومساحة الهاتف ثم أعد المحاولة.';

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('حذف التلاوة المحمَّلة؟'),
        content: Text(
          'ستُحذف ${arabicDigits(_have.length)} من آيات ${kReciters[_reciter]} '
          'من هاتفك. يمكنك تحميلها مرة أخرى.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (sure ?? false) await _recitations.delete(_reciter, _have);
  }

  Widget _number({
    required String label,
    required int value,
    required int count,
    required ValueChanged<int> onChanged,
    String Function(int)? name,
  }) => DropdownButtonFormField<int>(
    key: ValueKey((label, value, count)),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (var i = 1; i <= count; i++)
        DropdownMenuItem(
          value: i,
          child: Text(name?.call(i) ?? arabicDigits(i)),
        ),
    ],
    onChanged: (chosen) => onChanged(chosen!),
  );

  Widget _picker(List<Surah> surahs) {
    final surah = _number(
      label: 'السورة',
      value: _surah,
      count: surahs.length,
      name: (i) => '${arabicDigits(i)}. ${surahs[i - 1].name}',
      onChanged: (i) => _choose(() {
        _surah = i;
        _ayah = 1;
      }),
    );
    return switch (_unit) {
      RecitationUnit.ayah => Row(
        children: [
          Expanded(flex: 3, child: surah),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: _number(
              label: 'الآية',
              value: _ayah,
              count: surahs[_surah - 1].ayahCount,
              onChanged: (i) => _choose(() => _ayah = i),
            ),
          ),
        ],
      ),
      RecitationUnit.surah => surah,
      RecitationUnit.page => OutlinedButton.icon(
        icon: const Icon(Icons.find_in_page_outlined),
        label: Text('صفحة ${arabicDigits(_page)}'),
        onPressed: () async {
          final number = await showPageNumberDialog(context);
          if (number != null && mounted) _choose(() => _page = number);
        },
      ),
      RecitationUnit.juz => _number(
        label: 'الجزء',
        value: _juz,
        count: 30,
        onChanged: (i) => _choose(() => _juz = i),
      ),
      RecitationUnit.all => const SizedBox.shrink(),
    };
  }

  String get _state {
    final missing = [
      for (final ayah in _chosen)
        if (!_have.contains(ayah)) ayah,
    ];
    if (_chosen.isEmpty) return '';
    if (missing.isEmpty) return 'محمَّلة على الهاتف';
    final index = _index;
    return [
      'عدد الآيات ${arabicDigits(_chosen.length)}',
      if (_have.isNotEmpty) 'المحمَّل ${arabicDigits(_have.length)}',
      if (index != null)
        'حجم الباقي ${recitationSize(recitationBytes(index, missing))}',
    ].join('، ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.of(context).muted;
    final surahs = _surahs;
    if (surahs == null) {
      return const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final job = _recitations.job;
    final ready = _chosen.isNotEmpty && _have.length == _chosen.length;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('التلاوات', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final MapEntry(:key, :value) in kReciters.entries)
                  ChoiceChip(
                    label: Text(value),
                    selected: key == _reciter,
                    onSelected: (_) => _chooseReciter(key),
                  ),
              ],
            ),
            const Divider(height: 24),
            Wrap(
              spacing: 8,
              children: [
                for (final unit in RecitationUnit.values)
                  ChoiceChip(
                    label: Text(unit.label),
                    selected: unit == _unit,
                    onSelected: (_) => _choose(() {
                      _unit = unit;
                      _chosen = const [];
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _picker(surahs),
            const SizedBox(height: 12),
            Text(_state, style: theme.textTheme.bodySmall),
            if (_failed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _failure,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            if (job != null) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: job.total == 0 ? null : job.done / job.total,
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'يُحمَّل ${kReciters[job.reciter]}: '
                      '${arabicDigits(job.done)} من ${arabicDigits(job.total)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: _recitations.cancel,
                    child: const Text('إيقاف'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (ready)
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: const Text('استماع'),
                onPressed: () {
                  final at = _chosen.indexOf(widget.anchor);
                  Navigator.of(context).pop<RecitationRequest>((
                    reciter: _reciter,
                    ayahs: _chosen,
                    start: at < 0 ? 0 : at,
                  ));
                },
              )
            else
              FilledButton.icon(
                icon: const Icon(Icons.download_outlined),
                label: const Text('تحميل'),
                onPressed: job != null || _chosen.isEmpty ? null : _download,
              ),
            if (_have.isNotEmpty && job == null)
              TextButton(
                onPressed: _delete,
                child: const Text('حذف المحمَّل من هذا الاختيار'),
              ),
            Text(
              'التلاوات من MP3Quran. يستمر التحميل ما دام التطبيق مفتوحاً.',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
