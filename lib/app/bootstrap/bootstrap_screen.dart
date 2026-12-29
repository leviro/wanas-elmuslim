import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/content_database.dart';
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
                          onPressed: onRetry,

                          child: const Text('إعادة المحاولة'),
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
