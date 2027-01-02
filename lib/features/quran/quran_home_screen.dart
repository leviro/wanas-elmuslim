/// The Quran section: continue reading, search, surahs, juz and bookmarks.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/quran_models.dart';
import '../../theme/app_theme.dart';
import 'mushaf_text.dart';
import 'open_mushaf.dart';
import 'reader_sheets.dart';
import 'recitation_sheet.dart';
import 'tafsir_sheet.dart';

/// Most results one search returns.
const int _searchLimit = 100;

const Duration _searchDelay = Duration(milliseconds: 250);

/// A saved ayah with what is needed to list it.
typedef _Saved = ({AyahRef ayah, int page, String text});

class QuranHomeScreen extends StatefulWidget {
  const QuranHomeScreen({super.key});

  @override
  State<QuranHomeScreen> createState() => _QuranHomeScreenState();
}

class _QuranHomeScreenState extends State<QuranHomeScreen> {
  final _search = TextEditingController();
  final _nested = GlobalKey<NestedScrollViewState>();
  Timer? _debounce;
  AppScope? _scope;

  List<Surah>? _surahs;
  Map<int, int> _pageStartSurahs = const {};
  List<JuzStart> _juz = const [];
  List<_Saved> _bookmarks = const [];
  List<ReadingMarker?> _markers = List<ReadingMarker?>.filled(
    kReadingMarkerSlots,
    null,
  );

  /// Where reading stopped; `marked` when that is not the top of its page.
  ({AyahRef ayah, int page, bool marked})? _last;

