import 'package:material_ui/material_ui.dart';
import '../../features/home/home_screen.dart';
import '../../features/quran/quran_home_screen.dart';
import '../../features/worship/screens/worship_screen.dart';
import '../../features/library/screens/library_screen.dart';
import '../../features/more/screens/more_screen.dart';
import '../../theme/app_theme.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final _visited = <int>{0};
  static const _screens = [
    HomeScreen(),
    QuranHomeScreen(),
    WorshipScreen(),
    LibraryScreen(),
    MoreScreen(),
  ];
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = AppColors.of(context).accent;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < _screens.length; i++)
            TickerMode(
              enabled: i == _index,
              child: _visited.contains(i)
                  ? _screens[i]
                  : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: scheme.surfaceContainerLow,
            indicatorColor: accent.withValues(alpha: .12),
            elevation: 0,
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                color: states.contains(WidgetState.selected)
                    ? accent
                    : scheme.onSurfaceVariant,
              ),
            ),
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => theme.textTheme.labelSmall?.copyWith(
                color: states.contains(WidgetState.selected)
                    ? accent
                    : scheme.onSurfaceVariant,
                fontWeight: states.contains(WidgetState.selected)
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (index) => setState(() {
              _index = index;
              _visited.add(index);
            }),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'الرئيسية',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book_rounded),
                label: 'القرآن',
              ),
              NavigationDestination(
                icon: Icon(Icons.mosque_outlined),
                label: 'العبادات',
              ),
              NavigationDestination(
                icon: Icon(Icons.local_library_outlined),
                selectedIcon: Icon(Icons.local_library_rounded),
                label: 'المكتبة',
              ),
              NavigationDestination(
                icon: Icon(Icons.more_horiz),
                label: 'المزيد',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
