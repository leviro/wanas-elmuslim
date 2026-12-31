/// The ninety-nine names with their meanings, and which of them the person has
/// learnt.
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/adhkar_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/async_states.dart';

/// Setting key listing the numbers of the names learnt.
const String kLearntNamesKey = 'names_learnt';

Set<int> decodeLearnt(String? raw) {
  if (raw == null) return {};
  try {
    return (jsonDecode(raw) as List).whereType<int>().toSet();
  } on FormatException {
    return {};
  } on TypeError {
    return {};
  }
}

/// What is known about the list, shown above it.
const String kNamesNote =
    'ثبت قوله ﷺ: «إن لله تسعة وتسعين اسمًا من أحصاها دخل الجنة» (متفق عليه). '
    'أما سرد الأسماء فمن رواية الترمذي (٣٥٠٧)، وقد ضعّفه أهل العلم. '
    'وعلامة * على اسم لا يثبته بعضهم في القرآن والسنة.';

class NamesScreen extends StatefulWidget {
  const NamesScreen({super.key});

  @override
  State<NamesScreen> createState() => _NamesScreenState();
}

class _NamesScreenState extends State<NamesScreen> {
  Future<List<DivineName>>? _names;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _names ??= AppScope.of(context).adhkar.names();
  }

  Future<void> _toggle(int number) async {
    final user = AppScope.of(context).user;
    final learnt = decodeLearnt(user.setting(kLearntNamesKey));
    learnt.contains(number) ? learnt.remove(number) : learnt.add(number);
    await user.setSetting(kLearntNamesKey, jsonEncode(learnt.toList()..sort()));
  }

  void _show(DivineName name) {
    final user = AppScope.of(context).user;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => ListenableBuilder(
        listenable: user,
        builder: (context, _) {
          final learnt = decodeLearnt(user.setting(kLearntNamesKey));
          final theme = Theme.of(context);
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            children: [
              Text(
                '${name.name}${name.disputed ? ' *' : ''}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: kQuranFont, fontSize: 40),
              ),
              const SizedBox(height: 12),
              Text(
                name.meaning,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.9),
              ),
              const SizedBox(height: 8),
              Text(
                'المعنى من ويكيبيديا العربية (CC BY-SA 4.0).',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.of(context).muted,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _toggle(name.number),
                icon: Icon(
                  learnt.contains(name.number)
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                ),
                label: Text(
                  learnt.contains(name.number) ? 'حفظته' : 'علّم أني حفظته',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;

    return Scaffold(
      appBar: AppBar(title: const Text('أسماء الله الحسنى')),
      body: FutureBuilder<List<DivineName>>(
        future: _names,
        builder: (context, snapshot) {
          if (snapshot.hasError &&
              snapshot.connectionState == ConnectionState.done) {
            return const ErrorState(message: 'تعذّر تحميل أسماء الله الحسنى.');
          }

          final names = snapshot.data;

          if (names == null) {
            return const LoadingState();
          }

          if (names.isEmpty) {
            return const EmptyState(message: 'لا توجد أسماء متاحة.');
          }
          return ListenableBuilder(
            listenable: user,
            builder: (context, _) {
              final learnt = decodeLearnt(user.setting(kLearntNamesKey));
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    sliver: SliverList.list(
                      children: [
                        Text(kNamesNote, style: theme.textTheme.bodySmall),
                        const SizedBox(height: 10),
                        Text(
                          'حفظت ${arabicDigits(learnt.length)} من '
                          '${arabicDigits(names.length)}',
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: learnt.length / names.length,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: large ? 2 : 3,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 1.5,
                      ),
                      itemCount: names.length,
                      itemBuilder: (context, index) {
                        final name = names[index];
                        final known = learnt.contains(name.number);
                        return Material(
                          color: known
                              ? scheme.secondaryContainer
                              : scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(AppRadii.tile),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _show(name),
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${name.name}${name.disputed ? ' *' : ''}',
                                  style: const TextStyle(
                                    fontFamily: kQuranFont,
                                    fontSize: 24,
                                    height: 1.8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
