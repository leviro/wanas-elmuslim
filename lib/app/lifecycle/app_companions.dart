import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:wanasmuslim/app/device.dart';
import 'package:wanasmuslim/app/notification_router.dart';
import 'package:wanasmuslim/app/web_link.dart';
import 'package:wanasmuslim/app/widget_sync.dart';
import 'package:wanasmuslim/core/platform.dart';
import 'package:wanasmuslim/data/dhikr_popup.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/user_store.dart';

/// Keeps what lives outside the app in step with it: scheduled notifications
/// and home screen widgets. Also opens the links those send back.
class AppCompanions extends StatefulWidget {
  const AppCompanions({
    super.key,
    required this.navigator,
    required this.user,
    required this.notifications,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigator;
  final UserStore user;
  final NotificationService? notifications;
  final Widget child;

  @override
  State<AppCompanions> createState() => _AppCompanionsState();
}

class _AppCompanionsState extends State<AppCompanions>
    with WidgetsBindingObserver {
  static const _links = MethodChannel('wanas/link');

  Timer? _debounce;
  Timer? _widgetDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.user.settingsRevision.addListener(_onSettingsChanged);
    widget.user.addListener(_onDataChanged);
    widget.notifications?.tappedPayload.addListener(_openTapped);
    _links.setMethodCallHandler((call) async {
      if (call.method == 'open') _open(call.arguments as String?);
    });
    // The tap or link that launched the app arrived before this widget did.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _openTapped();
      try {
        _open(await _links.invokeMethod<String>('initial'));
      } on MissingPluginException {
        // Tests and platforms without the Android side.
      }
    });
    _refresh();
  }

  void _refresh() {
    unawaited(widget.notifications?.reschedule());
    unawaited(syncWidgets(widget.user, DateTime.now()));
    unawaited(configureDhikrPopup(widget.user.dhikrPopup.encodeForAndroid()));
  }

  /// A tick or new progress: only the widgets need to hear of it.
  void _onDataChanged() {
    _widgetDebounce?.cancel();
    _widgetDebounce = Timer(const Duration(seconds: 1), () {
      unawaited(syncWidgets(widget.user, DateTime.now()));
      // A tick must take its follow-ups with it; Android sees to that itself.
      if (isIos) unawaited(widget.notifications?.reschedule());
    });
  }

  /// [received] is an app link or a web address that opened the app.
  void _open(String? received) {
    final navigator = widget.navigator.currentState;
    if (received == null || navigator == null) return;
    final link = received.contains('://') ? linkFromWeb(received) : received;
    if (link == null) return;
    unawaited(openLink(navigator, link));
  }

  void _openTapped() {
    final payload = widget.notifications?.tappedPayload.value;
    if (payload == null || widget.navigator.currentState == null) return;
    widget.notifications?.tappedPayload.value = null;
    _open(payload);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.user.refresh();
      _refresh();
    }
  }

  void _onSettingsChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _refresh);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _links.setMethodCallHandler(null);
    widget.notifications?.tappedPayload.removeListener(_openTapped);
    widget.user.settingsRevision.removeListener(_onSettingsChanged);
    widget.user.removeListener(_onDataChanged);
    _widgetDebounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
