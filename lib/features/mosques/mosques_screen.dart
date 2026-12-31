/// The mosques around the user, nearest first, each opening in Google Maps.
library;

import 'package:geolocator/geolocator.dart' show LocationAccuracy;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/device.dart';
import '../../core/dates.dart';
import '../../core/nearby.dart';
import '../../core/platform.dart';
import '../../data/mosques.dart';
import '../../data/prayer/location.dart';
import '../../theme/app_theme.dart';
import '../../widgets/async_states.dart';

/// Opens the list inside the app when the build has a Places key, and the maps
/// app otherwise.
Future<void> openMosques(BuildContext context) async {
  final access = isIos ? null : await placesAccess();
  if (!context.mounted) return;
  if (access == null) return openNearbyMosques(context);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MosquesScreen(
        search: () async {
          final at = await currentPosition(LocationAccuracy.high);
          return nearbyMosques(at.latitude, at.longitude, access);
        },
      ),
    ),
  );
}

/// `٣٥٠ م` or `١٫٢ كم`.
String formatDistance(double meters) => meters < 1000
    ? '${arabicDigits((meters / 10).round() * 10)} م'
    : '${arabicDigits((meters / 1000).toStringAsFixed(1)).replaceAll('.', '٫')}'
          ' كم';

class MosquesScreen extends StatefulWidget {
  const MosquesScreen({super.key, required this.search});

  /// Finds the user and the mosques around them.
  final Future<List<Mosque>> Function() search;

  @override
  State<MosquesScreen> createState() => _MosquesScreenState();
}

class _MosquesScreenState extends State<MosquesScreen> {
  late Future<List<Mosque>> _found = widget.search();

  void _again() {
    setState(() {
      _found = widget.search();
    });
  }

  Future<void> _open(Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      // No app answers the address.
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('لا يوجد تطبيق خرائط على الهاتف.')),
      );
    }
  }

  void _show(Mosque mosque) {
    final place = '${mosque.latitude},${mosque.longitude}';
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text(mosque.name, style: Theme.of(context).textTheme.titleLarge),
              if (mosque.address.isNotEmpty) Text(mosque.address),
              Text('على بعد ${formatDistance(mosque.meters)}'),
              FilledButton.icon(
                onPressed: () => _open(
                  Uri.https('www.google.com', '/maps/dir/', {
                    'api': '1',
                    'destination': place,
                    'destination_place_id': mosque.id,
                    'travelmode': 'walking',
                  }),
                ),
                icon: const Icon(Icons.directions_walk_rounded),
                label: const Text('الاتجاهات'),
              ),
              OutlinedButton.icon(
                onPressed: () => _open(
                  Uri.https('www.google.com', '/maps/search/', {
                    'api': '1',
                    'query': place,
                    'query_place_id': mosque.id,
                  }),
                ),
                icon: const Icon(Icons.map_outlined),
                label: const Text('بياناته على خرائط Google'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('المساجد القريبة'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _again,
          ),
        ],
      ),
      body: FutureBuilder<List<Mosque>>(
        future: _found,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingState();
          }
          if (snapshot.error case final error?) {
            final settings = error is PrayerLocationException
                ? error.openSettings
                : null;
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    Text('$error', textAlign: TextAlign.center),
                    if (settings != null)
                      FilledButton(
                        onPressed: settings,
                        child: const Text('فتح الإعدادات'),
                      ),
                    OutlinedButton(
                      onPressed: _again,
                      child: const Text('حاول مرة أخرى'),
                    ),
                    // Also the way out when the day's searches are used up.
                    TextButton(
                      onPressed: () => openNearbyMosques(context),
                      child: const Text('افتح خرائط Google'),
                    ),
                  ],
                ),
              ),
            );
          }
          final mosques = snapshot.data!;
          if (mosques.isEmpty) {
            return const Center(child: Text('لم نجد مساجد قريبة.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: mosques.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              // Google asks for its name under its results.
              if (index == mosques.length) {
                return Text(
                  'النتائج من Google Maps',
                  textAlign: TextAlign.center,
                  style: muted,
                );
              }
              final mosque = mosques[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.mosque_outlined),
                  title: Text(mosque.name),
                  subtitle: mosque.address.isEmpty
                      ? null
                      : Text(
                          mosque.address,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                  trailing: Text(
                    formatDistance(mosque.meters),
                    style: theme.textTheme.labelLarge,
                  ),
                  onTap: () => _show(mosque),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
