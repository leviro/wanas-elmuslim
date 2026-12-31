/// Notification centre: the reminders still to come and the ones that have
/// already arrived, grouped by the day they landed.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/notification_router.dart';
import '../../data/reminders/notification_service.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';
import '../prayer/prayer_format.dart';
import '../reminders/reminders_screen.dart';
import '../../widgets/async_states.dart';

/// Entries the upcoming section shows before it offers an expander.
const int _upcomingPreview = 3;

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  /// The read marker as this visit found it, so the dots survive the
  /// mark-as-seen that runs right after it.
  DateTime _seenAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool _markedSeen = false;
  bool _checkedPermission = false;
  bool _permissionMissing = false;
  bool _showAllUpcoming = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_markedSeen) {
      _markedSeen = true;
      final AppScope scope = AppScope.of(context);
      _seenAt = scope.user.notificationsSeenAt;
      // After the frame: marking seen notifies listeners, and the rebuild it
      // causes must not land inside this element's build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(scope.user.markNotificationsSeen(scope.clock()));
      });
    }
    if (!_checkedPermission) {
      _checkedPermission = true;
      unawaited(_refreshPermission());
    }
  }

  Future<void> _refreshPermission() async {
    final NotificationService? service = AppScope.of(context).notifications;
    if (service == null) return;
    final bool enabled = await service.hasNotificationPermission();
    if (!mounted) return;
    setState(() => _permissionMissing = !enabled);
  }

  Future<void> _requestPermission() async {
    final NotificationService? service = AppScope.of(context).notifications;
    if (service == null) return;
    final bool granted = await service.requestPermissions();
    if (!mounted) return;
    setState(() => _permissionMissing = !granted);
  }

  void _openSettings() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const RemindersScreen()));
  }

  Future<_CenterData> _load(AppScope scope) async {
    final DateTime now = scope.clock();
    return _CenterData(
      upcoming: await scope.user.upcomingNotifications(now),
      delivered: await scope.user.deliveredNotifications(now),
    );
  }

  /// One heading and one row per entry, with the day heading only where the
  /// day changes; the list arrives newest first.
  List<Widget> _deliveredChildren(
    List<LoggedNotification> delivered,
    DateTime now,
  ) {
    final List<Widget> children = <Widget>[];
    DateTime? day;
    for (final LoggedNotification entry in delivered) {
      final DateTime entryDay = DateTime(
        entry.at.year,
        entry.at.month,
        entry.at.day,
      );
      if (entryDay == day) {
        children.add(const SizedBox(height: 8));
      } else {
        if (children.isNotEmpty) children.add(const SizedBox(height: 14));
        day = entryDay;
        children.add(_DayHeader(label: _dayLabel(entryDay, now)));
        children.add(const SizedBox(height: 6));
      }
      children.add(
        _NotificationRow(
          entry: entry,
          unread: entry.at.isAfter(_seenAt),
          onTap: () => openLink(Navigator.of(context), entry.payload),
        ),
      );
    }
    return children;
  }

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    final DateTime now = scope.clock();

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإشعارات'),
        actions: [
          IconButton(
            tooltip: 'إعدادات التنبيهات',
            onPressed: _openSettings,
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (BuildContext context, _) => FutureBuilder<_CenterData>(
          future: _load(scope),
          builder: (BuildContext context, AsyncSnapshot<_CenterData> snapshot) {
            if (snapshot.hasError &&
                snapshot.connectionState == ConnectionState.done) {
              return const ErrorState(message: 'تعذّر تحميل الإشعارات.');
            }

            final _CenterData? data = snapshot.data;

            if (data == null) {
              return const LoadingState();
            }
            final bool empty = data.upcoming.isEmpty && data.delivered.isEmpty;
            final List<LoggedNotification> shown = _showAllUpcoming
                ? data.upcoming
                : data.upcoming.take(_upcomingPreview).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                if (_permissionMissing) ...[
                  _PermissionBanner(onEnable: _requestPermission),
                  const SizedBox(height: 12),
                ],
                if (empty)
                  _EmptyState(onOpenSettings: _openSettings)
                else ...[
                  if (data.upcoming.isNotEmpty) ...[
                    SectionHeader(
                      title: 'القادمة',
                      icon: Icons.upcoming_rounded,
                      action: data.upcoming.length > _upcomingPreview
                          ? TextButton(
                              onPressed: () => setState(
                                () => _showAllUpcoming = !_showAllUpcoming,
                              ),
                              child: Text(
                                _showAllUpcoming ? 'عرض أقل' : 'عرض الكل',
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 6),
                    for (int i = 0; i < shown.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _NotificationRow(
                        entry: shown[i],
                        unread: false,
                        // The next day is inside the 24 hours shown here.
                        tomorrow: !DateUtils.isSameDay(shown[i].at, now),
                        onTap: () =>
                            openLink(Navigator.of(context), shown[i].payload),
                      ),
                    ],
                    const SizedBox(height: 20),
                  ],
                  if (data.delivered.isNotEmpty) ...[
                    const SectionHeader(
                      title: 'السابقة',
                      icon: Icons.history_rounded,
                    ),
                    const SizedBox(height: 6),
                    ..._deliveredChildren(data.delivered, now),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CenterData {
  const _CenterData({required this.upcoming, required this.delivered});

  final List<LoggedNotification> upcoming;
  final List<LoggedNotification> delivered;
}

String _dayLabel(DateTime day, DateTime now) {
  final DateTime today = DateTime(now.year, now.month, now.day);
  if (day == today) return 'اليوم';
  if (day == DateTime(today.year, today.month, today.day - 1)) return 'أمس';
  return formatArabicDate(day);
}

IconData _iconForPayload(String payload) => switch (payload.split(':').first) {
  'prayer' => Icons.schedule_rounded,
  'adhkar' => Icons.auto_awesome_outlined,
  'wird' => Icons.track_changes_rounded,
  _ => Icons.notifications_none_rounded,
};

/// One dense row: what it is about, one line of body, its time, and a dot
/// when this visit is the first to see it.
class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.entry,
    required this.unread,
    required this.onTap,
    this.tomorrow = false,
  });

  final LoggedNotification entry;
  final bool unread;
  final bool tomorrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme text = theme.textTheme;
    final AppColors extra = AppColors.of(context);

    return TactilePress(
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.tile),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  IconBadge(
                    icon: _iconForPayload(entry.payload),
                    backgroundColor: scheme.surfaceContainerHigh,
                    foregroundColor: scheme.primary,
                    size: 34,
                    iconSize: 17,
                    radius: 11,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          entry.title,
                          style: text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          entry.body,
                          style: text.bodySmall?.copyWith(color: extra.muted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (tomorrow)
                        Text(
                          'غداً',
                          style: text.labelSmall?.copyWith(color: extra.muted),
                        ),
                      Text(
                        formatPrayerTime(entry.at),
                        style: text.labelMedium?.copyWith(
                          color: extra.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (unread) ...[
                        const SizedBox(height: 4),
                        const UnreadDot(),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marks an entry the centre has not shown yet.
class UnreadDot extends StatelessWidget {
  const UnreadDot({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'إشعار غير مقروء',
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: AppColors.of(context).accent,
        shape: BoxShape.circle,
      ),
    ),
  );
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(color: AppColors.of(context).muted),
    ),
  );
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.onEnable});

  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    return Card(
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.tile),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(
              Icons.notifications_off_outlined,
              size: 20,
              color: scheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'إذن التنبيهات غير مفعّل، فلن تصلك التنبيهات.',
                style: text.bodySmall,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: onEnable,
              child: const Text('تفعيل'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 44),
      child: Column(
        children: [
          IconBadge(
            icon: Icons.notifications_none_rounded,
            backgroundColor: scheme.surfaceContainerHigh,
            foregroundColor: extra.muted,
            size: 56,
            iconSize: 28,
            radius: 18,
          ),
          const SizedBox(height: 16),
          Text(
            'لا توجد إشعارات بعد.',
            style: text.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'ستظهر هنا تنبيهاتك فور وصولها.',
            style: text.bodyMedium?.copyWith(color: extra.muted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: onOpenSettings,
            icon: const Icon(Icons.tune_rounded),
            label: const Text('فتح إعدادات التنبيهات'),
          ),
        ],
      ),
    );
  }
}
