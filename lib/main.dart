import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'app/app_scope.dart';
import 'app/device.dart';
import 'app/notification_router.dart';
import 'app/web_link.dart';
import 'app/widget_sync.dart';
import 'core/platform.dart';
import 'data/adhkar_repository.dart';
import 'data/app_settings.dart';
import 'data/content_database.dart';
import 'data/dhikr_popup.dart';
import 'data/official_pages.dart';
import 'data/prayer/location.dart';
import 'data/prayer/places.dart';
import 'data/prayer/prayer_config.dart';
import 'data/quran_repository.dart';
import 'data/rating.dart';
import 'data/reminders/notification_service.dart';
import 'data/user_store.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _registerLicenses();
  runApp(const Bootstrap());
}

void _registerLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Content and data sources',
    ], await rootBundle.loadString('THIRD_PARTY_NOTICES.md'));
    yield LicenseEntryWithLineBreaks([
      'Amiri Quran',
    ], await rootBundle.loadString('assets/fonts/OFL-AmiriQuran.txt'));
    yield LicenseEntryWithLineBreaks([
      'IBM Plex Sans Arabic',
    ], await rootBundle.loadString('assets/fonts/OFL-IBMPlexSansArabic.txt'));
    yield const LicenseEntryWithLineBreaks(
      ['GeoNames'],
      'Place names are from GeoNames (https://www.geonames.org/), licensed '
      'under Creative Commons Attribution 4.0 '
      '(https://creativecommons.org/licenses/by/4.0/).',
    );
  });
}

typedef _OpenedServices = ({
  AppScope Function(Widget) scope,
  UserStore user,
  NotificationService? notifications,
});

Future<_OpenedServices> _openServices() async {
  final manifest = ContentManifest.parse(
    await rootBundle.loadString('assets/content/manifest.json'),
  );
  final directory = await getDatabasesPath();
  final content = await openContentDatabase(
    manifest,
    directory: directory,
    loadAsset: (asset) async {
      final data = await rootBundle.load(asset);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    },
  );
  final user = await UserStore.open('$directory/user.db');
  await _nameSavedPosition(user);
  final pages = await OfficialPages.load(rootBundle);
  final quran = QuranRepository(content);
  final adhkar = AdhkarRepository(content);
  NotificationService? notifications;
  try {
    final service = NotificationService(user: user);
    if (await service.init()) {
      notifications = service;
    }
  } catch (_) {
    // A plugin failure must never stop the app from opening.
  }
  // Once the app is on screen; does nothing until it has been used two days.
  unawaited(
    Future<void>.delayed(
      const Duration(seconds: 4),
      () => maybeAskForRating(user, DateTime.now()),
    ).catchError((Object _) {}),
  );
  return (
    scope: (child) => AppScope(
      quran: quran,
      adhkar: adhkar,
      user: user,
      manifest: manifest,
      pages: pages,
      notifications: notifications,
      child: child,
    ),
    user: user,
    notifications: notifications,
  );
}

/// Versions before the place list saved a GPS position without its name.
Future<void> _nameSavedPosition(UserStore user) async {
  final config = user.prayerConfig;
  final place = config.place;
  if (place.name != kUnnamedPlace) return;
  final name = await nearestPlaceName(place.latitude, place.longitude);
  if (name == null) return;
  await user.setPrayerConfig(
    config.copyWith(
      place: PrayerPlace(
        name: name,
        latitude: place.latitude,
        longitude: place.longitude,
      ),
    ),
  );
}

/// Opens local data before showing the app. A failure is shown, never
/// silently replaced by an empty in-memory store.
class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  final _navigator = GlobalKey<NavigatorState>();

  late Future<_OpenedServices> _services = _openServices();

  @override
  Widget build(BuildContext context) => FutureBuilder<_OpenedServices>(
    future: _services,
    builder: (context, snapshot) {
      if (snapshot.data case final services?) {
        return _Companions(
          navigator: _navigator,
          user: services.user,
          notifications: services.notifications,
          child: WanasApp(scope: services.scope, navigatorKey: _navigator),
        );
      }
      final error = snapshot.connectionState == ConnectionState.done
          ? snapshot.error
          : null;
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: error == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            error is ContentException
                                ? error.message
                                : 'تعذّر فتح البيانات المحلية. لم يُحذف أي شيء.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () =>
                                setState(() => _services = _openServices()),
                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      );
    },
  );
}

/// Keeps what lives outside the app in step with it: scheduled notifications
/// and home screen widgets. Also opens the links those send back.
class _Companions extends StatefulWidget {
  const _Companions({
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
  State<_Companions> createState() => _CompanionsState();
}

class _CompanionsState extends State<_Companions> with WidgetsBindingObserver {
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
