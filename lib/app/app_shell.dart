import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:sundial_core/sundial_core.dart';

import '../core/i18n/l10n.dart';
import '../core/icons/aero_glyph.dart';
import '../core/sound/sound_service.dart';
import '../core/widgets/glass_kit.dart' as glass;
import '../core/widgets/ui_kit.dart';
import '../features/finance/pages/finance_hub_page.dart';
import '../features/journal/pages/journal_page.dart';
import '../features/plan/pages/plan_page.dart';
import '../features/search/pages/search_page.dart';
import '../features/settings/pages/settings_page.dart';
import '../features/spaces/pages/space_overview_page.dart';
import '../features/stats/pages/stats_page.dart';
import '../features/sync/pairing_request.dart';
import '../features/sync/sync_models.dart';
import '../features/sync/widgets/pairing_approval_dialog.dart';
import '../features/tags/widgets/tag_filter_sheet.dart';
import '../models/app_settings.dart';
import '../screens/entry_editor.dart';
import '../screens/today_screen.dart';
import '../services/notification_service.dart';
import '../services/reminder_planner.dart';
import '../state/providers.dart';
import '../state/settings_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_typography.dart';
import '../theme/sundial_style.dart';
import 'shell_destinations.dart';
import 'spaces_shelf.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver, TickerProviderStateMixin {
  int _index = 0;
  Timer? _clockTimer;
  late final AnimationController _swap;
  late final AnimationController _spaces;
  bool _spacesOpen = false;
  Timer? _spaceCloseTimer;
  final _sideSearch = TextEditingController();
  final _sideSearchFocus = FocusNode();
  StreamSubscription<PairingRequest>? _pairingSubscription;
  StreamSubscription<SyncApplyResult>? _syncApplySubscription;
  bool _pairingDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _swap = AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1);
    _spaces = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
    WidgetsBinding.instance.addObserver(this);
    _pairingSubscription = ref.read(syncServiceProvider).incomingPairingRequests.listen(_onPairingRequest);
    _syncApplySubscription = ref.read(syncServiceProvider).applyEvents.listen(_onSyncApplied);
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) ref.invalidate(nowProvider);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _spaceCloseTimer?.cancel();
    _pairingSubscription?.cancel();
    _syncApplySubscription?.cancel();
    _swap.dispose();
    _spaces.dispose();
    _sideSearch.dispose();
    _sideSearchFocus.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshTimeZoneAndSchedule();
  }

  Future<void> _bootstrap() async {
    if (!mounted) return;
    final notifications = ref.read(notificationServiceProvider);
    notifications.onOpenEntry = _openEntry;
    notifications.onAction = _handleNotificationAction;
    final pending = notifications.takePendingEntry();
    if (pending != null) await _openEntry(pending.$1, pending.$2);
    final pendingAction = notifications.takePendingAction();
    if (pendingAction != null) {
      await _handleNotificationAction(pendingAction.$1, pendingAction.$2, pendingAction.$3);
    }
    if (!mounted) return;
    await ref.read(reminderCoordinatorProvider).reschedule();
    ref.read(timeGuardProvider).start();
    await ref.read(serviceCoordinatorProvider).apply(ref.read(settingsProvider));
    ref.read(soundControllerProvider).preload();
    await _updateHomeWidget();
    unawaited(_runAutoBackup());
  }

  Future<void> _refreshTimeZoneAndSchedule() async {
    // A process that slept across midnight still holds yesterday in
    // `nowProvider` until the minute timer ticks, so refresh the clock first.
    ref.invalidate(nowProvider);
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      if (isKnownTimeZone(info.identifier)) {
        ref.read(deviceTimeZoneProvider.notifier).set(info.identifier);
      }
    } catch (_) {
      // Keep the last known zone when the platform lookup is unavailable.
    }
    if (!mounted) return;
    await ref.read(reminderCoordinatorProvider).reschedule();
    await ref.read(timeGuardProvider).rebuild();
    final settings = ref.read(settingsProvider);
    await ref.read(serviceCoordinatorProvider).apply(settings);
    if (settings.onlineEnabled && settings.syncEnabled) {
      await ref.read(syncServiceProvider).refresh();
    }
    await _updateHomeWidget();
    unawaited(_runAutoBackup());
  }

  Future<void> _onSyncApplied(SyncApplyResult result) async {
    if (!mounted) return;
    try {
      final entities = result.changedEntities;
      if (entities.contains('setting')) {
        await ref.read(settingsProvider.notifier).reload();
      }
      const reminderEntities = {
        'entry',
        'reminder',
        'shiftPattern',
        'shiftSlot',
        'shiftException',
        'completion',
        'shiftChecklistCompletion',
      };
      if (entities.any(reminderEntities.contains)) {
        await ref.read(reminderCoordinatorProvider).reschedule();
      }
      if (entities.contains('timeEntry')) {
        await ref.read(timeGuardProvider).rebuild();
      }
      await _updateHomeWidget();
    } catch (error) {
      debugPrint('Sync side effects failed: $error');
    }
  }

  Future<void> _runAutoBackup() async {
    final settings = ref.read(settingsProvider);
    if (!settings.autoBackupEnabled) return;
    try {
      await ref.read(autoBackupServiceProvider).runIfDue(enabled: true, keep: settings.autoBackupKeep);
    } catch (error) {
      debugPrint('Auto backup failed: $error');
    }
  }

  Future<void> _updateHomeWidget() async {
    if (!mounted) return;
    try {
      await ref.read(homeWidgetRefreshProvider).refresh();
    } catch (error) {
      debugPrint('Home widget update failed: $error');
    }
  }

  Future<void> _openEntry(String id, LocalDate? date) async {
    final entry = await ref.read(repositoryProvider).readEntry(id);
    if (entry == null || !mounted) return;
    final spaces = ref.read(spacesProvider).value ?? fallbackSpaces;
    await showEntryEditor(context, entry: entry, initialDate: date ?? entry.date, spaces: spaces);
  }

  Future<void> _handleNotificationAction(String actionId, String entryId, LocalDate? date) async {
    final repository = ref.read(repositoryProvider);
    final entry = await repository.readEntry(entryId);
    if (entry == null || entry.deletedAt != null) return;
    // Imported entries are read-only. A notification action that arrives late
    // must be ignored, not thrown as an unhandled error.
    if (entry.readOnly) return;
    final timeZone = ref.read(deviceTimeZoneProvider);
    final today = localDateAt(ref.read(nowProvider), timeZone);

    if (actionId == NotificationService.completeAction) {
      if (entry.isMaintenance) {
        await repository.completeMaintenanceEntry(entryId, today);
      } else if (entry.recurrence != null && date != null) {
        await repository.setOccurrenceCompleted(entryId, date, true);
      } else {
        await repository.setEntryStatus(entryId, EntryStatus.done);
      }
      await ref.read(reminderCoordinatorProvider).reschedule();
      await _updateHomeWidget();
      return;
    }

    if (actionId == NotificationService.snoozeAction) {
      final occurrenceDate = date ?? today;
      await ref
          .read(notificationServiceProvider)
          .scheduleSnooze(
            notificationId: notificationIdFor(entryId, 'snooze', occurrenceDate.key),
            entryId: entryId,
            date: occurrenceDate,
            title: entry.title,
            body: entry.notes,
            fireAt: ref.read(clockProvider)().toUtc().add(const Duration(minutes: 10)),
          );
    }
  }

  Future<void> _onPairingRequest(PairingRequest request) async {
    if (!mounted || !request.pending || _pairingDialogOpen) return;
    _pairingDialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PairingApprovalDialog(request: request),
      );
    } finally {
      _pairingDialogOpen = false;
    }
  }

  void _selectTab(int value, {bool closeSpaces = true}) {
    if (closeSpaces && _spacesOpen) _closeSpaces();
    if (value == _index) return;
    ref.read(soundControllerProvider).play(UiSound.nav);
    setState(() => _index = value);
    if (!MediaQuery.disableAnimationsOf(context)) _swap.forward(from: 0);
  }

  /// Whether the shell is drawing the phone layout.
  bool get _reducedMotion => MediaQuery.disableAnimationsOf(context) || context.style.performanceMode;

  /// Index of the phone slot that owns the current destination.
  int get _phoneSlot {
    final showStats = ref.read(settingsProvider).statsInMobileTabs;
    return phoneSlotFor(shellDestinations[_index].id, showStats: showStats);
  }

  /// The phone bar's Spaces slot is a second level: tapping it opens the
  /// shelf; tapping it again (or tapping outside) closes it.
  void _selectPhoneSlot(int slot) {
    if (slot == phoneSpacesSlot) {
      _toggleSpaces();
      return;
    }
    final showStats = ref.read(settingsProvider).statsInMobileTabs;
    _selectTab(phoneSlotsFor(showStats)[slot].first.index);
  }

  void _toggleSpaces() {
    if (_spacesOpen) {
      _closeSpaces();
      return;
    }
    final current = shellDestinations[_index].id;
    final onSpace = spaceIdFor(current) != null;
    if (!onSpace) {
      final spaceId = ref.read(viewerSpaceProvider);
      _selectTab(spaceDestination(spaceId).index);
    } else {
      ref.read(soundControllerProvider).play(UiSound.nav);
    }
    _openSpaces();
  }

  void _openSpaces() {
    _spaceCloseTimer?.cancel();
    setState(() => _spacesOpen = true);
    if (_reducedMotion) {
      _spaces.value = 1;
    } else {
      _spaces.forward(from: 0);
    }
  }

  void _closeSpaces() {
    _spaceCloseTimer?.cancel();
    if (!_spacesOpen) return;
    setState(() => _spacesOpen = false);
    if (_reducedMotion) {
      _spaces.value = 0;
    } else {
      _spaces.reverse();
    }
  }

  void _selectSpace(String spaceId) {
    ref.read(viewerSpaceProvider.notifier).select(spaceId);
    final destination = spaceDestination(spaceId);
    if (shellDestinations[_index].id != destination) {
      _selectTab(destination.index, closeSpaces: false);
    } else {
      ref.read(soundControllerProvider).play(UiSound.nav);
    }
    // Let the shelf's lens land before the shelf leaves.
    _spaceCloseTimer?.cancel();
    _spaceCloseTimer = Timer(const Duration(milliseconds: 130), () {
      if (mounted) _closeSpaces();
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    ref.listen<AppSettings>(settingsProvider, (previous, next) {
      final becameEnabled = next.soundsEnabled && previous?.soundsEnabled != true;
      final packChanged = next.soundsEnabled && previous?.soundPack != next.soundPack;
      if (becameEnabled || packChanged) ref.read(soundControllerProvider).preload();
      if (previous?.statsInMobileTabs == true &&
          !next.statsInMobileTabs &&
          shellDestinations[_index].id == ShellDestination.stats) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _index = ShellDestination.today.index);
        });
      }
    });
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final showStatsInMobileTabs = settings.statsInMobileTabs;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): _openSearch,
        for (var index = 0; index < sidebarDestinations.length; index++)
          SingleActivator(LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + index), control: true): () =>
              _selectTab(sidebarDestinations[index].id.index),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: AppBackground(
            style: settings.backgroundStyle,
            customColor: Color(settings.backgroundCustomColor),
            performanceMode: settings.performanceMode,
            child: SafeArea(
              // The phone stage runs under the status bar so the header's edge
              // blur can start at the physical top, as in the reference shell.
              // The stage re-publishes the inset as part of its clearance.
              top: false,
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final desktop = constraints.maxWidth >= 900;
                  if (desktop && _spacesOpen) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _closeSpaces();
                    });
                  }
                  // Ignore stale internal indices after layout changes; the
                  // listener above also resets Stats when its bar slot is off.
                  if (!showStatsInMobileTabs &&
                      shellDestinations[_index].id == ShellDestination.stats &&
                      !desktop) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) setState(() => _index = ShellDestination.today.index);
                    });
                  }
                  final content = _shellContent(context, spaces, desktop);
                  if (!desktop) return content;
                  final rail = _SideRail(
                    selectedId: shellDestinations[_index].id,
                    items: sidebarDestinations,
                    settings: settings,
                    searchController: _sideSearch,
                    searchFocus: _sideSearchFocus,
                    onSearchSubmitted: _submitSideSearch,
                    filterCount: ref.watch(tagFilterProvider).length,
                    onSelected: _selectTab,
                    onAdd: () => showEntryEditor(context, spaces: spaces),
                    onSettings: _openSettings,
                    onFilter: () => showTagFilterSheet(context),
                  );
                  return Row(
                    children: settings.navSide == SundialNavSide.right
                        ? [Expanded(child: content), rail]
                        : [rail, Expanded(child: content)],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Height of the phone header. It is chrome floating over the page, not a
  /// layout row: the stage publishes it as top padding so a tab's first row
  /// clears it, while scrolled content runs behind the blur.
  static const double _mobileHeaderHeight = 64;

  Widget _shellContent(BuildContext context, List<Space> spaces, bool desktop) {
    final body = FadeThrough(
      animation: _swap,
      child: IndexedStack(
        index: _index,
        children: const [
          SundialContentPane(child: TodayScreen()),
          SundialContentPane(child: SpaceOverviewPage(spaceId: 'work')),
          SundialContentPane(child: SpaceOverviewPage(spaceId: 'home')),
          SundialContentPane(child: SpaceOverviewPage(spaceId: 'personal')),
          // Plan is a canvas: the month and week grids use the full width.
          PlanPage(),
          SundialContentPane(child: JournalPage()),
          SundialContentPane(child: StatsPage()),
          SundialContentPane(child: FinanceHubPage()),
        ],
      ),
    );
    if (!desktop) {
      final media = MediaQuery.of(context);
      final topInset = media.padding.top;
      final spaceId = ref.watch(viewerSpaceProvider);
      final dotColor = _spaceOrFallback(spaces, spaceId).colorValue;
      final stage = SundialNavStage(
        header: _mobileHeader(context, spaces, topInset),
        headerHeight: topInset + _mobileHeaderHeight,
        navBar: SundialNavBar(
          index: _phoneSlot,
          onSelected: _selectPhoneSlot,
          items: _phoneNavItems(context, ref.read(settingsProvider).statsInMobileTabs),
          dots: {phoneSpacesSlot: Color(dotColor)},
        ),
        child: body,
      );
      return PopScope<void>(
        canPop: !_spacesOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _spacesOpen) _closeSpaces();
        },
        child: Stack(
          children: [
            stage,
            // Tapping anywhere above the bar dismisses the shelf. The barrier
            // stops at the bar's top edge so the Spaces slot can toggle it.
            if (_spacesOpen)
              Positioned.fill(
                bottom: SundialNavBar.height + SundialNavBar.bottomGap + media.padding.bottom,
                child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _closeSpaces),
              ),
            _spacesShelfLayer(media, spaces, spaceId, ref.read(settingsProvider).statsInMobileTabs),
          ],
        ),
      );
    }
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 16, 6),
          child: Row(children: [Spacer()]),
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _mobileHeader(BuildContext context, List<Space> spaces, double topInset) {
    final l10n = context.l10n;
    final c = context.mc;
    final style = context.style;
    final filterCount = ref.watch(tagFilterProvider).length;
    final height = topInset + _mobileHeaderHeight;
    final row = Row(
      children: [
        Expanded(
          child: Text(
            l10n.appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SundialType.headline(21, color: c.text),
          ),
        ),
        SundialAddButton(
          tooltip: l10n.addEntry,
          size: 36,
          onTap: () => showEntryEditor(context, spaces: spaces),
        ),
        const SizedBox(width: 4),
        GlassIconButton(icon: Icons.search, tooltip: l10n.search, onTap: _openSearch, flat: true),
        GlassIconButton(
          icon: filterCount > 0 ? Icons.filter_alt : Icons.filter_alt_outlined,
          tooltip: l10n.filterByTag,
          onTap: () => showTagFilterSheet(context),
          flat: true,
          badge: filterCount == 0 ? null : _FilterBadge(count: filterCount),
        ),
        GlassIconButton(
          icon: Icons.settings_outlined,
          tooltip: l10n.settings,
          onTap: _openSettings,
          flat: true,
        ),
      ],
    );
    if (style.isLiquid) {
      return SizedBox(
        height: height,
        child: Padding(
          padding: EdgeInsets.fromLTRB(10, topInset + 6, 10, 2),
          child: glass.GlassSurface(
            spec: glass.liquidGlassSpec(context, floating: true),
            radius: 26,
            blur: 16,
            padding: const EdgeInsets.fromLTRB(18, 0, 6, 0),
            child: row,
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The header is the reference shell's frosted edge, not a bar with a
          // bottom border: the page runs all the way up and dissolves into it.
          EdgeBlur(height: height, sigma: 14, blur: !style.performanceMode),
          Padding(padding: EdgeInsets.fromLTRB(18, topInset + 10, 16, 14), child: row),
        ],
      ),
    );
  }

  void _openSettings() {
    playUiSound(context, UiSound.open);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
  }

  void _openSearch() {
    if (MediaQuery.sizeOf(context).width >= 900) {
      _sideSearchFocus.requestFocus();
      return;
    }
    playUiSound(context, UiSound.open);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SearchPage()));
  }

  void _submitSideSearch(String value) {
    final query = value.trim();
    if (query.isEmpty) return;
    _sideSearchFocus.unfocus();
    playUiSound(context, UiSound.open);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SearchPage(initialQuery: query)));
  }

  /// Phone bottom-bar items, derived from [phoneSlotsFor] so the bar order
  /// and the slot mapping can never disagree.
  List<SundialNavItem> _phoneNavItems(BuildContext context, bool showStats) {
    final l10n = context.l10n;
    SundialNavItem itemFor(ShellDestination destination) {
      final spec = shellDestinations[destination.index];
      return (icon: spec.icon, selectedIcon: spec.selectedIcon, label: _label(context, destination));
    }

    return [
      for (final slot in phoneSlotsFor(showStats))
        if (slot.length == 1)
          itemFor(slot.first)
        else
          (icon: spacesTabIcon, selectedIcon: spacesTabSelectedIcon, label: l10n.spacesTab),
    ];
  }

  /// The spaces in shelf order, falling back to the seeded rows when the
  /// spaces stream has not delivered yet.
  List<Space> _orderedSpaces(List<Space> spaces) => [
    for (final id in spaceShelfOrder) _spaceOrFallback(spaces, id),
  ];

  static Space _spaceOrFallback(List<Space> spaces, String id) => spaces.firstWhere(
    (space) => space.id == id,
    orElse: () => fallbackSpaces.firstWhere((space) => space.id == id),
  );

  Widget _spacesShelfLayer(MediaQueryData media, List<Space> spaces, String spaceId, bool showStats) {
    // The stage insets the bar by 8 dp on each side; the slot geometry matches
    // SundialNavBar so the caret lands on the Spaces slot at any width.
    final shelfWidth = media.size.width - 16;
    final slotCount = phoneSlotsFor(showStats).length;
    final slot = (shelfWidth - SundialNavBar.shelfPadding * 2) / slotCount;
    final caretX = SundialNavBar.shelfPadding + slot * (phoneSpacesSlot + 0.5);
    final bottom = SundialNavBar.bottomGap + media.padding.bottom + SundialNavBar.height + SpacesShelf.gap;
    return Positioned(
      left: 8,
      bottom: bottom,
      width: SpacesShelf.width,
      height: SpacesShelf.height,
      child: IgnorePointer(
        ignoring: !_spacesOpen,
        child: ExcludeSemantics(
          excluding: !_spacesOpen,
          child: AnimatedBuilder(
            animation: _spaces,
            builder: (context, child) {
              final t = Curves.easeOutCubic.transform(_spaces.value);
              return Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, (1 - t) * 10),
                  child: Transform.scale(
                    scale: 0.94 + 0.06 * t,
                    alignment: Alignment((caretX / SpacesShelf.width) * 2 - 1, 1),
                    child: child,
                  ),
                ),
              );
            },
            child: SpacesShelf(
              spaces: _orderedSpaces(spaces),
              selectedSpaceId: spaceId,
              onSelected: _selectSpace,
              caretX: caretX,
            ),
          ),
        ),
      ),
    );
  }

  static String _label(BuildContext context, ShellDestination label) => switch (label) {
    ShellDestination.today => context.l10n.todayTab,
    ShellDestination.work => context.l10n.workTab,
    ShellDestination.home => context.l10n.homeTab,
    ShellDestination.personal => context.l10n.personalTab,
    ShellDestination.plan => context.l10n.planTab,
    ShellDestination.journal => context.l10n.journalTab,
    ShellDestination.stats => context.l10n.statsTab,
    ShellDestination.finance => context.l10n.financeTab,
  };
}

