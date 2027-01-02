/// Everything the phone must be asked for, in one place with its state.
library;

import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/platform.dart';
import '../../data/reminders/adhan_backend.dart';
import '../../theme/app_theme.dart';

enum _Need {
  notifications('الإشعارات', 'مواقيت الصلاة والأذكار'),
  exactAlarms('المنبهات الدقيقة', 'حتى يصل التنبيه في وقته'),
  overlay('الظهور فوق التطبيقات', 'نافذة الأذان والذكر العائم'),
  fullScreen('الظهور على شاشة القفل', 'نافذة الأذان والهاتف مقفل'),
  battery('العمل في الخلفية', 'حتى لا يوقفه الهاتف لتوفير البطارية'),
  location('الموقع', 'المواقيت والقبلة والمساجد القريبة');

  const _Need(this.title, this.why);

  final String title;
  final String why;

  AdhanPermission? get adhan => switch (this) {
    overlay => AdhanPermission.overlay,
    fullScreen => AdhanPermission.fullScreen,
    battery => AdhanPermission.battery,
    _ => null,
  };
}

/// Asks which are given when shown and each time the app comes back, and builds
/// with the answers. Only what this phone can answer for is in [_Need] map.
class _Permissions extends StatefulWidget {
  const _Permissions({required this.builder});

  final Widget Function(
    BuildContext context,
    Map<_Need, bool> given,
    Future<void> Function(_Need) allow,
    Future<void> Function() refresh,
  )
  builder;

  @override
  State<_Permissions> createState() => _PermissionsState();
}

class _PermissionsState extends State<_Permissions>
    with WidgetsBindingObserver {
  final Map<_Need, bool> _given = {};
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checked) {
      _checked = true;
      unawaited(_refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final notifications = AppScope.of(context).notifications;
    if (notifications != null) {
      final enabled = await notifications.hasNotificationPermission();
      final exact = isIos || await notifications.canScheduleExactAlarms();
      final missing = isIos
          ? const <AdhanPermission>{}
          : await notifications.adhan.missing();
      if (!mounted) return;
      setState(() {
        _given[_Need.notifications] = enabled;
        if (!isIos) {
          _given[_Need.exactAlarms] = exact;
          for (final need in _Need.values) {
            if (need.adhan case final permission?) {
              _given[need] = !missing.contains(permission);
            }
          }
        }
      });
    }
    // Asked last: without the plugin there is no answer to wait for.
    try {
      final location = await Geolocator.checkPermission();
      if (!mounted) return;
      setState(
        () => _given[_Need.location] =
            location == LocationPermission.whileInUse ||
            location == LocationPermission.always,
      );
    } on Exception {
      // No location service on this platform: no row.
    }
  }

  /// Android stops asking after a refusal, so the settings page is offered.
  void _offerSettings() => offerAppSettings(context);

  Future<void> _allow(_Need need) async {
    final notifications = AppScope.of(context).notifications;
    switch (need) {
      case _Need.notifications:
        final granted = await notifications?.requestPermissions() ?? false;
        if (!granted && mounted) _offerSettings();
      case _Need.exactAlarms:
        await notifications?.requestExactAlarms();
      case _Need.location:
        final answer = await Geolocator.requestPermission();
        if (answer == LocationPermission.deniedForever && mounted) {
          _offerSettings();
        }
      case _Need.overlay || _Need.fullScreen || _Need.battery:
        await notifications?.adhan.request(need.adhan!);
    }
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _given, _allow, _refresh);
}

/// Android stops asking after a refusal, so the settings page is offered.
void offerAppSettings(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: const Text('لم يُفعَّل. يمكنك تفعيله من إعدادات الهاتف.'),
      action: SnackBarAction(
        label: 'فتح الإعدادات',
        onPressed: () => unawaited(Geolocator.openAppSettings()),
      ),
    ),
  );
}

/// The settings row: how many are missing, leading to the list.
class PermissionsTile extends StatelessWidget {
  const PermissionsTile({super.key});

  @override
  Widget build(BuildContext context) => _Permissions(
    builder: (context, given, _, refresh) {
      if (given.isEmpty) return const SizedBox.shrink();
      final missing = given.values.where((ok) => !ok).length;
      return Card(
        child: ListTile(
          leading: Icon(
            missing == 0
                ? Icons.verified_user_outlined
                : Icons.gpp_maybe_outlined,
          ),
          title: const Text('الأذونات'),
          subtitle: Text(
            missing == 0
                ? 'كلها مفعّلة'
                : 'غير مفعّل: ${arabicDigits(missing)}',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PermissionsScreen(),
              ),
            );
            await refresh();
          },
        ),
      );
    },
  );
}

class PermissionsScreen extends StatelessWidget {
  const PermissionsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الأذونات')),
    body: _Permissions(
      builder: (context, given, allow, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          for (final need in _Need.values)
            if (given[need] case final ok?)
              Card(
                child: ListTile(
                  title: Text(need.title),
                  subtitle: Text(need.why),
                  trailing: ok
                      ? Icon(
                          Icons.check_rounded,
                          color: AppColors.of(context).accent,
                          semanticLabel: 'مفعّل',
                        )
                      : TextButton(
                          onPressed: () => unawaited(allow(need)),
                          child: const Text('سماح'),
                        ),
                ),
              ),
        ],
      ),
    ),
  );
}

/// One line on a screen that something is not allowed, leading to where it is.
class PermissionsNotice extends StatelessWidget {
  const PermissionsNotice({super.key, required this.message, this.onReturn});

  final String message;

  /// Called when the user comes back, to check again.
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.surfaceContainerHigh,
      child: ListTile(
        leading: Icon(Icons.gpp_maybe_outlined, color: scheme.primary),
        title: Text(message),
        subtitle: const Text('راجع الأذونات'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const PermissionsScreen()),
          );
          onReturn?.call();
        },
      ),
    );
  }
}
