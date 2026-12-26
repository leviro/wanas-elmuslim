import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/user_store.dart';
import 'wird_format.dart';

const List<String> _unitSuggestions = <String>['صفحة', 'جزء', 'آية', 'مرة'];

typedef _WirdFormResult = ({
  String label,
  int? target,
  WirdPeriod period,
  String unit,
});

/// Adds a wird, or edits [existing].
Future<void> showWirdForm(BuildContext context, {Wird? existing}) async {
  final UserStore user = AppScope.of(context).user;
  final _WirdFormResult? result = await showDialog<_WirdFormResult>(
    context: context,
    builder: (_) => _WirdFormDialog(existing: existing),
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
  const _WirdFormDialog({this.existing});

  final Wird? existing;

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
    _label = TextEditingController(text: existing?.label ?? '');
    _target = TextEditingController(
      text: existing?.target == null ? '' : arabicDigits(existing!.target!),
    );
    _unit = TextEditingController(text: existing?.unit ?? '');
    _period = existing?.period ?? WirdPeriod.day;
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
            TextField(
              controller: _label,
              autofocus: widget.existing == null,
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
