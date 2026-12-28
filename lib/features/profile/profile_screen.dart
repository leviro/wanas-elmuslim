/// What the user chooses to tell about themselves: name, date of birth and
/// gender. All optional, kept on the phone and never sent anywhere by the app.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/companion.dart';
import '../../theme/app_theme.dart';
import '../prayer/prayer_format.dart';

const int _oldestYear = 1900;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  int? _day;
  int? _month;
  int? _year;
  Gender? _gender;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final user = AppScope.of(context).user;
    _name.text = user.name;
    final born = user.birthDate;
    _day = born?.day;
    _month = born?.month;
    _year = born?.year;
    _gender = user.gender;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// The date picked, once all three parts are, with the day kept inside the
  /// month.
  DateTime? get _born {
    final (day, month, year) = (_day, _month, _year);
    if (day == null || month == null || year == null) return null;
    final last = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, day > last ? last : day);
  }

  Future<void> _save() async {
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await scope.user.saveProfile(
      name: _name.text,
      birthDate: _born,
      gender: _gender,
    );
    // The reminders of the excuse depend on the gender.
    await scope.notifications?.reschedule();
    messenger.showSnackBar(const SnackBar(content: Text('حُفظت بياناتك.')));
    if (mounted) await Navigator.of(context).maybePop();
  }

  Widget _part(
    String label,
    int? value,
    Iterable<int> choices,
    String Function(int) show,
    ValueChanged<int?> onChanged,
  ) => DropdownButtonFormField<int?>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      const DropdownMenuItem<int?>(child: Text('غير محدد')),
      for (final choice in choices)
        DropdownMenuItem<int?>(value: choice, child: Text(show(choice))),
    ],
    onChanged: onChanged,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    final today = AppScope.of(context).clock();
    final born = _born;

    return Scaffold(
      appBar: AppBar(title: const Text('ملفي')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            'كل الحقول اختيارية. بياناتك محفوظة على موبايلك، والتطبيق لا '
            'يرسلها إلى أي جهة خارجية. وإن كان النسخ الاحتياطي في الهاتف '
            'مفعّلاً فقد تُنسخ مع بيانات التطبيق إلى حسابك.',
            style: muted,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            maxLength: 30,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'الاسم',
              counterText: '',
            ),
          ),
          const SizedBox(height: 16),
          Text('تاريخ الميلاد', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(
            spacing: 8,
            children: [
              Expanded(
                flex: 2,
                child: _part(
                  'اليوم',
                  _day,
                  [for (var d = 1; d <= 31; d++) d],
                  arabicDigits,
                  (v) => setState(() => _day = v),
                ),
              ),
              Expanded(
                flex: 3,
                child: _part(
                  'الشهر',
                  _month,
                  [for (var m = 1; m <= 12; m++) m],
                  (m) => kArabicMonths[m - 1],
                  (v) => setState(() => _month = v),
                ),
              ),
              Expanded(
                flex: 3,
                child: _part(
                  'السنة',
                  _year,
                  [for (var y = today.year; y >= _oldestYear; y--) y],
                  arabicDigits,
                  (v) => setState(() => _year = v),
                ),
              ),
            ],
          ),
          if (born != null) ...[
            const SizedBox(height: 6),
            Text(
              'العمر: ${arabicDigits(ageOn(born, today))} سنة',
              style: muted,
            ),
          ],
          const SizedBox(height: 16),
          Text('الجنس', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<Gender>(
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: Gender.man, label: Text('رجل')),
              ButtonSegment(value: Gender.woman, label: Text('امرأة')),
            ],
            selected: {?_gender},
            onSelectionChanged: (picked) =>
                setState(() => _gender = picked.firstOrNull),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('حفظ')),
        ],
      ),
    );
  }
}
