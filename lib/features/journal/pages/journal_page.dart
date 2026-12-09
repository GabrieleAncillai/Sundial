import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/journal_entry.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../../theme/sundial_style.dart';
import '../../tags/widgets/tag_avatar.dart';
import '../journal_stats.dart';
import '../widgets/journal_entry_sheet.dart';
import '../widgets/journal_entry_tile.dart';

enum _JournalView { timeline, insights }

enum _JournalStatsRange { month, year, all }

class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({super.key});

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> {
  final _search = TextEditingController();
  final _quick = TextEditingController();
  late LocalDate _month;
  _JournalView _view = _JournalView.timeline;
  _JournalStatsRange _statsRange = _JournalStatsRange.year;
  String? _spaceFilter;
  final Set<String> _tagFilter = <String>{};
  String _query = '';
  bool _quickSaving = false;

  @override
  void initState() {
    super.initState();
    final today = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    _month = LocalDate(today.year, today.month, 1);
  }

  @override
  void dispose() {
    _search.dispose();
    _quick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final timeZone = ref.watch(deviceTimeZoneProvider);
    final today = localDateAt(ref.watch(nowProvider), timeZone);
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final tags = ref.watch(tagsProvider).value ?? const <Tag>[];
    final monthStart = LocalDate(_month.year, _month.month, 1);
    final monthEnd = monthStart.addMonths(1).addDays(-1);
    final statsBounds = _statsBounds(today);
    final range = _view == _JournalView.timeline ? (start: monthStart, end: monthEnd) : statsBounds;
    final entriesState = ref.watch(journalRangeProvider(range));
    final entries = entriesState.value ?? const <JournalEntry>[];
    final onThisDay = _view == _JournalView.timeline
        ? (ref.watch(journalOnThisDayProvider(today)).value ?? const <JournalEntry>[])
        : const <JournalEntry>[];
    final tagsById = {for (final tag in tags) tag.id: tag};

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(journalRangeProvider(range));
        ref.invalidate(journalOnThisDayProvider(today));
      },
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          14 + MediaQuery.paddingOf(context).top,
          20,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionLabel(l10n.journalTab, color: c.accent),
                    Text(l10n.journalHeadline, style: SundialType.headline(28, color: c.text)),
                    const SizedBox(height: 2),
                    Text(l10n.journalSubtitle, style: SundialType.body(12.5, color: c.textSecondary)),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.journalRandomMemory,
                onPressed: _randomMemory,
                icon: const Icon(Icons.casino_outlined),
              ),
              SundialAddButton(tooltip: l10n.journalAddMemory, size: 46, onTap: () => _openEditor()),
            ],
          ),
          const SizedBox(height: 14),
          SundialSegmented<_JournalView>(
            segments: [
              SundialSegment(
                value: _JournalView.timeline,
                label: l10n.journalTimeline,
                icon: Icons.view_agenda_outlined,
              ),
              SundialSegment(
                value: _JournalView.insights,
                label: l10n.journalInsights,
                icon: Icons.insights_outlined,
              ),
            ],
            selected: _view,
            onChanged: (value) => setState(() => _view = value),
            compact: true,
          ),
          if (entriesState.hasError) ...[
            const SizedBox(height: 12),
            SundialNotice(text: l10n.journalCouldNotLoad('${entriesState.error}')),
          ],
          if (_view == _JournalView.timeline)
            ..._timeline(context, today, spaces, tags, tagsById, entries, onThisDay)
          else
            ..._insights(context, today, tagsById, entries),
        ],
      ),
    );
  }

  List<Widget> _timeline(
    BuildContext context,
    LocalDate today,
    List<Space> spaces,
    List<Tag> tags,
    Map<String, Tag> tagsById,
    List<JournalEntry> entries,
    List<JournalEntry> onThisDay,
  ) {
    final l10n = context.l10n;
    final c = context.mc;
    final visible = _filtered(entries);
    final groups = <int, List<JournalEntry>>{};
    for (final entry in visible) {
      (groups[entry.date.key] ??= <JournalEntry>[]).add(entry);
    }
    final dayKeys = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    final monthTags = <String>{for (final entry in entries) ...entry.tagIds};
    final filterTags = [
      for (final tag in tags)
        if (monthTags.contains(tag.id)) tag,
    ];

    return [
      const SizedBox(height: 14),
      _QuickCapture(
        controller: _quick,
        saving: _quickSaving,
        onSave: _saveQuick,
        onDetails: () => _openEditor(title: _quick.text.trim()),
      ),
      if (onThisDay.isNotEmpty) ...[
        const SizedBox(height: 18),
        SectionLabel(l10n.journalOnThisDay),
        const SizedBox(height: 6),
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
          clip: true,
          child: Column(
            children: [
              for (var index = 0; index < onThisDay.length; index++) ...[
                if (index > 0) const Divider(height: 1, indent: 52),
                JournalEntryTile(
                  entry: onThisDay[index],
                  tags: tags,
                  flat: true,
                  onTap: () => _openEditor(entry: onThisDay[index]),
                  showDate: true,
                ),
              ],
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
      SundialSearchField(
        controller: _search,
        hint: l10n.journalSearchHint,
        onChanged: (value) => setState(() => _query = value),
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            FilterChip(
              label: Text(l10n.journalAllSpaces),
              selected: _spaceFilter == null,
              showCheckmark: false,
              onSelected: (_) => setState(() => _spaceFilter = null),
            ),
            for (final space in spaces) ...[
              const SizedBox(width: 7),
              FilterChip(
                label: Text(space.name),
                selected: _spaceFilter == space.id,
                showCheckmark: false,
                avatar: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: Color(space.colorValue), shape: BoxShape.circle),
                ),
                onSelected: (selected) => setState(() => _spaceFilter = selected ? space.id : null),
              ),
            ],
          ],
        ),
      ),
      if (filterTags.isNotEmpty) ...[
        const SizedBox(height: 7),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final tag in filterTags.take(12)) ...[
                FilterChip(
                  label: Text(tag.name),
                  selected: _tagFilter.contains(tag.id),
                  showCheckmark: false,
                  avatar: TagAvatar(icon: tag.icon, colorValue: tag.colorValue, size: 18),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _tagFilter.add(tag.id);
                    } else {
                      _tagFilter.remove(tag.id);
                    }
                  }),
                ),
                const SizedBox(width: 7),
              ],
            ],
          ),
        ),
      ],
      const SizedBox(height: 14),
      Row(
        children: [
          IconButton(
            tooltip: l10n.previousMonth,
            onPressed: () => setState(() => _month = _month.addMonths(-1)),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Center(
              child: Text(
                DateFormat.yMMMM(Localizations.localeOf(context).toLanguageTag())
                    .format(DateTime(_month.year, _month.month)),
                style: SundialType.body(13.5, weight: FontWeight.w700, color: c.text),
              ),
            ),
          ),
          if (_month.year != today.year || _month.month != today.month)
            TextButton(
              onPressed: () => setState(() => _month = LocalDate(today.year, today.month, 1)),
              child: Text(l10n.jumpToToday),
            ),
          IconButton(
            tooltip: l10n.nextMonth,
            onPressed: () => setState(() => _month = _month.addMonths(1)),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      if (visible.isEmpty) ...[
        const SizedBox(height: 6),
        AppEmptyState(
          icon: entries.isEmpty ? Icons.auto_stories_outlined : Icons.search_off_outlined,
          title: entries.isEmpty ? l10n.journalEmptyTitle : l10n.journalNoMatches,
          message: entries.isEmpty ? l10n.journalEmptyBody : null,
          action: entries.isEmpty
              ? FilledButton.tonalIcon(
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l10n.journalAddMemory),
                )
              : null,
        ),
      ] else
        for (final key in dayKeys) ...[
          const SizedBox(height: 12),
          _DayHeader(date: LocalDate.fromKey(key), today: today),
          const SizedBox(height: 6),
          for (final entry in groups[key]!) ...[
            JournalEntryTile(
              entry: entry,
              tags: tags,
              onTap: () => _openEditor(entry: entry),
            ),
            const SizedBox(height: 8),
          ],
        ],
      const SizedBox(height: 8),
      Text(l10n.journalMemoriesCount(visible.length), style: SundialType.body(11, color: c.textTertiary)),
    ];
  }

  List<Widget> _insights(
    BuildContext context,
    LocalDate today,
    Map<String, Tag> tagsById,
    List<JournalEntry> entries,
  ) {
    final l10n = context.l10n;
    final c = context.mc;
    final stats = computeJournalStats(entries);
    final maxTagCount = stats.tags.isEmpty ? 1 : stats.tags.first.count;
    final maxWeekday = stats.weekdayCounts.fold<int>(1, (value, count) => count > value ? count : value);
    final maxMonth = stats.monthCounts.fold<int>(1, (value, count) => count > value ? count : value);
    final recorded = stats.currencies.isEmpty
        ? null
        : formatJournalAmount(context, stats.currencies.first.total, stats.currencies.first.currency);
    final average = stats.currencies.isEmpty
        ? null
        : formatJournalAmount(
            context,
            stats.currencies.first.total / stats.currencies.first.entries,
            stats.currencies.first.currency,
          );
    final locale = Localizations.localeOf(context).toLanguageTag();

    return [
      const SizedBox(height: 12),
      SundialSegmented<_JournalStatsRange>(
        segments: [
          SundialSegment(value: _JournalStatsRange.month, label: l10n.journalStatsThisMonth),
          SundialSegment(value: _JournalStatsRange.year, label: l10n.journalStatsThisYear),
          SundialSegment(value: _JournalStatsRange.all, label: l10n.journalStatsAllTime),
        ],
        selected: _statsRange,
        onChanged: (value) => setState(() => _statsRange = value),
        compact: true,
      ),
      const SizedBox(height: 14),
      if (stats.entryCount == 0)
        AppEmptyState(icon: Icons.insights_outlined, title: l10n.journalStatsEmpty, compact: true)
      else ...[
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: width,
                  child: _StatCard(
                    icon: Icons.auto_stories_outlined,
                    label: l10n.journalStatsEntries,
                    value: '${stats.entryCount}',
                    accent: c.accent,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _StatCard(
                    icon: Icons.calendar_month_outlined,
                    label: l10n.journalStatsActiveDays,
                    value: '${stats.activeDays}',
                    accent: c.success,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _StatCard(
                    icon: Icons.payments_outlined,
                    label: l10n.journalStatsRecorded,
                    value: recorded ?? '—',
                    accent: c.warning,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _StatCard(
                    icon: Icons.calculate_outlined,
                    label: l10n.journalStatsAverage,
                    value: average ?? '—',
                    accent: c.accent,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        SectionLabel(l10n.journalStatsTopTags),
        const SizedBox(height: 6),
        if (stats.tags.isEmpty)
          Text(l10n.journalStatsNoTags, style: SundialType.body(12, color: c.textSecondary))
        else
          SoftCard(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              children: [
                for (final stat in stats.tags.take(8)) ...[
                  _TagStatRow(
                    tag: tagsById[stat.tagId],
                    tagId: stat.tagId,
                    count: stat.count,
                    fraction: stat.count / maxTagCount,
                    color: c.accent,
                  ),
                  if (stat != stats.tags.take(8).last) const SizedBox(height: 9),
                ],
              ],
            ),
          ),
        const SizedBox(height: 20),
        SectionLabel(l10n.journalStatsSpending),
        const SizedBox(height: 6),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stats.currencies.isEmpty)
                Text(l10n.journalStatsNoAmount, style: SundialType.body(12, color: c.textSecondary))
              else
                for (final currency in stats.currencies) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          currency.currency.trim().isEmpty ? l10n.journalStatsRecorded : currency.currency,
                          style: SundialType.body(12.5, weight: FontWeight.w700, color: c.text),
                        ),
                      ),
                      Text(
                        formatJournalAmount(context, currency.total, currency.currency),
                        style: SundialType.body(13, weight: FontWeight.w700, color: c.success),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.journalMemoriesCount(currency.entries),
                    style: SundialType.body(10.5, color: c.textTertiary),
                  ),
                  if (currency != stats.currencies.last) const Divider(height: 16),
                ],
              if (stats.tags.any((stat) => stat.amountByCurrency.isNotEmpty)) ...[
                const Divider(height: 18),
                for (final stat in stats.tags.where((item) => item.amountByCurrency.isNotEmpty).take(6)) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tagsById[stat.tagId]?.name ?? stat.tagId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SundialType.body(12, color: c.text),
                        ),
                      ),
                      Text(
                        [
                          for (final amount in stat.amountByCurrency.entries)
                            formatJournalAmount(context, amount.value, amount.key),
                        ].join(' · '),
                        style: SundialType.body(11.5, weight: FontWeight.w700, color: c.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        SectionLabel(l10n.journalStatsWeekdays),
        const SizedBox(height: 6),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            children: [
              for (var index = 0; index < 7; index++)
                _BarRow(
                  label: DateFormat.E(locale).format(DateTime(2026, 11, 2 + index)),
                  value: stats.weekdayCounts[index],
                  max: maxWeekday,
                  color: c.accent,
                ),
            ],
          ),
        ),
        if (_statsRange != _JournalStatsRange.month) ...[
          const SizedBox(height: 20),
          SectionLabel(l10n.journalStatsMonths),
          const SizedBox(height: 6),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              children: [
                for (var index = 0; index < 12; index++)
                  _BarRow(
                    label: DateFormat.MMM(locale).format(DateTime(2026, index + 1)),
                    value: stats.monthCounts[index],
                    max: maxMonth,
                    color: c.accent,
                  ),
              ],
            ),
          ),
        ],
      ],
    ];
  }

  ({LocalDate start, LocalDate end}) _statsBounds(LocalDate today) {
    final monthStart = LocalDate(today.year, today.month, 1);
    return switch (_statsRange) {
      _JournalStatsRange.month => (start: monthStart, end: monthStart.addMonths(1).addDays(-1)),
      _JournalStatsRange.year => (start: LocalDate(today.year, 1, 1), end: LocalDate(today.year, 12, 31)),
      _JournalStatsRange.all => (start: LocalDate(1900, 1, 1), end: today),
    };
  }

  List<JournalEntry> _filtered(List<JournalEntry> entries) {
    final query = _query.trim().toLowerCase();
    return [
      for (final entry in entries)
        if ((_spaceFilter == null || entry.spaceId == _spaceFilter) &&
            (_tagFilter.isEmpty || entry.tagIds.any(_tagFilter.contains)) &&
            (query.isEmpty ||
                entry.title.toLowerCase().contains(query) ||
                entry.body.toLowerCase().contains(query) ||
                entry.place.toLowerCase().contains(query)))
          entry,
    ];
  }

  Future<void> _saveQuick() async {
    if (_quickSaving) return;
    final title = _quick.text.trim();
    if (title.isEmpty) return;
    final now = DateTime.now().toUtc();
    final today = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    setState(() => _quickSaving = true);
    try {
      await ref
          .read(repositoryProvider)
          .saveJournalEntry(
            JournalEntry(id: const Uuid().v4(), date: today, title: title, createdAt: now, updatedAt: now),
          );
      if (!mounted) return;
      _quick.clear();
      playUiSound(context, UiSound.confirm);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.journalMemorySaved)));
    } on Object catch (error) {
      if (!mounted) return;
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.journalCouldNotSave('$error'))));
    } finally {
      if (mounted) setState(() => _quickSaving = false);
    }
  }

  Future<void> _openEditor({JournalEntry? entry, String title = ''}) async {
    final result = await showJournalEntrySheet(context, entry: entry, initialTitle: title);
    if (result == null || !mounted) return;
    if (result == JournalSheetResult.saved && entry == null && title.isNotEmpty) _quick.clear();
    final message = result == JournalSheetResult.deleted
        ? context.l10n.journalMemoryDeleted
        : context.l10n.journalMemorySaved;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _randomMemory() async {
    final entry = await ref.read(repositoryProvider).readRandomJournalEntry();
    if (!mounted) return;
    if (entry == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.journalRandomEmpty)));
      return;
    }
    await _openEditor(entry: entry);
  }
}

