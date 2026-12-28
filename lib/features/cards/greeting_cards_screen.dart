/// Greeting cards for the feasts and family news, with the sender's words,
/// sent as pictures.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../theme/app_theme.dart';
import '../share/ayah_card.dart';
import '../share/share_image.dart';
import 'card_art.dart';
import 'greetings.dart';
import '../../app/app_scope.dart';
import '../support/store_gateway.dart';
import 'signature_pass.dart';

/// Longest name and wish a card takes.
const int _nameLength = 30;
const int _wishLength = 90;

class GreetingCardsScreen extends StatefulWidget {
  const GreetingCardsScreen({
    super.key,
    this.store = const InAppStoreGateway(),
  });

  /// Where the signature is paid for, replaced by a fake in tests.
  final StoreGateway store;

  @override
  State<GreetingCardsScreen> createState() => _GreetingCardsScreenState();
}

class _GreetingCardsScreenState extends State<GreetingCardsScreen> {
  String? _occasion;

  @override
  Widget build(BuildContext context) {
    final cards = _occasion == null
        ? kGreetings
        : kGreetings.where((g) => g.name == _occasion).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('كروت التهنئة')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Row(
              spacing: 8,
              children: [
                for (final name in <String?>{
                  null,
                  ...kGreetings.map((g) => g.name),
                })
                  ChoiceChip(
                    label: Text(name ?? 'الكل'),
                    selected: _occasion == name,
                    onSelected: (selected) =>
                        setState(() => _occasion = selected ? name : null),
                  ),
              ],
            ),
          ),
          Expanded(
            child: GridView.builder(
              key: ValueKey(_occasion),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 4 / 5,
              ),
              itemCount: cards.length,
              itemBuilder: (context, index) {
                final greeting = cards[index];
                final radius = BorderRadius.circular(AppRadii.card);
                return Semantics(
                  button: true,
                  label: 'كارت ${greeting.name}، ${greeting.title}',
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _CardEditor(
                          greeting: greeting,
                          store: widget.store,
                        ),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: radius,
                      // A ready picture: drawing every card live stutters.
                      child: Image.asset(
                        thumbnailOf(greeting),
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class GreetingCard extends StatelessWidget {
  const GreetingCard({
    super.key,
    required this.greeting,
    this.to = '',
    this.from = '',
    this.wish,
    this.rule = true,
    this.signature = true,
  });

  final Greeting greeting;
  final String to;
  final String from;

  /// The sender's own line, in place of the occasion's. Empty leaves it out.
  final String? wish;

  /// The line under the title, and the app's name at the foot.
  final bool rule;
  final bool signature;

  @override
  Widget build(BuildContext context) {
    final art = greeting.art;
    final layout = art.layout;
    final foil = layout == CardLayout.foil;
    final poster = layout == CardLayout.poster;
    final centered = layout.right == null;
    final accent = foil ? BrandPalette.amber : art.ink;
    final align = centered ? Alignment.center : Alignment.centerRight;

    // Each line has its own printing area. Fit unusually wide names as a
    // whole, including the prefix, without displacing any other line.
    Widget name(String label, double y, {bool sender = false}) {
      final color = sender ? art.ink : accent;
      final rule = Container(
        width: 14,
        height: .7,
        color: color.withValues(alpha: .5),
      );
      return Positioned(
        top: y - 11,
        height: 22,
        left: sender && poster ? 120 : (360 - layout.width) / 2,
        right: centered ? (360 - layout.width) / 2 : 360 - layout.right!,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: align,
          child: Row(
            spacing: 8,
            children: [
              if (centered && sender) rule,
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: kUiFont,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                  color: color.withValues(alpha: foil && !sender ? .85 : .7),
                ),
              ),
              if (centered && sender) rule,
            ],
          ),
        ),
      );
    }

    final words = wish ?? greeting.wish;
    return MediaQuery.withNoTextScaling(
      // The picture's own text style: never an underline from around it.
      child: DefaultTextStyle(
        style: const TextStyle(decoration: TextDecoration.none),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SizedBox(
            width: kShareCardWidth,
            height: kShareCardWidth * 1.25,
            child: CustomPaint(
              painter: CardPainter(art, greeting.title, rule: rule),
              child: Stack(
                children: [
                  if (to.isNotEmpty) name('إلى $to', layout.to),
                  Positioned(
                    top: layout.wish,
                    right: centered
                        ? (360 - layout.width) / 2
                        : 360 - layout.right!,
                    width: layout.width,
                    height: layout == CardLayout.mihrab ? 36 : 42,
                    child: FittedBox(
                      alignment: Alignment.topCenter,
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: layout.width,
                        child: Text(
                          words,
                          semanticsLabel: '${greeting.title}، $words',
                          textAlign: centered
                              ? TextAlign.center
                              : TextAlign.right,
                          style: TextStyle(
                            fontFamily: kUiFont,
                            fontSize:
                                layout == CardLayout.mihrab ||
                                    layout == CardLayout.paper
                                ? 13.5
                                : 14,
                            height: 1.5,
                            fontWeight: FontWeight.w400,
                            color: art.ink.withValues(alpha: .88),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (from.isNotEmpty)
                    name('من $from', layout.from, sender: true),
                  if (signature)
                    Positioned(
                      top: layout.mark - 8,
                      height: 16,
                      left: poster ? 32 : 0,
                      right: poster ? 250 : 360 - (layout.right ?? 360),
                      child: FittedBox(
                        alignment: poster ? Alignment.centerLeft : align,
                        child: Opacity(
                          opacity: .52,
                          child: CardSignature(color: accent),
                        ),
                      ),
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

class _CardEditor extends StatefulWidget {
  const _CardEditor({required this.greeting, required this.store});

  final Greeting greeting;
  final StoreGateway store;

  @override
  State<_CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends State<_CardEditor> {
  late Greeting _greeting = widget.greeting;
  final _to = TextEditingController();
  final _from = TextEditingController();
  late final _wish = TextEditingController(text: widget.greeting.wish);
  bool _rule = true;
  bool _signature = true;
  SignaturePass? _pass;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pass != null) return;
    _pass = SignaturePass(AppScope.of(context).user, store: widget.store)
      ..addListener(_refresh)
      ..start();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  /// What a one-card purchase is spent on.
  String get _key => [
    _greeting.name,
    _greeting.title,
    _to.text.trim(),
    _from.text.trim(),
    _wish.text.trim(),
    _rule,
  ].join('|');

  Future<void> _setSignature(bool on) async {
    if (!on && !_pass!.covers(_key)) {
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => _PassSheet(pass: _pass!, cardKey: _key),
      );
      if (!mounted || !_pass!.covers(_key)) return;
    }
    setState(() => _signature = on);
  }

  @override
  void dispose() {
    _pass?.dispose();
    _to.dispose();
    _from.dispose();
    _wish.dispose();
    super.dispose();
  }

  /// Another design for the same occasion. A wish the sender changed stays.
  void _choose(Greeting greeting) {
    setState(() {
      if (_wish.text == _greeting.wish) _wish.text = greeting.wish;
      _greeting = greeting;
    });
  }

  @override
  Widget build(BuildContext context) {
    final designs = [
      for (final g in kGreetings)
        if (g.name == _greeting.name) g,
    ];
    final scheme = Theme.of(context).colorScheme;
    Widget field(
      String label,
      TextEditingController controller, {
      int length = _nameLength,
      int lines = 1,
    }) => TextField(
      controller: controller,
      maxLength: length,
      minLines: 1,
      maxLines: lines,
      decoration: InputDecoration(labelText: label, counterText: ''),
      onChanged: (_) => setState(() {}),
    );

    // Without a pass the signature stays, whatever was chosen before.
    final signed = _signature || !_pass!.covers(_key);

    return ShareImagePreview(
      title: _greeting.name,
      fileName: 'wanas-card.png',
      onShared: () async {
        if (!signed) await _pass!.spend(_key);
      },
      cards: [
        GreetingCard(
          greeting: _greeting,
          to: _to.text.trim(),
          from: _from.text.trim(),
          wish: _wish.text.trim(),
          rule: _rule,
          signature: signed,
        ),
      ],
      controls: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (designs.length > 1) ...[
            SizedBox(
              height: 92,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final (i, design) in designs.indexed)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 10),
                      child: Semantics(
                        button: true,
                        selected: design == _greeting,
                        label: 'تصميم ${arabicDigits(i + 1)}',
                        child: GestureDetector(
                          onTap: () => _choose(design),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                width: 2,
                                color: design == _greeting
                                    ? scheme.primary
                                    : Colors.transparent,
                              ),
                            ),
                            child: AspectRatio(
                              aspectRatio: 4 / 5,
                              child: Image.asset(
                                thumbnailOf(design),
                                fit: BoxFit.cover,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          field('نص التهنئة', _wish, length: _wishLength, lines: 2),
          field('إلى (اختياري)', _to),
          field('من (اختياري)', _from),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('الفاصل'),
                selected: _rule,
                onSelected: (on) => setState(() => _rule = on),
              ),
              FilterChip(
                label: const Text('توقيع ونس المسلم'),
                selected: signed,
                onSelected: _setSignature,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The two ways to send cards without the signature.
class _PassSheet extends StatefulWidget {
  const _PassSheet({required this.pass, required this.cardKey});

  final SignaturePass pass;
  final String cardKey;

  @override
  State<_PassSheet> createState() => _PassSheetState();
}

class _PassSheetState extends State<_PassSheet> {
  @override
  void initState() {
    super.initState();
    widget.pass.addListener(_closeWhenPaid);
  }

  @override
  void dispose() {
    widget.pass.removeListener(_closeWhenPaid);
    super.dispose();
  }

  void _closeWhenPaid() {
    if (mounted && widget.pass.covers(widget.cardKey)) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    return ListenableBuilder(
      listenable: widget.pass,
      builder: (context, _) {
        final card = widget.pass.products[kCardPassId];
        final month = widget.pass.products[kMonthPassId];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Text(
                  'إزالة توقيع «ونس المسلم»',
                  style: theme.textTheme.titleMedium,
                ),
                FilledButton(
                  onPressed: card == null
                      ? null
                      : () => widget.pass.buy(kCardPassId),
                  child: Text('لهذا الكارت · ${card?.price ?? '٥ ج.م'}'),
                ),
                OutlinedButton(
                  onPressed: month == null
                      ? null
                      : () => widget.pass.buy(kMonthPassId),
                  child: Text('كل الكروت · ${month?.price ?? '٣٠ ج.م'} شهريًا'),
                ),
                if (widget.pass.products.isEmpty)
                  Text('الشراء متاح في نسخة Google Play.', style: muted),
                if (widget.pass.message case final message?)
                  Text(message, style: theme.textTheme.bodyMedium),
                Text(
                  'الدفع عبر Google Play. الاشتراك يتجدد كل شهر بنفس السعر '
                  'حتى تلغيه من «الاشتراكات» في Google Play.',
                  style: muted,
                ),
                TextButton(
                  onPressed: widget.pass.restore,
                  child: const Text('استعادة مشترياتي'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
