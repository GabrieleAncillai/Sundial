import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/home_item.dart';
import '../../../models/journal_entry.dart';
import '../../../models/search_results.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../../widgets/entry_widgets.dart';
import '../../home_inventory/pages/home_inventory_page.dart';
import '../../home_inventory/widgets/home_art.dart';
import '../../journal/widgets/journal_entry_sheet.dart';
import '../../journal/widgets/journal_entry_tile.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  Future<SearchResults>? _results;
  String _query = '';

  @override
  void initState() {
    super.initState();
    final initial = widget.initialQuery?.trim() ?? '';
    if (initial.isEmpty) return;
    _controller.text = initial;
    _query = initial;
    _results = ref.read(repositoryProvider).search(initial);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    final term = value.trim();
    setState(() {
      _query = term;
      if (term.isEmpty) _results = null;
    });
    if (term.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 250), () => _run(term));
  }

  void _run(String term) {
    setState(() {
      _results = ref.read(repositoryProvider).search(term);
    });
  }

  /// Keeps the empty prompt visible when the keyboard shrinks the page. The
  /// content scrolls instead of overflowing, and the compact halo fits the
  /// shorter viewport.
  Widget _emptyState({required IconData icon, required String title, String? message}) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: AppEmptyState(
            icon: icon,
            title: title,
            message: message,
            compact: constraints.maxHeight < 280,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SundialPage(
      title: l10n.search,
      child: Column(
        children: [
          SundialSearchField(
            controller: _controller,
            focusNode: _focus,
            autofocus: true,
            hint: l10n.searchHint,
            onChanged: _changed,
            onSubmitted: (value) {
              _debounce?.cancel();
              if (value.trim().isNotEmpty) _run(value.trim());
            },
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _query.isEmpty
                ? _emptyState(icon: Icons.search, title: l10n.search, message: l10n.searchPrompt)
                : FutureBuilder<SearchResults>(
                    future: _results,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return _emptyState(
                          icon: Icons.error_outline,
                          title: l10n.search,
                          message: '${snapshot.error}',
                        );
                      }
                      final results = snapshot.data;
                      if (results == null) return const SizedBox.shrink();
                      if (results.isEmpty) {
                        return _emptyState(
                          icon: Icons.search_off,
                          title: l10n.searchNoResults(_query),
                          message: l10n.searchPrompt,
                        );
                      }
                      return _Results(results: results);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.results});

  final SearchResults results;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final viewerTimeZone = ref.watch(deviceTimeZoneProvider);
    final today = localDateAt(ref.watch(nowProvider), viewerTimeZone);
    final completions = ref.watch(entryCompletionsProvider).value ?? const <String, Set<LocalDate>>{};
    final tags = ref.watch(tagsProvider).value ?? const <Tag>[];

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (results.entries.isNotEmpty) ...[
          SectionLabel(l10n.searchEntries),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            clip: true,
            child: SundialPagedList<Entry>(
              items: results.entries,
              dividerIndent: 44,
              itemBuilder: (context, entry, index) {
                final date = entry.recurrence != null
                    ? (entry.recurrence!.nextOnOrAfter(today, entry.date ?? today) ?? entry.date ?? today)
                    : (entry.date ?? today);
                final completed = entry.recurrence != null
                    ? (completions[entry.id]?.contains(date) ?? false)
                    : entry.status == EntryStatus.done;
                return EntryTile(
                  occurrence: EntryOccurrence(
                    date: date,
                    displayDate: entry.recurrence != null
                        ? date
                        : (entry.date == null ? today : entry.displayDateIn(viewerTimeZone)),
                    entry: entry,
                    completed: completed,
                    startAt: entry.startAt,
                    endAt: entry.endAt,
                  ),
                  spaces: spaces,
                );
              },
            ),
          ),
        ],
        if (results.journalEntries.isNotEmpty) ...[
          const SizedBox(height: 18),
          SectionLabel(l10n.journalSearchResults),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 2),
            clip: true,
            child: SundialPagedList<JournalEntry>(
              items: results.journalEntries,
              dividerIndent: 52,
              itemBuilder: (context, entry, index) => JournalEntryTile(
                entry: entry,
                tags: tags,
                flat: true,
                showDate: true,
                onTap: () => showJournalEntrySheet(context, entry: entry),
              ),
            ),
          ),
        ],
        if (results.homeItems.isNotEmpty) ...[
          const SizedBox(height: 18),
          SectionLabel(l10n.searchHomeItems),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            clip: true,
            child: SundialPagedList<HomeItem>(
              items: results.homeItems,
              dividerIndent: 52,
              itemBuilder: (context, item, index) => _HomeTile(item: item),
            ),
          ),
        ],
      ],
    );
  }
}

class _HomeTile extends StatelessWidget {
  const _HomeTile({required this.item});

  final HomeItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final details = [
      if (item.category.isNotEmpty) item.category,
      if (item.location.isNotEmpty) item.location,
      if (item.packSize.isNotEmpty) item.packSize,
      '${_quantity(item.quantity)}${item.unit.isEmpty ? '' : ' ${item.unit}'}',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const HomeInventoryPage())),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c.homeSoft,
                      borderRadius: BorderRadius.circular(SundialRadii.sm),
                    ),
                    child: Icon(Icons.inventory_2_outlined, size: 19, color: c.home),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homeItemDisplayName(item, Localizations.localeOf(context)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SundialType.body(14, weight: FontWeight.w700, color: c.text),
                          ),
                          Text(
                            details.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SundialType.body(11.5, color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (item.isLowStock)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: c.dangerSoft,
                borderRadius: BorderRadius.circular(SundialRadii.xs),
              ),
              child: Text(context.l10n.lowStock, style: SundialType.label(10, color: c.danger)),
            ),
        ],
      ),
    );
  }

  static String _quantity(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(2);
}
