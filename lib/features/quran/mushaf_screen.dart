/// The mushaf reader: horizontal pages or continuous vertical reading.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/device.dart';
import '../../core/dates.dart';
import '../../core/platform.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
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
  final _horizontalKey = GlobalKey<_MushafViewportState>();
  final _verticalKey = GlobalKey<_MushafViewportState>();
  final _stageKey = GlobalKey();
  late int _page = widget.page;
  final _sliderPreview = ValueNotifier<double?>(null);
  AppScope? _scope;
  bool _volumeInterceptActive = false;
  bool _recitationPlaying = false;

  /// Page whose reading position was last saved.
  int? _recorded;
  Future<void> _readingWrites = Future<void>.value();

  /// Currently selected ayah, initialized from [widget.highlight] with no
  /// toolbar.
  late AyahRef? _selected = widget.highlight;
  late int? _selectedPage = widget.highlight == null ? null : widget.page;
  bool _toolbarVisible = false;
  AyahAnchor? _anchor;

  /// What is playing, and the ayah being recited now.
  ({RecitationRequest request, List<File> files})? _queue;
  AyahRef? _reciting;

  Set<AyahRef> _bookmarks = const {};
  List<Surah>? _surahs;
  Map<int, int> _pageStartSurahs = const {};
  static const _readerCacheLimit = 16;
  final Map<int, MushafPage> _loaded = {};
  final Set<int> _requested = {};
  final Set<int> _failedPages = {};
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
    scope.user.settingsRevision.addListener(_syncVolumeKeys);
    _loadBookmarks();
    scope.quran.surahs().then((surahs) {
      if (mounted) setState(() => _surahs = surahs);
    });
    _loadPageStartSurahs();
    _settle(_page);
    _syncVolumeKeys();
    if (widget.recitation case final request?) _listen(request);
  }

  Future<void> _loadPageStartSurahs() async {
    try {
      final index = await _scope!.quran.pageStartSurahs();
      if (mounted) setState(() => _pageStartSurahs = index);
    } catch (error) {
      debugPrint('Could not load page preview index: $error');
    }
  }

  String? _previewSurah(int page) {
    final number = _pageStartSurahs[page];
    final surahs = _surahs;
    if (number == null || surahs == null) return null;
    if (number < 1 || number > surahs.length) return null;
    return '${arabicDigits(number)} - سُورَةُ ${surahs[number - 1].name}';
  }

  Future<void> _listen(RecitationRequest request) async {
    final files = await _scope!.recitations.files(
      request.reciter,
      request.ayahs,
    );
    if (!mounted) return;
    setState(() {
      _queue = (request: request, files: files);
      _recitationPlaying = true;
    });
    _syncVolumeKeys();
  }

  void _goToPage(int number) {
    if (number < 1 || number > kMushafPageCount) return;
    if (!_vertical && number == _page) return;
    final viewport = (_vertical ? _verticalKey : _horizontalKey).currentState;
    if (viewport == null || !viewport.goToPage(number)) return;
    if (_toolbarVisible) _hideToolbar();
    _onPageChanged(number);
    _settle(number);
  }

  /// Marks the recited ayah and turns to its page.
  Future<void> _follow(AyahRef ref) async {
    setState(() => _reciting = ref);
    final page = await _scope!.quran.pageOf(ref);
    if (!mounted || _reciting != ref || page == _page) return;
    _goToPage(page);
  }

  void _stopListening({bool failed = false}) {
    setState(() {
      _queue = null;
      _reciting = null;
      _recitationPlaying = false;
    });
    _syncVolumeKeys();
    if (failed) _say('تعذّر تشغيل التلاوة');
  }

  bool get _shouldInterceptVolumeKeys {
    final scope = _scope;
    if (!mounted || scope == null || isIos) return false;
    if (!scope.user.volumeKeyPaging) return false;
    if (_queue != null && _recitationPlaying) return false;
    return true;
  }

  void _syncVolumeKeys() {
    if (_scope?.user.readerControlsHidden == true) {
      _sliderPreview.value = null;
    }
    final active = _shouldInterceptVolumeKeys;
    if (active == _volumeInterceptActive) return;
    _volumeInterceptActive = active;
    setVolumeKeyHandler(active ? _onVolumeKey : null);
    setVolumeKeyIntercept(active);
  }

  void _onVolumeKey(VolumeKeyDirection direction) {
    if (!mounted || !_shouldInterceptVolumeKeys) return;
    switch (direction) {
      case VolumeKeyDirection.down:
        _goToPage(_page + 1);
      case VolumeKeyDirection.up:
        _goToPage(_page - 1);
    }
  }

  @override
  void dispose() {
    keepScreenOn(false);
    if (_volumeInterceptActive) {
      _volumeInterceptActive = false;
      setVolumeKeyHandler(null);
      setVolumeKeyIntercept(false);
    }
    _scope?.user.settingsRevision.removeListener(_syncVolumeKeys);
    _scope?.user.removeListener(_loadBookmarks);
    _sliderPreview.dispose();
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

  // The verse list already scrolls within each printed page. The direction
  // preference applies to the two printed-page modes, not that inner list.
  bool get _vertical =>
      _mode != QuranViewMode.list &&
      _scope!.user.quranReadingDirection == QuranReadingDirection.vertical;

  bool get _barVisible => !(_scope?.user.readerControlsHidden ?? false);

  void _toggleBars() {
    final hide = _barVisible;
    if (hide) _sliderPreview.value = null;
    _scope?.user.setReaderControlsHidden(hide);
  }

  void _clearSelection() {
    _selected = null;
    _selectedPage = null;
    _toolbarVisible = false;
    _anchor = null;
  }

  void _onPageChanged(int number) {
    if (number == _page) return;
    setState(() {
      _page = number;
      _clearSelection();
    });
  }

  // In continuous reading a neighbouring page can be visible and selectable
  // without becoming the current reading position.
  void _onPageAyahTap(int number, AyahRef ref) {
    setState(() {
      if (_selected == null) {
        _toggleBars();
      } else if (_selected == ref && _selectedPage == number) {
        _clearSelection();
      } else {
        _selected = ref;
        _selectedPage = number;
        _toolbarVisible = false;
        _anchor = null;
      }
    });
  }

  void _onPageAyahLongPress(int number, AyahRef ref) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_selected != ref || _selectedPage != number) _anchor = null;
      _selected = ref;
      _selectedPage = number;
      _toolbarVisible = true;
    });
  }

  /// The page's data, or null while it is being read. Recently used pages
  /// stay cached; traversing the entire mushaf does not retain all its layouts.
  MushafPage? _pageData(int number) {
    final data = _loaded.remove(number);
    if (data != null) {
      _loaded[number] = data;
      return data;
    }
    if (!_failedPages.contains(number) && _requested.add(number)) {
      _loadPage(number);
    }
    return null;
  }

  Future<void> _loadPage(int number) async {
    try {
      final page = await _scope!.quran.page(number);
      if (!mounted) return;
      setState(() {
        _loaded[number] = page;
        while (_loaded.length > _readerCacheLimit) {
          final oldest = _loaded.keys.first;
          _loaded.remove(oldest);
          _measures.remove(oldest);
        }
      });
    } catch (error) {
      debugPrint('Could not load mushaf page $number: $error');
      if (mounted) setState(() => _failedPages.add(number));
    } finally {
      _requested.remove(number);
    }
  }

  Widget _pageError(int number) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('تعذّر فتح الصفحة'),
        TextButton(
          onPressed: () => setState(() => _failedPages.remove(number)),
          child: const Text('إعادة المحاولة'),
        ),
      ],
    ),
  );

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
  Future<void> _settle(int number) {
    if (number == _recorded) return _readingWrites;
    _recorded = number;
    final AppScope(:quran, :user, :clock) = _scope!;
    final day = logicalDay(user.prayerConfig, clock());
    final highlight = widget.highlight;
    // Preserve the order of saves, even when the user jumps again before
    // the previous page has finished loading.
    return _readingWrites = _readingWrites
        .then((_) async {
          final page = await quran.page(number);
          final at = highlight != null && _holds(page, highlight)
              ? highlight
              : _firstAyah(page);
          await user.recordReading(at, number, day);
        })
        .catchError((Object error, StackTrace stack) {
          if (_recorded == number) _recorded = null;
          FlutterError.reportError(
            FlutterErrorDetails(exception: error, stack: stack),
          );
        });
  }

  /// Short, because it covers the last line of the page.
  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );

  void _onBlankTap() {
    setState(() {
      if (_selected != null) {
        _clearSelection();
      } else {
        _toggleBars();
      }
    });
  }

  void _setAnchor(int pageNumber, QuranViewMode mode, AyahAnchor? anchor) {
    if (pageNumber != _selectedPage || mode != _mode || !_toolbarVisible) {
      return;
    }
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
          setState(_clearSelection);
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

  void _prepareReaderOption() {
    if (_selectedPage != null && _selectedPage != _page) {
      setState(_clearSelection);
    } else if (_toolbarVisible) {
      _hideToolbar();
    }
  }

  Future<void> _jumpToPage() async {
    _prepareReaderOption();
    final number = await showPageNumberDialog(context);
    if (number != null && mounted) _goToPage(number);
  }

  Future<void> _showLegend() async {
    _prepareReaderOption();
    await showTajweedLegend(context);
  }

  ({int? surah, String name}) _surahForPage(int number) {
    final surahs = _surahs;
    if (surahs == null) return (surah: null, name: '');
    final page = _loaded[number];
    final surahNum = page != null
        ? _firstAyah(page).surah
        : _pageStartSurahs[number];
    if (surahNum == null || surahNum < 1 || surahNum > surahs.length) {
      return (surah: null, name: '');
    }
    return (surah: surahNum, name: surahs[surahNum - 1].name);
  }

  String _markerSurahName(ReadingMarker marker) {
    if (marker.surahName.isNotEmpty) return marker.surahName;
    final surahs = _surahs;
    if (surahs == null) return '';
    final surahNum = marker.surah ?? _pageStartSurahs[marker.page];
    if (surahNum == null || surahNum < 1 || surahNum > surahs.length) {
      return '';
    }
    return surahs[surahNum - 1].name;
  }

  Future<void> _showReaderSettings() async {
    _prepareReaderOption();
    final current = _surahForPage(_page);
    final jumpPage = await showReaderSettingsSheet(
      context,
      user: _scope!.user,
      currentPage: _page,
      currentSurah: current.surah,
      currentSurahName: current.name,
      markerSurahName: _markerSurahName,
    );
    if (jumpPage != null && mounted) _goToPage(jumpPage);
  }

  // Keep the tooltip (and its accessible name), while making the action
  // understandable without a long press.
  Widget _readerControlIcon(IconData icon, String label) => Builder(
    builder: (context) => ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 12,
              height: 1.2,
              color: IconTheme.of(context).color,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _readerAction({
    required String tooltip,
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    bool? selected,
  }) => Expanded(
    child: Semantics(
      selected: selected,
      child: Tooltip(
        message: tooltip,
        child: TextButton(
          style: TextButton.styleFrom(
            foregroundColor: selected == true
                ? Theme.of(context).colorScheme.primary
                : AppColors.of(context).mushafInk,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            minimumSize: const Size(0, 48),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: onPressed,
          child: _readerControlIcon(icon, label),
        ),
      ),
    ),
  );

  Widget _readerControls(BuildContext context) {
    final user = _scope!.user;
    final vertical = _vertical;
    final colors = AppColors.of(context);
    final modeIcon = switch (_mode) {
      QuranViewMode.madani => Icons.menu_book_outlined,
      QuranViewMode.page => Icons.palette_outlined,
      QuranViewMode.list => Icons.view_agenda_outlined,
    };
    const padding = EdgeInsets.symmetric(horizontal: 2, vertical: 4);
    return Material(
      key: const ValueKey('mushaf-reader-controls'),
      color: colors.mushafBar,
      borderRadius: BorderRadius.circular(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: PopupMenuButton<QuranViewMode>(
              tooltip: 'طريقة العرض',
              initialValue: _mode,
              onSelected: (mode) {
                _prepareReaderOption();
                user.setQuranViewMode(mode);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: QuranViewMode.madani,
                  child: Text('مصحف المدينة'),
                ),
                PopupMenuItem(
                  value: QuranViewMode.page,
                  child: Text('مصحف التجويد'),
                ),
                PopupMenuItem(
                  value: QuranViewMode.list,
                  child: Text('آيات متتالية'),
                ),
              ],
              child: Center(
                child: Padding(
                  padding: padding,
                  child: _readerControlIcon(modeIcon, 'نوع المصحف'),
                ),
              ),
            ),
          ),
          _readerAction(
            tooltip: vertical ? 'أفقي' : 'رأسي متصل',
            label: vertical ? 'أفقي' : 'رأسي متصل',
            icon: vertical ? Icons.swap_horiz : Icons.swap_vert,
            onPressed: _mode == QuranViewMode.list
                ? null
                : () {
                    _prepareReaderOption();
                    user.setQuranReadingDirection(
                      vertical
                          ? QuranReadingDirection.horizontal
                          : QuranReadingDirection.vertical,
                    );
                  },
          ),
          _readerAction(
            tooltip: 'ألوان التجويد',
            label: 'ألوان التجويد',
            icon: user.tajweedEnabled
                ? Icons.color_lens
                : Icons.color_lens_outlined,
            selected: user.tajweedEnabled,
            onPressed: () {
              _prepareReaderOption();
              user.setTajweedEnabled(!user.tajweedEnabled);
            },
          ),
          _readerAction(
            tooltip: 'الانتقال إلى صفحة',
            label: 'انتقال لصفحة',
            icon: Icons.find_in_page_outlined,
            onPressed: _jumpToPage,
          ),
          _readerAction(
            tooltip: 'دليل ألوان التجويد',
            label: 'دليل التجويد',
            icon: Icons.info_outline,
            onPressed: _showLegend,
          ),
        ],
      ),
    );
  }

  Widget _buildPage(BuildContext context, int number) {
    final user = _scope!.user;
    final page = _pageData(number);
    final surahs = _surahs;
    Widget child = const SizedBox.expand();
    if (_failedPages.contains(number)) {
      child = _pageError(number);
    } else if (page != null && surahs != null) {
      final marked = number == _selectedPage
          ? _selected
          : number == _page
          ? _reciting
          : null;
      final mode = _mode;
      final reportAnchor =
          number == _selectedPage && _toolbarVisible && marked != null;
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
                onAyahTap: (ref) => _onPageAyahTap(number, ref),
                onAyahLongPress: (ref) => _onPageAyahLongPress(number, ref),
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
          onAyahTap: (ref) => _onPageAyahTap(number, ref),
          onAyahLongPress: (ref) => _onPageAyahLongPress(number, ref),
          stageKey: _stageKey,
          onAnchor: onAnchor,
        );
      } else if (_failedPages.contains(1)) {
        child = _pageError(1);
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
          onAyahTap: (ref) => _onPageAyahTap(number, ref),
          onAyahLongPress: (ref) => _onPageAyahLongPress(number, ref),
          stageKey: _stageKey,
          onAnchor: onAnchor,
        );
      }
    }
    return Column(
      children: [
        _pageHeader(context, number),
        Expanded(
          child: AnimatedSwitcher(
            duration: motionDuration(context),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeOutCubic,
            layoutBuilder: (current, previous) =>
                Stack(fit: StackFit.expand, children: [...previous, ?current]),
            child: child,
          ),
        ),
        _pageNumber(context, number),
      ],
    );
  }

  String _sectionLabel(MushafPage page) {
    final quarter = switch (page.quarter) {
      1 => ' · الربع',
      2 => ' · النصف',
      3 => ' · ثلاثة أرباع',
      _ => '',
    };

    return 'الجزء ${arabicDigits(page.juz)}'
        ' · الحزب ${arabicDigits(page.hizb)}$quarter';
  }

  Widget _bar(BuildContext context) {
    final page = _pageData(_page);
    final target = _selected ?? (page == null ? null : _firstAyah(page));
    final bookmarked = target != null && _bookmarks.contains(target);
    final theme = Theme.of(context);

    return Material(
      color: AppColors.of(context).mushafBar,
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          IconButton(
            tooltip: 'رجوع',
            icon: const Icon(Icons.arrow_back_outlined),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(child: _Fitted('المصحف', theme.textTheme.titleMedium)),
          IconButton(
            tooltip: 'إعدادات المصحف',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _showReaderSettings,
          ),
          IconButton(
            tooltip: bookmarked ? 'إزالة العلامة' : 'إضافة علامة',
            isSelected: bookmarked,
            icon: const Icon(Icons.bookmark_border_outlined),
            selectedIcon: const Icon(Icons.bookmark),
            onPressed: target == null ? null : () => _toggleBookmark(target),
          ),
        ],
      ),
    );
  }

  /// The page's own heading moves with it in both reading directions.
  Widget _pageHeader(BuildContext context, int number) {
    final page = _pageData(number);
    final surahs = _surahs;
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
      color: AppColors.of(context).mushafInk,
      fontWeight: FontWeight.w600,
    );
    final surahText = page != null && surahs != null
        ? 'سُورَةُ ${surahs[_firstAyah(page).surah - 1].name}'
        : '';
    final sectionText = page != null ? _sectionLabel(page) : '';
    return Padding(
      key: ValueKey('mushaf-page-header-$number'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _Fitted(sectionText, style),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _Fitted(surahText, style),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pageSlider(BuildContext context) => ValueListenableBuilder<double?>(
    valueListenable: _sliderPreview,
    builder: (context, preview, _) {
      final value = preview ?? _page.toDouble();
      final name = preview == null ? null : _previewSurah(value.round());
      final theme = Theme.of(context);
      final colors = AppColors.of(context);

      return Material(
        key: const ValueKey('mushaf-slider-card'),
        color: colors.mushafBar,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    showValueIndicator: ShowValueIndicator.never,
                    tickMarkShape: SliderTickMarkShape.noTickMark,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 7,
                    ),
                  ),
                  child: Slider(
                    key: const ValueKey('mushaf-page-slider'),
                    min: 1,
                    max: kMushafPageCount.toDouble(),
                    divisions: kMushafPageCount - 1,
                    value: value,
                    label: arabicDigits(value.round()),
                    semanticFormatterCallback: (value) =>
                        'صفحة ${arabicDigits(value.round())}',
                    onChanged: (value) => _sliderPreview.value = value,
                    onChangeEnd: (value) {
                      _goToPage(value.round());
                      _sliderPreview.value = null;
                    },
                  ),
                ),
              ),
              SizedBox(
                width: 120,
                child: name == null
                    ? _Fitted(
                        '${arabicDigits(value.round())} / ${arabicDigits(kMushafPageCount)}',
                        theme.textTheme.labelMedium?.copyWith(
                          color: colors.mushafInk,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : Column(
                        key: const ValueKey('mushaf-slider-preview'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: _Fitted(
                              name,
                              quranStyle(17, colors.mushafInk),
                            ),
                          ),
                          Expanded(
                            child: _Fitted(
                              arabicDigits(value.round()),
                              theme.textTheme.labelLarge?.copyWith(
                                color: colors.mushafInk,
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
    },
  );

  /// Page number displayed at the bottom of each mushaf page.
  Widget _pageNumber(BuildContext context, int number) {
    final colors = AppColors.of(context);
    final style = Theme.of(context).textTheme.titleMedium?.copyWith(
      color: colors.mushafInk,
      fontWeight: FontWeight.w700,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Align(
        alignment: number.isOdd ? Alignment.centerRight : Alignment.centerLeft,
        child: Semantics(
          key: ValueKey('mushaf-page-number-$number'),
          label: 'صفحة ${arabicDigits(number)}',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            decoration: BoxDecoration(
              color: colors.mushafBar,
              border: Border.all(color: colors.muted),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(arabicDigits(number), style: style),
          ),
        ),
      ),
    );
  }

  // Reserve space for the controls only while they are visible. The page
  // can then use the whole safe reading area without being covered by them.
  static const double _controlsHeight = 48;
  static const double _controlsGap = 8;
  // Allow two label lines, including enlarged accessibility text.
  double _readerControlsHeight(BuildContext context) => math.max(
    68.0,
    41.0 + 2 * 1.2 * MediaQuery.textScalerOf(context).scale(12),
  );

  Widget _readingStage(BuildContext context) {
    final readerControlsHeight = _readerControlsHeight(context);
    final bottomControlsHeight =
        _controlsHeight + _controlsGap + readerControlsHeight;
    return SafeArea(
      bottom: _queue == null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            top: _barVisible ? _controlsHeight : 0,
            bottom: _barVisible ? bottomControlsHeight : 0,
            child: LayoutBuilder(
              builder: (context, stageBox) => Stack(
                key: _stageKey,
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _onBlankTap,
                    child: _MushafViewport(
                      key: _vertical ? _verticalKey : _horizontalKey,
                      vertical: _vertical,
                      currentPage: _page,
                      onPageChanged: _onPageChanged,
                      onSettled: _settle,
                      onUserScrollStart: () {
                        if (_toolbarVisible) _hideToolbar();
                      },
                      itemBuilder: (context, i) => _buildPage(context, i + 1),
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
          if (_barVisible) ...[
            Positioned(
              top: 0,
              left: 8,
              right: 8,
              height: _controlsHeight,
              child: _bar(context),
            ),
            Positioned(
              bottom: 0,
              left: 8,
              right: 8,
              height: bottomControlsHeight,
              child: Column(
                children: [
                  SizedBox(
                    height: _controlsHeight,
                    child: _pageSlider(context),
                  ),
                  const SizedBox(height: _controlsGap),
                  SizedBox(
                    height: readerControlsHeight,
                    child: _readerControls(context),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        // A dialog's keyboard must not resize the reader behind it.
        resizeToAvoidBottomInset: false,
        backgroundColor: AppColors.of(context).mushafPaper,
        body: ValueListenableBuilder(
          valueListenable: _scope!.user.settingsRevision,
          builder: (context, _, _) => Column(
            children: [
              Expanded(child: _readingStage(context)),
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
                  onPlayingChanged: (playing) {
                    if (_recitationPlaying == playing) return;
                    _recitationPlaying = playing;
                    _syncVolumeKeys();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lazy, index-addressable reading surface. A fresh state is created only
/// when switching direction, with the current page as its starting point.
class _MushafViewport extends StatefulWidget {
  const _MushafViewport({
    super.key,
    required this.vertical,
    required this.currentPage,
    required this.onPageChanged,
    required this.onSettled,
    required this.onUserScrollStart,
    required this.itemBuilder,
  });

  final bool vertical;
  final int currentPage;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onSettled;
  final VoidCallback onUserScrollStart;
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<_MushafViewport> createState() => _MushafViewportState();
}

class _MushafViewportState extends State<_MushafViewport> {
  PageController? _horizontal;
  ScrollController? _continuous;
  double? _extent;

  @override
  void initState() {
    super.initState();
    if (!widget.vertical) {
      _horizontal = PageController(
        initialPage: widget.currentPage - 1,
        keepPage: false,
      );
    }
  }

  bool goToPage(int number) {
    if (widget.vertical) {
      final controller = _continuous;
      if (controller == null ||
          !controller.hasClients ||
          !controller.position.hasContentDimensions ||
          _extent == null) {
        return false;
      }
      final position = controller.position;
      controller.jumpTo(
        ((number - 1) * _extent!)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble(),
      );
    } else {
      final controller = _horizontal;
      if (controller == null || !controller.hasClients) return false;
      controller.jumpToPage(number - 1);
    }
    return true;
  }

  int _verticalPage(ScrollMetrics metrics) =>
      ((metrics.pixels + metrics.viewportDimension / 2) ~/ _extent! + 1)
          .clamp(1, kMushafPageCount)
          .toInt();

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      widget.onUserScrollStart();
    }
    if (widget.vertical && _extent != null) {
      if (notification is ScrollUpdateNotification ||
          notification is ScrollEndNotification) {
        final page = _verticalPage(notification.metrics);
        widget.onPageChanged(page);
        if (notification is ScrollEndNotification) widget.onSettled(page);
      }
    } else if (notification is ScrollEndNotification &&
        notification.metrics is PageMetrics) {
      final metrics = notification.metrics as PageMetrics;
      final page = metrics.page;
      if (page != null) widget.onSettled(page.round() + 1);
    }
    return false;
  }

  Widget _verticalList(BuildContext context, BoxConstraints box) {
    // Enough height for a readable printed page even in landscape. Every
    // item has the same extent, so distant slider jumps are O(1) in layout.
    final extent = math.max(
      box.maxHeight,
      math.max(580.0, math.min(box.maxWidth, 600.0) * 1.62 + 80),
    );
    if (_continuous == null || _extent != extent) {
      final previous = _continuous;
      _extent = extent;
      _continuous = ScrollController(
        initialScrollOffset: (widget.currentPage - 1) * extent,
        keepScrollOffset: false,
      );
      // The previous list detaches after this build.
      if (previous != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      }
    }
    return ListView.builder(
      key: ValueKey('mushaf-vertical-$extent'),
      controller: _continuous,
      padding: EdgeInsets.zero,
      primary: false,
      itemExtent: extent,
      itemCount: kMushafPageCount,
      itemBuilder: widget.itemBuilder,
    );
  }

  @override
  void dispose() {
    _horizontal?.dispose();
    _continuous?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: widget.vertical
            ? LayoutBuilder(builder: _verticalList)
            : PageView.builder(
                controller: _horizontal,
                itemCount: kMushafPageCount,
                onPageChanged: (i) => widget.onPageChanged(i + 1),
                itemBuilder: widget.itemBuilder,
              ),
      );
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
