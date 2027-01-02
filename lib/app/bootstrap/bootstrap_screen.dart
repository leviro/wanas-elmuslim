import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/content_database.dart';
import 'package:wanasmuslim/data/user_store.dart';
import 'package:wanasmuslim/theme/app_theme.dart';

class BootstrapScreen extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;

  const BootstrapScreen({
    super.key,
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    final incompatibleVersion = error is UnsupportedDatabaseVersionException;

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
                        Text(switch (error) {
                          UnsupportedDatabaseVersionException() =>
                            error.toString(),
                          ContentException() => error.message,
                          _ => 'تعذّر فتح البيانات المحلية. لم يُحذف أي شيء.',
                        }, textAlign: TextAlign.center),
                        if (!incompatibleVersion) ...[
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: onRetry,
                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
