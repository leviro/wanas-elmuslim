import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/tasbih.dart';
import '../../data/user_store.dart';
import 'wird_format.dart';

const List<String> _unitSuggestions = <String>['صفحة', 'جزء', 'آية', 'مرة'];

/// A ready-made daily wird goal that fills the new-wird form.
class WirdSuggestion {
  const WirdSuggestion({
    required this.label,
    required this.target,
    required this.unit,
    this.period = WirdPeriod.day,
  });

  final String label;
  final int target;
  final String unit;
  final WirdPeriod period;

  String get chipLabel => '$label · ${formatWirdCount(target, unit)}';
}

/// Plain daily wird suggestions. Dhikr wording comes directly from
/// [TasbihPhrase] already in the app.
final List<WirdSuggestion> kWirdSuggestions = <WirdSuggestion>[
  const WirdSuggestion(label: 'ورد القرآن', target: 4, unit: 'صفحة'),
  WirdSuggestion(label: TasbihPhrase.istighfar.label, target: 100, unit: 'مرة'),
  WirdSuggestion(label: TasbihPhrase.salat.label, target: 100, unit: 'مرة'),
  WirdSuggestion(
    label: TasbihPhrase.subhanAllah.label,
    target: 100,
    unit: 'مرة',
  ),
  WirdSuggestion(label: TasbihPhrase.tahlil.label, target: 100, unit: 'مرة'),
];

typedef _WirdFormResult = ({
  String label,
  int? target,
  WirdPeriod period,
  String unit,
});

/// Adds a wird, or edits [existing]. Pass [initial] to pre-fill a new wird.
Future<void> showWirdForm(
  BuildContext context, {
  Wird? existing,
  WirdSuggestion? initial,
}) async {
  final UserStore user = AppScope.of(context).user;
  final _WirdFormResult? result = await showDialog<_WirdFormResult>(
    context: context,
    builder: (_) => _WirdFormDialog(existing: existing, initial: initial),
  );
  if (result == null) return;
  if (existing == null) {
    await user.addWird(
      result.label,
      result.target,
      period: result.period,
      unit: result.unit,
    );
  } else {
    await user.updateWird(
      existing.id,
      label: result.label,
      target: result.target,
      period: result.period,
      unit: result.unit,
    );
  }
}

class _WirdFormDialog extends StatefulWidget {
  const _WirdFormDialog({this.existing, this.initial});

  final Wird? existing;
  final WirdSuggestion? initial;

  @override
  State<_WirdFormDialog> createState() => _WirdFormDialogState();
}

class _WirdFormDialogState extends State<_WirdFormDialog> {
  late final TextEditingController _label;
  late final TextEditingController _target;
  late final TextEditingController _unit;
  late WirdPeriod _period;
  String? _error;

  @override
  void initState() {
    super.initState();
    final Wird? existing = widget.existing;
    final WirdSuggestion? initial = existing == null ? widget.initial : null;
    _label = TextEditingController(
      text: existing?.label ?? initial?.label ?? '',
    );
    final int? initialTarget = existing?.target ?? initial?.target;
    _target = TextEditingController(
      text: initialTarget == null ? '' : arabicDigits(initialTarget),
    );
    _unit = TextEditingController(text: existing?.unit ?? initial?.unit ?? '');
    _period = existing?.period ?? initial?.period ?? WirdPeriod.day;
  }

  void _applySuggestion(WirdSuggestion suggestion) {
    setState(() {
      _label.text = suggestion.label;
      _target.text = arabicDigits(suggestion.target);
      _unit.text = suggestion.unit;
      _period = suggestion.period;
      _error = null;
    });
  }

  @override
  void dispose() {
    _label.dispose();
    _target.dispose();
    _unit.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  void _submit() {
    final String label = _label.text.trim();
    if (label.isEmpty) {
      setState(() => _error = 'أدخل اسم الوِرد');
      return;
    }
    final String rawTarget = _target.text.trim();
    int? target;
    if (rawTarget.isNotEmpty) {
      final int? parsed = parseWirdInt(rawTarget);
      if (parsed == null || parsed <= 0) {
        setState(() => _error = 'أدخل رقماً صحيحاً أكبر من صفر');
        return;
      }
      target = parsed;
    }
    Navigator.of(context).pop<_WirdFormResult>((
      label: label,
      target: target,
      period: _period,
      unit: _unit.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final String currentUnit = _unit.text.trim();

    return AlertDialog(
      title: Text(widget.existing == null ? 'إضافة وِرد' : 'تعديل الوِرد'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.existing == null) ...[
              Text('اقتراحات جاهزة', style: text.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final WirdSuggestion suggestion in kWirdSuggestions)
                    ActionChip(
                      label: Text(
                        suggestion.chipLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () => _applySuggestion(suggestion),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _label,
              autofocus: false,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'اسم الوِرد',
                hintText: 'مثال: الاستغفار',
              ),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 16),
            Text('الفترة', style: text.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final WirdPeriod period in WirdPeriod.values)
                  ChoiceChip(
                    label: Text(period.arabicName),
                    selected: _period == period,
                    onSelected: (_) => setState(() => _period = period),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _target,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'الهدف (اختياري)',
                hintText: 'مثال: ١٠',
              ),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _unit,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'الوحدة (اختياري)',
                hintText: 'مثال: صفحة',
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final String suggestion in _unitSuggestions)
                  ChoiceChip(
                    label: Text(suggestion),
                    selected: currentUnit == suggestion,
                    onSelected: (bool selected) {
                      setState(() {
                        _unit.text = selected ? suggestion : '';
                        _error = null;
                      });
                    },
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: text.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: _submit,
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
