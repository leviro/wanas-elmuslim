import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/platform.dart';
import '../../theme/app_theme.dart';
import 'store_gateway.dart';

/// Tips, a GitHub contribution card and a rating row.
String get _store => isIos ? 'App Store' : 'Google Play';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key, this.store = const InAppStoreGateway()});

  /// The store behind the screen, replaced by a fake in tests.
  final StoreGateway store;

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  /// The tips offered, with the amount shown when the store cannot name a
  /// price (sideloaded build, products not created yet).
  static const _tips = <({String id, String fallback})>[
    (id: 'tip_1', fallback: r'$1'),
    (id: 'tip_2', fallback: r'$2'),
    (id: 'tip_5', fallback: r'$5'),
    (id: 'tip_10', fallback: r'$10'),
    (id: 'tip_50', fallback: r'$50'),
    (id: 'tip_100', fallback: r'$100'),
  ];

  static const _githubUrl = 'https://github.com/leviro/wanas-elmuslim';

  static const _buyFailed = 'تعذّر بدء عملية الدفع.';

  StreamSubscription<List<PurchaseDetails>>? _updates;
  final Map<String, ProductDetails> _products = {};

  /// True once the store has been asked, so nothing flashes as available
  /// before the answer arrives.
  var _checked = false;
  String? _status;
  String? _ratingNote;
  var _githubFailed = false;

  @override
  void initState() {
    super.initState();
    _updates = widget.store.purchaseStream.listen(_onUpdates);
    _loadProducts();
  }

  @override
  void dispose() {
    _updates?.cancel();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    var reachable = false;
    try {
      reachable = await widget.store.isAvailable();
    } catch (_) {
      reachable = false;
    }
    if (reachable) {
      try {
        final response = await widget.store.queryProductDetails({
          for (final tip in _tips) tip.id,
        });
        if (mounted) {
          setState(() {
            _products.addAll({
              for (final product in response.productDetails)
                product.id: product,
            });
          });
        }
      } catch (_) {
        // Reported as an unavailable store below.
      }
    }
    if (mounted) setState(() => _checked = true);
  }

  Future<void> _buy(String productId) async {
    final product = _products[productId];
    if (product == null) return;
    try {
      final sent = await widget.store.buy(product);
      if (!sent && mounted) setState(() => _status = _buyFailed);
    } catch (_) {
      if (mounted) setState(() => _status = _buyFailed);
    }
  }

  void _onUpdates(List<PurchaseDetails> purchases) {
    if (!mounted) return;
    for (final purchase in purchases) {
      // The card passes are bought, and finished, from the greeting cards.
      if (!purchase.productID.startsWith('tip_')) continue;
      switch (purchase.status) {
        case PurchaseStatus.pending:
          _status = 'جارٍ إتمام عملية الدفع…';
        case PurchaseStatus.purchased:
          _status = 'شكرًا لك! تم دعم التطبيق.';
        case PurchaseStatus.error:
          _status = 'تعذّر إتمام عملية الدفع. حاول مرة أخرى.';
        case PurchaseStatus.canceled:
        case PurchaseStatus.restored:
          break; // Nothing worth saying.
      }
      if (purchase.pendingCompletePurchase) _complete(purchase);
    }
    setState(() {});
  }

  Future<void> _complete(PurchaseDetails purchase) async {
    try {
      await widget.store.complete(purchase);
    } catch (_) {
      // The store will hand the transaction back on the next launch.
    }
  }

  Future<void> _openGitHub() async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(_githubUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    if (!opened) setState(() => _githubFailed = true);
  }

  Future<void> _rate() async {
    var shown = false;
    try {
      if (await InAppReview.instance.isAvailable()) {
        await InAppReview.instance.requestReview();
        shown = true;
      }
    } catch (_) {
      shown = false;
    }
    if (!mounted) return;
    if (!shown) {
      setState(() {
        _ratingNote = 'سيُفتح طلب التقييم بعد توفّر التطبيق على $_store.';
      });
    }
  }

  Widget _tips3(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 2 : 3;
      final width = (box.maxWidth - 10 * (columns - 1)) / columns;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final tip in _tips)
            SizedBox(
              width: width,
              child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(64),
                ),
                onPressed: _products.containsKey(tip.id)
                    ? () => _buy(tip.id)
                    : null,
                child: Text(
                  _products[tip.id]?.price ?? tip.fallback,
                  textDirection: TextDirection.ltr,
                ),
              ),
            ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final storeMissing = _checked && _products.length < _tips.length;

    return Scaffold(
      appBar: AppBar(title: const Text('ادعم التطبيق')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'شكرًا لاستخدامك ونس المسلم.',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'إن كان التطبيق قد نفعك فيسرّنا دعمه لاستمرار التطوير.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'الدعم عبر $_store',
              icon: Icons.favorite_outline,
            ),
            const SizedBox(height: 12),
            _tips3(context),
            if (storeMissing)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'الدعم عبر $_store غير متاح في هذه النسخة بعد',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (_status != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _status!,
                  key: const Key('support_status'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                leading: const Icon(Icons.mic_none_rounded),
                title: const Text('تبرّع بصوتك'),
                subtitle: const Text(
                  'للأذان والأذكار، داخل التطبيق فقط وبإقرار منك.',
                ),
                trailing: const Icon(Icons.open_in_new_outlined),
                onTap: () => launchUrl(
                  Uri.parse('https://wanas-elmuslim.com/voice'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const SectionHeader(title: 'المساهمة على GitHub', icon: Icons.code),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.code_outlined),
                    title: const Text('فتح مستودع التطبيق'),
                    subtitle: const Text(
                      'نرحّب بأي مساهمة في الكود أو المحتوى.',
                    ),
                    trailing: const Icon(Icons.open_in_new_outlined),
                    onTap: _openGitHub,
                  ),
                  if (_githubFailed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: SelectableText(
                        _githubUrl,
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.star_outline),
                    title: const Text('قيّم التطبيق'),
                    subtitle: const Text(
                      'تقييمك يساعد على وصول التطبيق لمزيد من الناس.',
                    ),
                    onTap: _rate,
                  ),
                  if (_ratingNote != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Text(
                        _ratingNote!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
