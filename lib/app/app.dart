import 'package:material_ui/material_ui.dart';
import '../data/user_store.dart';

import '../data/app_settings.dart';
import '../features/home/home_screen.dart';
import '../theme/app_theme.dart';
import 'app_scope.dart';

/// Material app and theme. [scope] wraps the navigator so pushed routes can
/// reach the services.
class WanasApp extends StatelessWidget {
  const WanasApp({
    super.key,
    required this.scope,
    required this.user,
    this.home = const HomeScreen(),
    this.navigatorKey,
  });
  final UserStore user;
  final AppScope Function(Widget child) scope;
  final Widget home;

  /// Lets a tapped notification open its screen.
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: user.settingsRevision,
      builder: (context, _, _) => MaterialApp(
        title: 'ونس المسلم',
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: user.themeMode,
        builder: (context, child) => scope(
          Directionality(textDirection: TextDirection.rtl, child: child!),
        ),
        home: home,
      ),
    );
  }
}
