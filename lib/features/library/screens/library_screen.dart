import 'package:material_ui/material_ui.dart';
import '../../../app/app_scope.dart';
import '../../../data/companion.dart';
import '../../../widgets/section_ui.dart';
import '../../home/destinations.dart';
import '../../tahara/tahara_screen.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    final theme = Theme.of(context);
    Widget item(String key, String subtitle) {
      final destination = kAppDestinations.firstWhere(
        (item) => item.title == key,
      );
      return SectionTile(
        title: key,
        subtitle: subtitle,
        icon: destination.icon,
        warm: destination.warmAccent,
        row: true,
        onTap: () => destination.open(context),
      );
    }

    final nawawi = kAppDestinations.firstWhere(
      (item) => item.title == 'الأربعون النووية',
    );
    return Scaffold(
      appBar: AppBar(title: const Text('المكتبة الإسلامية')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: user,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              const Text('العلم الشرعي والأدعية والبطاقات'),
              const SectionHeading('مختارات المكتبة'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        nawawi.icon,
                        size: 32,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(nawawi.title, style: theme.textTheme.titleLarge),
                      const SizedBox(height: 6),
                      const Text('أحاديث نبوية شريفة مع الشرح والتخريج'),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => nawawi.open(context),
                        child: const Text('تصفح الأحاديث'),
                      ),
                    ],
                  ),
                ),
              ),
              const SectionHeading('الأقسام الرئيسية'),
              item('أسماء الله الحسنى', 'الأسماء والمعاني'),
              const SizedBox(height: 8),
              if (user.gender != null) ...[
                SectionTile(
                  title: 'الطهارة',
                  subtitle: 'أحكام الطهارة',
                  icon: Icons.water_drop_outlined,
                  row: true,
                  onTap: () => openTahara(context),
                ),
                const SizedBox(height: 8),
              ],
              item('التهاني', 'بطاقات إسلامية جاهزة للمشاركة'),
              const SizedBox(height: 8),
              const SectionHeading('قريباً في المكتبة'),
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text('السيرة النبوية')),
                  Chip(label: Text('فقه العبادات')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