class _QuickCapture extends StatelessWidget {
  const _QuickCapture({
    required this.controller,
    required this.saving,
    required this.onSave,
    required this.onDetails,
  });

  final TextEditingController controller;
  final bool saving;
  final VoidCallback onSave;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final style = context.style;
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 5, 6, 5),
      decoration: BoxDecoration(
        color: style.hasSurfaceGradient ? null : c.surface,
        gradient: style.surfaceGradient,
        borderRadius: BorderRadius.circular(SundialRadii.lg),
        border: Border.all(color: style.hasSurfaceGradient ? style.rim : c.border),
        boxShadow: style.hasSurfaceGradient ? style.cardShadows : null,
      ),
      child: Row(
        children: [
          Icon(Icons.edit_note, size: 20, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => onSave(),
              decoration: InputDecoration(
                hintText: l10n.journalQuickHint,
                isDense: true,
                border: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.journalMoreOptions,
            onPressed: onDetails,
            icon: const Icon(Icons.tune, size: 19),
          ),
          SundialAddButton(
            tooltip: l10n.journalQuickAdd,
            size: 38,
            icon: Icons.arrow_upward,
            onTap: saving ? () {} : onSave,
          ),
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.date, required this.today});

  final LocalDate date;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final label = date == today
        ? l10n.today
        : date == today.addDays(-1)
        ? l10n.journalYesterdayQuick
        : formatFullDate(context, date.toDateTime());
    return Row(
      children: [
        Text(label.toUpperCase(), style: SundialType.kicker(color: c.textTertiary)),
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, color: c.border)),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.icon, required this.label, required this.value, required this.accent});

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: accent),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SundialType.headline(19, color: c.text),
          ),
          const SizedBox(height: 2),
          Text(label, style: SundialType.body(10.5, color: c.textSecondary)),
        ],
      ),
    );
  }
}