/// The tag-filter count, shared by the phone header and the desktop rail.
class _FilterBadge extends StatelessWidget {
  const _FilterBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(SundialRadii.xs)),
      child: Text('$count', style: SundialType.label(9, color: c.onAccent)),
    );
  }
}

class _SideRail extends StatelessWidget {
  const _SideRail({
    required this.selectedId,
    required this.items,
    required this.settings,
    required this.searchController,
    required this.searchFocus,
    required this.onSearchSubmitted,
    required this.filterCount,
    required this.onSelected,
    required this.onAdd,
    required this.onSettings,
    required this.onFilter,
  });

  final ShellDestination selectedId;
  final List<ShellDestinationSpec> items;
  final AppSettings settings;
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final ValueChanged<String> onSearchSubmitted;
  final int filterCount;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;
  final VoidCallback onSettings;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final l10n = context.l10n;
    return SundialSidebar(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
            child: Row(
              children: [
                const SundialLogo(size: 38),
                const SizedBox(width: 10),
                Text(l10n.appName, style: SundialType.headline(20, color: c.text)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SundialSearchField(
              controller: searchController,
              focusNode: searchFocus,
              hint: l10n.search,
              onChanged: (_) {},
              onSubmitted: onSearchSubmitted,
              trailing: SundialSearchAction(
                icon: filterCount > 0 ? Icons.filter_alt : Icons.filter_alt_outlined,
                tooltip: l10n.filterByTag,
                selected: filterCount > 0,
                onTap: onFilter,
                badge: filterCount == 0 ? null : _FilterBadge(count: filterCount),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: SundialSidebarList(
              children: [
                for (var itemIndex = 0; itemIndex < items.length; itemIndex++)
                  SundialSidebarItem(
                    icon: items[itemIndex].icon,
                    selectedIcon: items[itemIndex].selectedIcon,
                    title: _AppShellState._label(context, items[itemIndex].id),
                    selected: items[itemIndex].id == selectedId,
                    onTap: () => onSelected(items[itemIndex].id.index),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 19),
                label: Text(l10n.addEntry),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
            child: SundialSidebarItem(
              icon: Icons.settings_outlined,
              selectedIcon: Icons.settings,
              title: l10n.settings,
              onTap: onSettings,
            ),
          ),
        ],
      ),
    );
  }
}
