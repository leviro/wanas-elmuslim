import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/home/home_screen.dart';
import '../../features/library/screens/library_screen.dart';
import '../../features/more/screens/more_screen.dart';
import '../../features/quran/quran_home_screen.dart';
import '../../features/worship/screens/worship_screen.dart';
import 'app_nav_bar.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  static const _screens = [
    HomeScreen(),
    QuranHomeScreen(),
    WorshipScreen(),
    LibraryScreen(),
    MoreScreen(),
  ];

  static const _items = [
    AppNavItem(
      label: 'الرئيسية',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    AppNavItem(
      label: 'القرآن',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    AppNavItem(
      label: 'العبادات',
      icon: Icons.mosque_outlined,
      selectedIcon: Icons.mosque_rounded,
    ),
    AppNavItem(
      label: 'المكتبة',
      icon: Icons.local_library_outlined,
      selectedIcon: Icons.local_library_rounded,
    ),
    AppNavItem(
      label: 'المزيد',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
    ),
  ];

  int _index = 0;
  final _visited = <int>{0};

  /// The side the coming tab slides in from: -1 left, 1 right.
  double _side = 0;

  late final AnimationController _page = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: 1,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _page,
    curve: Curves.easeOut,
  );

  void _select(int index) {
    if (index == _index) return;
    // A keyboard open on one tab must not follow to the next.
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick().ignore();
    final ahead = index > _index;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    setState(() {
      _side = ahead == rtl ? -1 : 1;
      _index = index;
      _visited.add(index);
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _page.value = 1;
    } else {
      _page.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Back from another tab returns home; only from home it leaves the app.
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        body: FadeTransition(
          opacity: _fade,
          child: AnimatedBuilder(
            animation: _page,
            builder: (context, child) => Transform.translate(
              offset: Offset(
                _side * 28 * (1 - Curves.easeOutCubic.transform(_page.value)),
                0,
              ),
              child: child,
            ),
            child: IndexedStack(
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
          ),
        ),
        bottomNavigationBar: AppNavBar(
          items: _items,
          index: _index,
          onSelected: _select,
        ),
      ),
    );
  }
}
