/// The mushaf reader: one screen page per printed page, right to left.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/device.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/quran_models.dart';
import '../../data/recitations.dart';
import '../../theme/app_theme.dart';
import '../share/ayah_card.dart';
import 'ayah_toolbar.dart';
import 'tafsir_sheet.dart';
import 'mushaf_lines_page.dart';
import 'mushaf_list_page.dart';
import 'mushaf_text.dart';
import 'official_page.dart';
import 'reader_sheets.dart';
import 'recitation_bar.dart';
import 'recitation_sheet.dart';

class MushafScreen extends StatefulWidget {
  const MushafScreen({
    super.key,
    required this.page,
    this.highlight,
    this.recitation,
  });

  /// Page shown first, 1 to [kMushafPageCount].
  final int page;
  final AyahRef? highlight;

  /// Downloaded ayahs to start playing on opening.
  final RecitationRequest? recitation;

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.page - 1,
  );
  final _stageKey = GlobalKey();
  late int _page = widget.page;
  AppScope? _scope;
  bool _barVisible = true;

  /// Page whose reading position was last saved.
  int? _recorded;

  /// Currently selected ayah, initialized from [widget.highlight] with no
  /// toolbar.
  late AyahRef? _selected = widget.highlight;
  bool _toolbarVisible = false;
  AyahAnchor? _anchor;

  /// What is playing, and the ayah being recited now.
  ({RecitationRequest request, List<File> files})? _queue;
  AyahRef? _reciting;

  Set<AyahRef> _bookmarks = const {};
  List<Surah>? _surahs;
  final Map<int, MushafPage> _loaded = {};
  final Set<int> _requested = {};
  final Map<int, PageMeasure> _measures = {};

  @override
  void initState() {
    super.initState();
    keepScreenOn(true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scope != null) return;
    final scope = _scope = AppScope.of(context);
    scope.user.addListener(_loadBookmarks);
    _loadBookmarks();
    scope.quran.surahs().then((surahs) {
      if (mounted) setState(() => _surahs = surahs);
    });
    _settle(_page);
    if (widget.recitation case final request?) _listen(request);
  }

  Future<void> _listen(RecitationRequest request) async {
    final files = await _scope!.recitations.files(
      request.reciter,
      request.ayahs,
    );
    if (mounted) setState(() => _queue = (request: request, files: files));
  }

  /// Marks the recited ayah and turns to its page.
  Future<void> _follow(AyahRef ref) async {
    setState(() => _reciting = ref);
    final page = await _scope!.quran.pageOf(ref);
    if (!mounted || _reciting != ref || page == _page) return;
    if (!_controller.hasClients) return;
    _controller.jumpToPage(page - 1);
    _settle(page);
  }

  void _stopListening({bool failed = false}) {
    setState(() {
      _queue = null;
      _reciting = null;
    });
    if (failed) _say('تعذّر تشغيل التلاوة');
  }

  @override
  void dispose() {
    keepScreenOn(false);
    _scope?.user.removeListener(_loadBookmarks);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadBookmarks() async {
    final saved = await _scope!.user.bookmarks();
    if (mounted) {
      setState(() => _bookmarks = {for (final b in saved) b.ayah});
    }
  }

  /// The chosen view; until one is chosen, the printed pages when the build
  /// has them and the tajweed page otherwise.
  QuranViewMode get _mode =>
      _scope!.user.quranViewChoice ??
      (_scope!.pages.available ? QuranViewMode.madani : QuranViewMode.page);

  /// The page's data, or null while it is being read.
  MushafPage? _pageData(int number) {
    final data = _loaded[number];
    if (data == null && _requested.add(number)) {
      _scope!.quran.page(number).then((page) {
        if (mounted) setState(() => _loaded[number] = page);
      });
    }
    return data;
  }

  static bool _holds(MushafPage page, AyahRef ref) => page.lines.any(
    (line) =>
        line.kind == MushafLineKind.ayah &&
        line.words.any((w) => w.surah == ref.surah && w.ayah == ref.ayah),
  );

  static AyahRef _firstAyah(MushafPage page) {
    final word = page.lines
        .firstWhere((line) => line.kind == MushafLineKind.ayah)
        .words
        .first;
    return AyahRef(word.surah, word.ayah);
  }

  /// Saves the reading position once a page has come to rest.
  Future<void> _settle(int number) async {
    if (number == _recorded) return;
    _recorded = number;
    final AppScope(:quran, :user, :clock) = _scope!;
    final highlight = widget.highlight;
    final page = await quran.page(number);
    final at = highlight != null && _holds(page, highlight)
        ? highlight
        : await quran.firstAyahOn(number);
    await user.recordReading(at, number, clock());
  }

  /// Short, because it covers the last line of the page.
  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );

  void _onAyahTap(AyahRef ref) {
    if (_selected == null) {
      setState(() => _barVisible = !_barVisible);
    } else if (_selected == ref) {
      setState(() {
        _selected = null;
        _toolbarVisible = false;
        _anchor = null;
      });
    } else {
      setState(() {
        _selected = ref;
        _toolbarVisible = false;
        _anchor = null;
      });
    }
  }

  void _onBlankTap() {
    if (_selected != null) {
      setState(() {
        _selected = null;
        _toolbarVisible = false;
        _anchor = null;
      });
    } else {
      setState(() => _barVisible = !_barVisible);
    }
  }

  void _onAyahLongPress(AyahRef ref) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_selected != ref) _anchor = null;
      _selected = ref;
      _toolbarVisible = true;
    });
  }

  void _setAnchor(int pageNumber, QuranViewMode mode, AyahAnchor? anchor) {
    if (pageNumber != _page || mode != _mode || !_toolbarVisible) return;
    if (sameAnchor(_anchor, anchor)) return;
    setState(() => _anchor = anchor);
  }

  Future<void> _toggleBookmark(AyahRef ref) async {
    final added = await _scope!.user.toggleBookmark(ref);
    if (mounted) _say(added ? 'أُضيفت العلامة' : 'أُزيلت العلامة');
  }

  Future<String> _formattedAyah(AyahRef ref) async {
    final text = await _scope!.quran.ayahText(ref);
    final name = _surahs![ref.surah - 1].name;
    final number = arabicDigits(ref.ayah);
    return '$text [$name: $number]';
  }

  void _hideToolbar() {
    if (!mounted) return;
    setState(() {
      _toolbarVisible = false;
      _anchor = null;
    });
  }

  List<AyahToolbarAction> _toolbarActions(AyahRef ref) {
    final bookmarked = _bookmarks.contains(ref);
    return [
      AyahToolbarAction(
        tooltip: bookmarked ? 'إزالة العلامة' : 'إضافة علامة',
        icon: bookmarked ? Icons.bookmark : Icons.bookmark_border_outlined,
        active: bookmarked,
        onPressed: () => _toggleBookmark(ref),
      ),
      AyahToolbarAction(
        tooltip: 'استماع',
        icon: Icons.headphones_outlined,
        onPressed: () async {
          _hideToolbar();
          final request = await showRecitationSheet(context, ref);
          if (request == null || !mounted) return;
          // The mark now follows the reciter.
          setState(() => _selected = null);
          await _listen(request);
        },
      ),
      AyahToolbarAction(
        tooltip: 'التفسير',
        icon: Icons.article_outlined,
        onPressed: () async {
          _hideToolbar();
          await showTafsir(context, ref);
        },
      ),
      AyahToolbarAction(
        tooltip: 'نسخ الآية',
        icon: Icons.copy_outlined,
        onPressed: () async {
          _hideToolbar();
          final formatted = await _formattedAyah(ref);
          await Clipboard.setData(ClipboardData(text: formatted));
          if (mounted) _say('نُسخت الآية');
        },
      ),
      AyahToolbarAction(
        tooltip: 'مشاركة الآية',
        icon: Icons.share_outlined,
        onPressed: () async {
          _hideToolbar();
          final text = await _scope!.quran.ayahText(ref);
          if (!mounted) return;
          await shareAyahImage(
            context,
            text: text,
            surahName: _surahs![ref.surah - 1].name,
            ref: ref,
          );
        },
      ),
    ];
  }

  Future<void> _openOptions() async {
    final action = await showReaderOptionsSheet(
      context,
      user: _scope!.user,
      currentMode: () => _mode,
    );
    if (!mounted) return;
    switch (action) {
      case ReaderSheetAction.goToPage:
        final number = await showPageNumberDialog(context);
        if (number != null && mounted) _controller.jumpToPage(number - 1);
      case ReaderSheetAction.legend:
        await showTajweedLegend(context);
      case null:
        break;
    }
  }

  Widget _buildPage(BuildContext context, int number) {
    final user = _scope!.user;
    final page = _pageData(number);
    final surahs = _surahs;
    Widget child = const SizedBox.expand();
    if (page != null && surahs != null) {
      final marked = number == _page ? _selected ?? _reciting : null;
      final mode = _mode;
      final reportAnchor = number == _page && _toolbarVisible && marked != null;
      final onAnchor = reportAnchor
          ? (AyahAnchor? anchor) => _setAnchor(number, mode, anchor)
          : null;

      if (mode == QuranViewMode.madani) {
        final pages = _scope!.pages;
        child = pages.available
            ? OfficialPage(
                key: const ValueKey(QuranViewMode.madani),
                pages: pages,
                page: page,
                marked: marked,
                onAyahTap: _onAyahTap,
                onAyahLongPress: _onAyahLongPress,
                onBlankTap: _onBlankTap,
                stageKey: _stageKey,
                onAnchor: onAnchor,
              )
            : const Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: MissingPages(),
                ),
              );
      } else if (mode == QuranViewMode.page) {
        child = MushafLinesPage(
          key: const ValueKey(QuranViewMode.page),
          page: page,
          measure: _measures[number] ??= PageMeasure.of(page, surahs),
          surahs: surahs,
          tajweed: user.tajweedEnabled,
          marked: marked,
          onAyahTap: _onAyahTap,
          onAyahLongPress: _onAyahLongPress,
          stageKey: _stageKey,
          onAnchor: onAnchor,
        );
      } else if (_pageData(1) case final opening?) {
        child = MushafListPage(
          key: const ValueKey(QuranViewMode.list),
          page: page,
          surahs: surahs,
          basmala: [
            for (final line in opening.lines)
              for (final word in line.words)
                if (word.ayah == 1 && !word.isAyahEnd) word,
          ],
          tajweed: user.tajweedEnabled,
          fontSize: user.readingFontSize,
          marked: marked,
          reveal: widget.highlight,
          onAyahTap: _onAyahTap,
          onAyahLongPress: _onAyahLongPress,
          stageKey: _stageKey,
          onAnchor: onAnchor,
        );
      }
    }
    return AnimatedSwitcher(
      duration: motionDuration(context),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeOutCubic,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: child,
    );
  }

  Widget _bar(BuildContext context) {
    final page = _pageData(_page);
    final surahs = _surahs;
    final target = page == null
        ? null
        : _selected != null && _holds(page, _selected!)
        ? _selected
        : _firstAyah(page);
    final bookmarked = target != null && _bookmarks.contains(target);
    final text = Theme.of(context).textTheme;
    final number = 'صفحة ${arabicDigits(_page)}';

    return Material(
      color: AppColors.of(context).mushafBar,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'رجوع',
                icon: const Icon(Icons.arrow_back_outlined),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (page != null && surahs != null)
                      _Fitted(
                        'سُورَةُ ${surahs[_firstAyah(page).surah - 1].name}',
                        text.titleMedium,
                      ),
                    _Fitted(
                      page == null
                          ? number
                          : '$number، جزء ${arabicDigits(page.juz)}',
                      text.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: bookmarked ? 'إزالة العلامة' : 'إضافة علامة',
                isSelected: bookmarked,
                icon: const Icon(Icons.bookmark_border_outlined),
                selectedIcon: const Icon(Icons.bookmark),
                onPressed: target == null
                    ? null
                    : () => _toggleBookmark(target),
              ),
              IconButton(
                tooltip: 'المزيد',
                icon: const Icon(Icons.more_vert),
                onPressed: _openOptions,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The bar, sliding away when hidden.
  Widget _topBar(BuildContext context) {
    // Hidden, the bar still keeps the page clear of the status bar.
    final bar = _barVisible
        ? _bar(context)
        : SizedBox(
            width: double.infinity,
            height: MediaQuery.paddingOf(context).top,
          );
    final duration = motionDuration(context);
    // AnimatedSize throws on a zero duration.
    if (duration == Duration.zero) return bar;
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: bar,
    );
  }

  /// Quiet surah & juz header shown above the page when the top bar is hidden.
  Widget _quietHeader(BuildContext context) {
    final page = _pageData(_page);
    final surahs = _surahs;
    final style = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: AppColors.of(context).muted);
    final surahText = page != null && surahs != null
        ? 'سُورَةُ ${surahs[_firstAyah(page).surah - 1].name}'
        : '';
    final juzText = page != null ? 'الجزء ${arabicDigits(page.juz)}' : '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _Fitted(surahText, style),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _Fitted(juzText, style),
            ),
          ),
        ],
      ),
    );
  }

  /// Quiet page number shown below the page when the top bar is hidden.
  Widget _quietFooter(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: AppColors.of(context).muted);
    final digits = arabicDigits(_page);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Center(
        child: Semantics(label: 'صفحة $digits', child: _Fitted(digits, style)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        // The keyboard of a dialog or of the search field must not squeeze
        // the page: it stays laid out for the full screen behind it.
        resizeToAvoidBottomInset: false,
        backgroundColor: AppColors.of(context).mushafPaper,
        body: ValueListenableBuilder(
          valueListenable: _scope!.user.settingsRevision,
          builder: (context, _, _) => Column(
            children: [
              _topBar(context),
              Expanded(
                child: SafeArea(
                  top: false,
                  bottom: _queue == null,
                  child: LayoutBuilder(
                    builder: (context, stageBox) => Stack(
                      key: _stageKey,
                      children: [
                        NotificationListener<ScrollEndNotification>(
                          onNotification: (notification) {
                            final metrics = notification.metrics;
                            if (notification.depth == 0 &&
                                metrics is PageMetrics) {
                              _settle(metrics.page!.round() + 1);
                            }
                            return false;
                          },
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: _onBlankTap,
                            child: Column(
                              children: [
                                if (!_barVisible) _quietHeader(context),
                                Expanded(
                                  // Without the key, adding the quiet header
                                  // rebuilds the PageView, which then opens at
                                  // the first page again.
                                  key: const ValueKey('mushaf-pages'),
                                  child: PageView.builder(
                                    controller: _controller,
                                    itemCount: kMushafPageCount,
                                    onPageChanged: (i) => setState(() {
                                      _page = i + 1;
                                      _selected = null;
                                      _toolbarVisible = false;
                                      _anchor = null;
                                    }),
                                    itemBuilder: (context, i) =>
                                        _buildPage(context, i + 1),
                                  ),
                                ),
                                if (!_barVisible) _quietFooter(context),
                              ],
                            ),
                          ),
                        ),
                        if (_toolbarVisible &&
                            _selected != null &&
                            _anchor != null &&
                            _surahs != null)
                          AyahToolbar(
                            anchor: _anchor!,
                            bounds: stageBox.biggest,
                            actions: _toolbarActions(_selected!),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_queue case (:final request, :final files))
                RecitationBar(
                  // A new choice starts a new player.
                  key: ObjectKey(request.ayahs),
                  ayahs: request.ayahs,
                  files: files,
                  start: request.start,
                  label: (ref) =>
                      '${kReciters[request.reciter]}\n'
                      '${_surahs == null ? '' : _surahs![ref.surah - 1].name}'
                      '، آية ${arabicDigits(ref.ayah)}',
                  onAyah: _follow,
                  onClose: _stopListening,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of the bar, shrunk rather than cut when it does not fit.
class _Fitted extends StatelessWidget {
  const _Fitted(this.text, this.style);

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, style: style, maxLines: 1),
  );
}
