import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/app/app.dart';
import 'package:wanasmuslim/app/bootstrap/app_initializer.dart';
import 'package:wanasmuslim/app/bootstrap/bootstrap_result.dart';
import 'package:wanasmuslim/app/lifecycle/app_companions.dart';
import 'package:wanasmuslim/app/bootstrap/bootstrap_screen.dart';

/// Opens local data before showing the app. A failure is shown, never
/// silently replaced by an empty in-memory store.
class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  final _navigator = GlobalKey<NavigatorState>();

  late Future<BootstrapResult> _services = AppInitializer.openServices();

  @override
  Widget build(BuildContext context) => FutureBuilder<BootstrapResult>(
    future: _services,
    builder: (context, snapshot) {
      if (snapshot.data case final services?) {
        return AppCompanions(
          navigator: _navigator,
          user: services.user,
          notifications: services.notifications,
          child: WanasApp(
            scope: services.scope,
            user: services.user,
            navigatorKey: _navigator,
          ),
        );
      }
      final error = snapshot.connectionState == ConnectionState.done
          ? snapshot.error
          : null;
      return BootstrapScreen(
        error: error,
        onRetry: () =>
            setState(() => _services = AppInitializer.openServices()),
      );
    },
  );
}
