import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../../../app/app_scope.dart';
import '../../../data/app_settings.dart';
import '../../../data/companion.dart';
import '../../../widgets/section_ui.dart';
import '../../profile/profile_screen.dart';
import '../../settings/settings_screen.dart';
import '../../notifications/notifications_screen.dart';
import '../../home/destinations.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    Widget row(
      String title,
      IconData icon,
      VoidCallback tap, [
      String? subtitle,
    ]) => SectionTile(
      title: title,
      icon: icon,
      onTap: tap,
      subtitle: subtitle,
      row: true,
    );
    Widget destination(String title, String label) {
      final item = kAppDestinations.firstWhere((item) => item.title == title);
      return row(label, item.icon, () => item.open(context));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('المزيد')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: user,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              const Text('الحساب والتخصيص ومعلومات التطبيق'),
              const SizedBox(height: 16),
              row(
                'الملف الشخصي',
                Icons.account_circle_outlined,
                () => openSection(context, const ProfileScreen()),
                user.name.isEmpty ? 'أضف بياناتك الشخصية' : user.name,
              ),
              const SectionHeading('التفضيلات والإعدادات'),
              row(
                'الإعدادات',
                Icons.settings_outlined,
                () => openSection(context, const SettingsScreen()),
              ),
              const SizedBox(height: 8),
              row(
                'المظهر',
                Icons.palette_outlined,
                () => showModalBottomSheet<void>(
                  context: context,
                  builder: (context) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final mode in ThemeMode.values)
                          ListTile(
                            title: Text(switch (mode) {
                              ThemeMode.system => 'النظام',
                              ThemeMode.light => 'النهاري',
                              ThemeMode.dark => 'الليلي',
                            }),
                            trailing: user.themeMode == mode
                                ? const Icon(Icons.check)
                                : null,
                            onTap: () {
                              user.setThemeMode(mode);
                              Navigator.pop(context);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                switch (user.themeMode) {
                  ThemeMode.system => 'حسب النظام',
                  ThemeMode.light => 'النهاري',
                  ThemeMode.dark => 'الليلي',
                },
              ),
              const SizedBox(height: 8),
              row(
                'الإشعارات',
                Icons.notifications_none_rounded,
                () => openSection(context, const NotificationsScreen()),
              ),
              const SectionHeading('المجتمع والتطبيق'),
              destination('إنجازاتي', 'إنجازاتي'),
              const SizedBox(height: 8),
              destination('ادعمنا', 'طرق الخير'),
              const SizedBox(height: 8),
              row('مشاركة التطبيق', Icons.share_outlined, () {
                SharePlus.instance.share(
                  ShareParams(text: 'ونس المسلم — https://wanas-elmuslim.com'),
                );
              }),
              const SizedBox(height: 8),
              row(
                'عن التطبيق',
                Icons.info_outline,
                () => showAboutDialog(
                  context: context,
                  applicationName: 'ونس المسلم',
                  children: [const Text('رفيقك في القرآن والعبادة والذكر.')],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
