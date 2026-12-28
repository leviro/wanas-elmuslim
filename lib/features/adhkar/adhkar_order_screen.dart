/// Lets the user put the dhikr of one set in the order they say it.
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/adhkar_repository.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';
import 'adhkar_logic.dart';

String _orderKey(int categoryId) => 'adhkar_order_$categoryId';

/// [items] in the order the user saved for this set, if any.
List<DhikrItem> savedOrder(
  UserStore user,
  int categoryId,
  List<DhikrItem> items,
) {
  final saved = user.setting(_orderKey(categoryId));
  if (saved == null || saved.isEmpty) return items;
  final Object? ids;
  try {
    ids = jsonDecode(saved);
  } on FormatException {
    return items;
  }
  return ids is List ? orderedItems(items, ids.whereType<String>()) : items;
}

class AdhkarOrderScreen extends StatefulWidget {
  const AdhkarOrderScreen({
    super.key,
    required this.category,
    required this.defaults,
  });

  final AdhkarCategory category;

  /// The items as they come, before any reordering.
  final List<DhikrItem> defaults;

  @override
  State<AdhkarOrderScreen> createState() => _AdhkarOrderScreenState();
}

class _AdhkarOrderScreenState extends State<AdhkarOrderScreen> {
  List<DhikrItem>? _items;

  Future<void> _save(List<DhikrItem> items) async {
    setState(() => _items = items);
    final user = AppScope.of(context).user;
    final original = [for (final item in widget.defaults) item.id];
    final chosen = [for (final item in items) item.id];
    await user.setSetting(
      _orderKey(widget.category.id),
      // Nothing to remember when it is back to how it came.
      chosen.join() == original.join() ? '' : jsonEncode(chosen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extra = AppColors.of(context);
    final items = _items ??= savedOrder(
      AppScope.of(context).user,
      widget.category.id,
      widget.defaults,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('ترتيب الأذكار'),
        actions: [
          TextButton(
            onPressed: () => _save(widget.defaults),
            child: const Text('الترتيب الأصلي'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ReorderableListView.builder(
          buildDefaultDragHandles: false,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          itemCount: items.length,
          onReorderItem: (from, to) {
            final next = [...items];
            next.insert(to, next.removeAt(from));
            _save(next);
          },
          itemBuilder: (context, index) {
            final item = items[index];
            // The card theme has no margin, so the gap is added here.
            return Padding(
              key: ValueKey(item.id),
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsetsDirectional.fromSTEB(
                    16,
                    10,
                    8,
                    10,
                  ),
                  title: Text(
                    item.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    // Room for the marks above and below the letters.
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.8),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${arabicDigits(item.count)} ×',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: extra.muted,
                      ),
                    ),
                  ),
                  trailing: ReorderableDragStartListener(
                    index: index,
                    child: const SizedBox.square(
                      dimension: 48,
                      child: Icon(
                        Icons.drag_handle_rounded,
                        semanticLabel: 'اسحب لتغيير الترتيب',
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