  /// Null while no search is shown.
  List<QuranSearchHit>? _hits;
  int _searchNumber = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scope != null) return;
    final scope = _scope = AppScope.of(context);
    scope.user.addListener(_loadUser);
    _loadContent();
    _loadUser();
  }

  @override
  void dispose() {
    _scope?.user.removeListener(_loadUser);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadContent() async {
    final surahs = await _scope!.quran.surahs();
    final juz = await _scope!.quran.juzStarts();
    final pageStartSurahs = await _scope!.quran.pageStartSurahs();
    if (!mounted) return;
    setState(() {
      _surahs = surahs;
      _juz = juz;
      _pageStartSurahs = pageStartSurahs;
    });
  }

  Future<void> _loadUser() async {
    final AppScope(:quran, :user) = _scope!;
    final last = await user.lastRead();
    ({AyahRef ayah, int page, bool marked})? resume;
    if (last != null) {
      final page = await quran.pageOf(last);
      resume = (
        ayah: last,
        page: page,
        marked: await quran.firstAyahOn(page) != last,
      );
    }
    final saved = <_Saved>[
      for (final bookmark in await user.bookmarks())
        (
          ayah: bookmark.ayah,
          page: await quran.pageOf(bookmark.ayah),
          text: await quran.ayahText(bookmark.ayah),
        ),
    ];
    final markers = user.readingMarkers;
    if (!mounted) return;
    setState(() {
      _last = resume;
      _bookmarks = saved;
      _markers = markers;
    });
  }

  String _markerSurahName(ReadingMarker marker) {
    if (marker.surahName.isNotEmpty) return marker.surahName;
    final surahs = _surahs;
    if (surahs == null) return '';
    final number = marker.surah ?? _pageStartSurahs[marker.page];
    if (number == null || number < 1 || number > surahs.length) return '';
    return surahs[number - 1].name;
  }

  void _onQuery(String query) {
    _debounce?.cancel();
    final number = ++_searchNumber;
    if (query.trim().isEmpty) {
      setState(() => _hits = null);
      return;
    }
    // Rebuild now so the clear button follows the text.
    setState(() {});
    _debounce = Timer(_searchDelay, () async {
      final hits = await _scope!.quran.search(query, limit: _searchLimit);
      if (mounted && number == _searchNumber) setState(() => _hits = hits);
    });
  }

  String _name(AyahRef ref) => _surahs![ref.surah - 1].name;

  String _where(AyahRef ref, int page) =>
      'سورة ${_name(ref)}، آية ${arabicDigits(ref.ayah)}، '
      'صفحة ${arabicDigits(page)}';

  void _open(int page, [AyahRef? highlight]) =>
      openMushaf(context, page: page, highlight: highlight);

  Future<void> _recitations(AyahRef anchor) async {
    final request = await showRecitationSheet(context, anchor);
    if (request == null || !mounted) return;
    final page = await _scope!.quran.pageOf(request.ayahs[request.start]);
    if (mounted) openMushaf(context, page: page, recitation: request);
  }

  @override
  Widget build(BuildContext context) {
    final ready = _surahs != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('القرآن الكريم'),
        actions: [
          IconButton(
            tooltip: 'التلاوات',
            icon: const Icon(Icons.headphones_outlined),
            onPressed: ready
                ? () => _recitations(_last?.ayah ?? const AyahRef(1, 1))
                : null,
          ),
        ],
      ),
      body: !ready
          ? const Center(child: CircularProgressIndicator())
          : DefaultTabController(
              length: 3,
              child: NestedScrollView(
                key: _nested,
                headerSliverBuilder: (context, _) => [
                  SliverToBoxAdapter(child: Builder(builder: _header)),
                ],
                body: _hits != null ? _results(context) : _tabs(context),
              ),
            ),
    );
  }

  /// Brings the bookmark list up from under the header.
  void _showBookmarks(BuildContext context) {
    _search.clear();
    _onQuery('');
    DefaultTabController.of(context).animateTo(2);
    final outer = _nested.currentState?.outerController;
    if (outer == null || !outer.hasClients) return;
    final end = outer.position.maxScrollExtent;
    if (MediaQuery.disableAnimationsOf(context)) {
      outer.jumpTo(end);
    } else {
      outer.animateTo(
        end,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _header(BuildContext context) {
    final last = _last;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final page = last?.page ?? 1;
    final accent = AppColors.of(context).accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RevealIn(
            child: TactilePress(
              child: Card(
                child: InkWell(
                  onTap: () => _open(
                    page,
                    last != null && last.marked ? last.ayah : null,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const IconBadge(icon: Icons.menu_book_rounded),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    last == null
                                        ? 'ابدأ القراءة'
                                        : 'واصل قراءتك',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(color: accent),
                                  ),
                                  Text(
                                    last == null
                                        ? 'سورة الفاتحة'
                                        : _where(last.ayah, last.page),
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ],
                              ),
                            ),
                            // Mirrors itself to point onward.
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                        if (last != null) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            child: LinearProgressIndicator(
                              value: (page / kMushafPageCount).clamp(0.0, 1.0),
                              minHeight: 4,
                              color: accent,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_markers.any((m) => m != null)) ...[
            const SizedBox(height: 8),
            _readingMarkersStrip(context),
          ],
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _QuickAction(
                    label: 'ألوان التجويد',
                    icon: const Icon(Icons.palette_outlined),
                    onTap: () => showTajweedLegend(context),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickAction(
                    label: 'التفسير',
                    icon: const Icon(Icons.import_contacts),
                    onTap: () =>
                        showTafsir(context, last?.ayah ?? const AyahRef(1, 1)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickAction(
                    label: 'العلامات المرجعية',
                    icon: Badge(
                      isLabelVisible: _bookmarks.isNotEmpty,
                      label: Text(arabicDigits(_bookmarks.length)),
                      backgroundColor: scheme.primary,
                      textColor: scheme.onPrimary,
                      child: const Icon(Icons.bookmark_outline),
                    ),
                    onTap: () => _showBookmarks(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _search,
            onChanged: _onQuery,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'ابحث في القرآن',
              prefixIcon: Icon(
                Icons.search_outlined,
                color: scheme.onSurfaceVariant,
              ),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح البحث',
                      icon: const Icon(Icons.close_outlined),
                      onPressed: () {
                        _search.clear();
                        _onQuery('');
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _readingMarkersStrip(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final active = [for (final m in _markers) ?m];
    return SingleChildScrollView(
      key: const ValueKey('quran-home-reading-markers'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bookmarks_outlined, size: 16, color: extra.accent),
                const SizedBox(width: 4),
                Text(
                  'علامات الموضع',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: extra.muted,
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < active.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            TactilePress(
              pressedScale: 0.96,
              child: Card(
                key: ValueKey('quran-home-marker-${active[i].slot}'),
                child: InkWell(
                  onTap: () => _open(active[i].page),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                arabicDigits(active[i].slot + 1),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _markerSurahName(active[i]).isEmpty
                              ? 'صفحة ${arabicDigits(active[i].page)}'
                              : 'سورة ${_markerSurahName(active[i])} · صفحة ${arabicDigits(active[i].page)}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _results(BuildContext context) {
    final hits = _hits!;
    if (hits.isEmpty) return const _Empty('لا توجد نتائج');
    final capped = hits.length == _searchLimit;
    final extra = AppColors.of(context);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: hits.length + (capped ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        if (i == hits.length) {
          return _Empty('تظهر أول ${arabicDigits(_searchLimit)} نتيجة');
        }
        final hit = hits[i];
        return TactilePress(
          child: Card(
            child: InkWell(
              onTap: () => _open(hit.page, hit.ayah),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _AyahText(hit.text),
                    const SizedBox(height: 8),
                    Text(
                      _where(hit.ayah, hit.page),
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: extra.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tabs(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadii.tile),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: TabBar(
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              labelColor: scheme.onPrimary,
              unselectedLabelColor: scheme.onSurfaceVariant,
              labelStyle: theme.textTheme.labelLarge,
              labelPadding: const EdgeInsets.symmetric(horizontal: 6),
              // Shrunk, not faded out, when large text does not fit a third.
              tabs: [
                for (final label in ['السور', 'الأجزاء', 'العلامات'])
                  Tab(
                    height: 42,
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            children: [_surahList(), _juzList(), _bookmarkList()],
          ),
        ),
      ],
    );
  }

  Widget _surahList() => ListView.separated(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    itemCount: _surahs!.length,
    separatorBuilder: (_, _) => const SizedBox(height: 10),
    itemBuilder: (context, i) {
      final surah = _surahs![i];
      final theme = Theme.of(context);
      final extra = AppColors.of(context);
      return TactilePress(
        child: Card(
          child: InkWell(
            onTap: () => _open(surah.startPage),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  _Number(surah.number),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(surah.name, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          '${surah.isMeccan ? 'مكية' : 'مدنية'}، '
                          'آياتها ${arabicDigits(surah.ayahCount)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: extra.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _PageLabel(surah.startPage),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _juzList() => ListView.separated(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    itemCount: _juz.length,
    separatorBuilder: (_, _) => const SizedBox(height: 10),
    itemBuilder: (context, i) {
      final juz = _juz[i];
      final theme = Theme.of(context);
      final extra = AppColors.of(context);
      return TactilePress(
        child: Card(
          child: InkWell(
            onTap: () => _open(juz.page, juz.ayah),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  _Number(juz.number),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'الجزء ${arabicDigits(juz.number)}',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'من سورة ${_name(juz.ayah)}، آية ${arabicDigits(juz.ayah.ayah)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: extra.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _PageLabel(juz.page),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _bookmarkList() {
    if (_bookmarks.isEmpty) {
      return const _Empty(
        'لا توجد علامات بعد. اضغط مطولاً على أي آية لإضافتها.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _bookmarks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final saved = _bookmarks[i];
        final extra = AppColors.of(context);
        return TactilePress(
          child: Card(
            child: InkWell(
              onTap: () => _open(saved.page, saved.ayah),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _AyahText(saved.text),
                          const SizedBox(height: 8),
                          Text(
                            _where(saved.ayah, saved.page),
                            style: Theme.of(
                              context,
                            ).textTheme.bodySmall?.copyWith(color: extra.muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'إزالة العلامة',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _scope!.user.toggleBookmark(saved.ayah),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A whole ayah, never shortened.
class _AyahText extends StatelessWidget {
  const _AyahText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    locale: kQuranLocale,
    style: TextStyle(
      fontFamily: kMushafFont,
      fontSize: 22,
      height: 1.9,
      color: Theme.of(context).colorScheme.onSurface,
    ),
  );
}

class _Number extends StatelessWidget {
  const _Number(this.value);

  final int value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              arabicDigits(value),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PageLabel extends StatelessWidget {
  const _PageLabel(this.page);

  final int page;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final extra = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        'صفحة ${arabicDigits(page)}',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: extra.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodyLarge?.copyWith(color: AppColors.of(context).muted),
      ),
    ),
  );
}

/// One of the shortcuts under the resume card.
class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TactilePress(
    pressedScale: .95,
    child: Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconTheme.merge(
                data: IconThemeData(color: AppColors.of(context).accent),
                child: icon,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