class _TagStatRow extends StatelessWidget {
  const _TagStatRow({
    required this.tag,
    required this.tagId,
    required this.count,
    required this.fraction,
    required this.color,
  });

  final Tag? tag;
  final String tagId;
  final int count;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final name = tag?.name ?? tagId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (tag != null) ...[
              TagAvatar(icon: tag!.icon, colorValue: tag!.colorValue, size: 18),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SundialType.body(12, weight: FontWeight.w700, color: c.text),
              ),
            ),
            Text('$count', style: SundialType.body(11.5, color: c.textSecondary)),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(SundialRadii.marker),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0).toDouble(),
            minHeight: 5,
            backgroundColor: c.surfaceAlt,
            valueColor: AlwaysStoppedAnimation<Color>(tag == null ? color : Color(tag!.colorValue)),
          ),
        ),
      ],
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({required this.label, required this.value, required this.max, required this.color});

  final String label;
  final int value;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(label, style: SundialType.body(10.5, color: c.textSecondary)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(SundialRadii.marker),
              child: LinearProgressIndicator(
                value: value == 0 ? 0 : (value / max).clamp(0.0, 1.0).toDouble(),
                minHeight: 6,
                backgroundColor: c.surfaceAlt,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 22,
            child: Text(
              '$value',
              textAlign: TextAlign.right,
              style: SundialType.body(10.5, color: c.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}
