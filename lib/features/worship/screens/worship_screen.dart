import 'package:material_ui/material_ui.dart';
import '../../../widgets/section_ui.dart';
import '../../home/destinations.dart';
import '../../home/prayer_follow_up_card.dart';
import '../../checklist/checklist_card.dart';
import '../../notifications/notifications_screen.dart';

class WorshipScreen extends StatelessWidget {
  const WorshipScreen({super.key});
  @override
  Widget build(BuildContext context) {
    Widget destination(String key, String title, String subtitle) {
      final item = kAppDestinations.firstWhere((item) => item.title == key);
      return SectionTile(
        title: title,
        subtitle: subtitle,
        icon: item.icon,
        warm: item.warmAccent,
        onTap: () => item.open(context),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('العبادات'),
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => openSection(context, const NotificationsScreen()),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            const Text('أدوات العبادة والمتابعة'),
            const SectionHeading('الصلاة'),
            SectionGrid(
              children: [
                destination('المواقيت', 'مواقيت الصلاة', 'المواقيت والأذان'),
                destination('القبلة', 'اتجاه القبلة', 'حدد اتجاه الصلاة'),
                destination('المساجد', 'المساجد القريبة', 'ابحث عن مسجد'),
                SectionTile(
                  title: 'متابعة الصلاة',
                  subtitle: 'سجل صلوات اليوم',
                  icon: Icons.check_circle_outline,
                  warm: true,
                  onTap: () =>
                      openSection(context, const _PrayerFollowUpScreen()),
                ),
              ],
            ),
            const SectionHeading('الذكر'),
            SectionGrid(
              children: [
                destination('الأذكار', 'الأذكار', 'الصباح والمساء'),
                destination('السبحة', 'السبحة الإلكترونية', 'التسبيح والذكر'),
              ],
            ),
            const SectionHeading('المتابعة والتنظيم'),
            SectionGrid(
              children: [
                SectionTile(
                  title: 'مهام اليوم',
                  subtitle: 'تابع إنجاز مهامك',
                  icon: Icons.task_alt_rounded,
                  warm: true,
                  onTap: () => openSection(context, const _TodayTasksScreen()),
                ),
                destination('الصيام', 'متابعة الصيام', 'صيام التطوع'),
                destination('التقويم', 'التقويم الهجري', 'الأيام والمناسبات'),
                destination('الأذان', 'التذكيرات', 'الأوراد والأذان'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PrayerFollowUpScreen extends StatelessWidget {
  const _PrayerFollowUpScreen();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('متابعة الصلاة')),
    body: const SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: PrayerFollowUpCard(),
      ),
    ),
  );
}

class _TodayTasksScreen extends StatelessWidget {
  const _TodayTasksScreen();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مهام اليوم')),
    body: const SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: ChecklistCard(preview: 20),
      ),
    ),
  );
}
