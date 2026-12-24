import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../features/backup/auto_backup_service.dart';
import '../features/backup/backup_service.dart';
import '../features/finance/capture/receipt_store.dart';
import '../features/home_widget/home_widget_refresh.dart';
import '../features/home_widget/home_widget_service.dart';
import '../features/mcp/mcp_server.dart';
import '../features/sync/identity_service.dart';
import '../features/sync/lan_client.dart';
import '../features/sync/lan_server.dart';
import '../features/sync/peer_discovery.dart';
import '../features/sync/sync_debug_models.dart';
import '../features/sync/sync_engine.dart';
import '../features/sync/sync_store.dart';
import '../features/sync/sync_service.dart';
import '../models/date_range.dart';
import '../models/finance.dart';
import '../models/finance_recurring.dart';
import '../models/home_item.dart';
import '../models/home_reference.dart';
import '../models/journal_entry.dart';
import '../models/maintenance_log.dart';
import '../models/time_entry.dart';
import '../models/local_identity.dart';
import '../models/paired_device.dart';
import '../models/shopping_item.dart';
import '../models/shift_checklist.dart';
import '../models/app_settings.dart';
import '../state/settings_controller.dart';
import '../services/app_database.dart';
import '../services/background_sync.dart';
import '../services/finance_repository.dart';
import '../services/fx_rate_service.dart';
import '../services/notification_service.dart';
import '../services/planner_repository.dart';
import '../services/reminder_coordinator.dart';
import '../services/time_session_guard.dart';

/// Overridden in `main()` with the opened database.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw StateError('databaseProvider must be overridden');
});

/// The device's IANA timezone. Overridden in `main()` from the platform and
/// refreshed on app resume when the system zone changes.
class DeviceTimeZoneController extends Notifier<String> {
  DeviceTimeZoneController({this.initial = 'UTC'});

  final String initial;

  @override
  String build() => initial;

  void set(String value) {
    if (isKnownTimeZone(value) && value != state) state = value;
  }
}

final deviceTimeZoneProvider = NotifierProvider<DeviceTimeZoneController, String>(
  DeviceTimeZoneController.new,
);

/// Wall clock for screens and tests. Override in tests to keep dates stable.
final nowProvider = Provider<DateTime>((ref) => DateTime.now());

/// A clock for services that need the current instant when they run.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Overridden in `main()` with the initialised notification plugin.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  throw StateError('notificationServiceProvider must be overridden');
});

final reminderCoordinatorProvider = Provider<ReminderCoordinator>(
  (ref) => ReminderCoordinator(
    repository: ref.watch(repositoryProvider),
    notifications: ref.watch(notificationServiceProvider),
    deviceTimeZone: ref.watch(deviceTimeZoneProvider),
    clock: ref.watch(clockProvider),
    settings: ref.watch(settingsProvider),
  ),
);

/// Runaway-warning and midnight-pause guardrail for running sessions.
final timeGuardProvider = Provider<TimeSessionGuard>((ref) {
  final guard = TimeSessionGuard(
    repository: ref.watch(repositoryProvider),
    notifications: ref.watch(notificationServiceProvider),
    settings: () => ref.read(settingsProvider),
    deviceTimeZone: () => ref.read(deviceTimeZoneProvider),
    clock: ref.read(clockProvider),
  );
  ref.onDispose(guard.dispose);
  return guard;
});

final repositoryProvider = Provider<PlannerRepository>(
  (ref) => PlannerRepository(ref.watch(databaseProvider)),
);

final financeRepositoryProvider = Provider<FinanceRepository>(
  (ref) => FinanceRepository(ref.watch(databaseProvider)),
);

/// Content-addressed receipt storage. Overridden in tests with a temp folder.
final receiptStoreProvider = Provider<ReceiptStore>((ref) => ReceiptStore());

/// Count and bytes currently stored by [receiptStoreProvider]. Invalidated
/// after delete-all so the Settings row reflects the cleared folder.
final receiptUsageProvider = FutureProvider<ReceiptUsage>((ref) => ref.watch(receiptStoreProvider).usage());

final fxRateClientProvider = Provider<FxRateClient>((ref) => FrankfurterFxClient());

final fxRateServiceProvider = Provider<FxRateService>(
  (ref) => FxRateService(ref.watch(databaseProvider), ref.watch(fxRateClientProvider)),
);

/// Every cached rate row (provider and manual), newest first per pair.
/// Invalidated after refresh, clear-cache and manual-rate edits.
final fxRatesProvider = FutureProvider<List<FxRateEntry>>(
  (ref) => ref.watch(databaseProvider).readAllFxRates(),
);

/// One conversion lookup for a pair and date.
typedef FxPairQuery = ({String base, String quote, LocalDate date});

/// Resolves a rate only when the user enabled exchange rates and online
/// functionalities. Missing rates resolve to null and render as an em dash —
/// the hub never invents a number and never fails because a rate is absent.
final fxResolutionProvider = FutureProvider.family<FxResolution?, FxPairQuery>((ref, query) async {
  final settings = ref.watch(settingsProvider);
  if (!settings.financeFxEnabled || !settings.onlineEnabled) return null;
  if (query.base.toUpperCase() == query.quote.toUpperCase()) return null;
  try {
    return await ref
        .watch(fxRateServiceProvider)
        .resolve(base: query.base, quote: query.quote, date: query.date, allowNetwork: true);
  } on FxNetworkException {
    return null;
  } on FxUnsupportedPairException {
    return null;
  }
});

final financeAccountsProvider = StreamProvider<List<FinanceAccount>>(
  (ref) => ref.watch(financeRepositoryProvider).watchAccounts(),
);

final financeBalancesProvider = StreamProvider<Map<String, int>>(
  (ref) => ref.watch(financeRepositoryProvider).watchBalances(),
);

/// Per-currency income and spending totals for the local calendar month of
/// `nowProvider`. Transfers and soft-deleted rows are excluded in the query;
/// the hub converts or falls back to per-currency rows the same way it does
/// for balances.
final financeMonthTotalsProvider = StreamProvider<FinanceMonthTotals>((ref) {
  final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
  final start = LocalDate(today.year, today.month, 1);
  final end = LocalDate(today.year, today.month, today.daysInMonth);
  return ref.watch(financeRepositoryProvider).watchMonthTotals(start: start, end: end);
});

final financeCategoriesProvider = StreamProvider<List<FinanceCategory>>(
  (ref) => ref.watch(financeRepositoryProvider).watchCategories(),
);

/// Ledger rows for one account, newest first. The cap matches the account
/// detail list; older rows stay in the database for reports and future paging.
final financeTransactionsProvider = StreamProvider.family<List<FinanceTransaction>, String>(
  (ref, accountId) =>
      ref.watch(financeRepositoryProvider).watchTransactions(accountId: accountId, limit: 100),
  isAutoDispose: true,
);

Future<void> _seedFinanceDefaults(Ref ref) async {
  try {
    await ref.read(financeRepositoryProvider).ensureDefaults();
  } catch (_) {
    // Seeding is idempotent. A failure must not block or crash the first frame;
    // the next Finance open retries.
  }
}

/// Watched by the Finance hub so the default categories are seeded once per
/// provider container without delaying the first frame.
final financeSeedProvider = Provider<void>((ref) {
  unawaited(_seedFinanceDefaults(ref));
});

/// All recurring templates, paused ones included so the list can show them
/// dimmed and the editor can revive them.
final financeRecurringProvider = StreamProvider<List<FinanceRecurring>>(
  (ref) => ref.watch(financeRepositoryProvider).watchRecurring(includeInactive: true),
);

/// Upcoming obligations around today. The lower bound keeps recently overdue
/// rows in view; the upper bound matches the materialised horizon.
final financeUpcomingOccurrencesProvider = StreamProvider<List<FinanceOccurrence>>((ref) {
  final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
  return ref
      .watch(financeRepositoryProvider)
      .watchOccurrences(
        start: today.addDays(-30),
        end: today.addDays(120),
        statuses: const {FinanceOccurrenceStatus.upcoming},
      );
});

/// Every occurrence of one template, used by the payment sheet to hint the
/// last amount paid for a variable bill.
final financeRecurringOccurrencesProvider = StreamProvider.family<List<FinanceOccurrence>, String>(
  (ref, recurringId) => ref.watch(financeRepositoryProvider).watchOccurrences(recurringId: recurringId),
  isAutoDispose: true,
);

/// Auto-posted occurrences near today. Today filters these to the rows whose
/// posting time falls on the viewer's current date.
final financeAutoPostedTodayProvider = StreamProvider<List<FinanceOccurrence>>((ref) {
  final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
  return ref
      .watch(financeRepositoryProvider)
      .watchOccurrences(
        start: today.addDays(-400),
        end: today,
        statuses: const {FinanceOccurrenceStatus.autoPosted},
      );
});

Future<void> _maintainFinance(Ref ref) async {
  try {
    final repository = ref.read(financeRepositoryProvider);
    final now = ref.read(nowProvider);
    final today = localDateAt(now, ref.read(deviceTimeZoneProvider));
    final stamp = now.toUtc();
    await repository.generateOccurrencesForMaintenance(today: today, now: stamp);
    await repository.autoPostDue(today: today, now: stamp);
  } catch (_) {
    // Best-effort housekeeping: the next Finance open retries and the UI keeps
    // working from whatever rows already exist.
  }
}

/// Watched by the Finance hub and Today. Opening either materialises the
/// rolling horizon once per provider container and posts due automatic
/// templates off the first frame.
final financeMaintenanceProvider = Provider<void>((ref) {
  unawaited(_maintainFinance(ref));
});

final spacesProvider = StreamProvider<List<Space>>((ref) => ref.watch(repositoryProvider).watchSpaces());

/// Families keyed by a view range, a date or a row id are auto-disposed. A
/// keep-alive family keeps one Drift subscription and one expanded result per
/// month the user ever visited, and every write refreshes all of them.
final contextsProvider = StreamProvider.family<List<PlannerContext>, String?>(
  (ref, spaceId) => ref.watch(repositoryProvider).watchContexts(spaceId: spaceId),
  isAutoDispose: true,
);

final projectsProvider = StreamProvider.family<List<Project>, String?>(
  (ref, spaceId) => ref.watch(repositoryProvider).watchProjects(spaceId: spaceId),
  isAutoDispose: true,
);

final contextProjectsProvider = StreamProvider.family<List<Project>, String>(
  (ref, contextId) => ref.watch(repositoryProvider).watchProjects(contextId: contextId),
  isAutoDispose: true,
);

final habitsProvider = StreamProvider.family<List<Habit>, String?>(
  (ref, spaceId) => ref.watch(repositoryProvider).watchHabits(spaceId: spaceId),
  isAutoDispose: true,
);

final habitCompletionsProvider = StreamProvider<Map<String, HabitCompletions>>(
  (ref) => ref.watch(repositoryProvider).watchHabitCompletions(),
);

final openEntriesProvider = StreamProvider.family<List<Entry>, LocalDate>((ref, until) {
  final filter = ref.watch(tagFilterProvider);
  final knownTags = ref.watch(tagsProvider).value;
  return ref.watch(repositoryProvider).watchOpenEntries(until).map((items) {
    final active = knownTags == null ? filter : filter.intersection(knownTags.map((tag) => tag.id).toSet());
    if (active.isEmpty) return items;
    return items.where((item) => item.tagIds.any(active.contains)).toList();
  });
}, isAutoDispose: true);

final entryCompletionsProvider = StreamProvider<Map<String, Set<LocalDate>>>(
  (ref) => ref.watch(repositoryProvider).watchEntryCompletions(),
);

/// Undated entries completed on the viewer's current day. Today's "Done today"
/// section is the home for completed work that has no date to sit on.
final undatedCompletedProvider = StreamProvider.family<List<Entry>, LocalDate>((ref, day) {
  final zone = ref.watch(deviceTimeZoneProvider);
  final start = instantAt(day, 0, zone).toUtc();
  final end = instantAt(day.addDays(1), 0, zone).toUtc();
  return ref.watch(repositoryProvider).watchUndatedCompletedBetween(start, end);
}, isAutoDispose: true);

final undatedCompletedRangeProvider = StreamProvider.family<List<Entry>, DateRange>((ref, range) {
  final zone = ref.watch(deviceTimeZoneProvider);
  final start = instantAt(range.start, 0, zone).toUtc();
  final end = instantAt(range.end.addDays(1), 0, zone).toUtc();
  return ref.watch(repositoryProvider).watchUndatedCompletedBetween(start, end);
}, isAutoDispose: true);

final entryTimeProvider = StreamProvider.family<List<TimeEntry>, String>(
  (ref, entryId) => ref.watch(repositoryProvider).watchTimeEntriesForEntry(entryId),
  isAutoDispose: true,
);

final timeEntriesRangeProvider = StreamProvider.family<List<TimeEntry>, ({DateTime start, DateTime end})>(
  (ref, range) => ref.watch(repositoryProvider).watchTimeEntriesBetween(range.start, range.end),
  isAutoDispose: true,
);

/// Entries referenced by tracked sessions, even when they are outside the
/// visible occurrence range. Reports use this so totals always reconcile.
final trackedEntriesProvider = FutureProvider.family<Map<String, Entry>, ({DateTime start, DateTime end})>((
  ref,
  range,
) async {
  final sessions = await ref.watch(timeEntriesRangeProvider(range).future);
  final ids = {for (final session in sessions) session.entryId};
  return ref.watch(repositoryProvider).readEntriesByIds(ids);
}, isAutoDispose: true);

final tagsProvider = StreamProvider<List<Tag>>((ref) => ref.watch(repositoryProvider).watchTags());

/// Journal rows for one visible range. The list is auto-disposed with the
/// screen, like the calendar's range families.
final journalRangeProvider = StreamProvider.family<List<JournalEntry>, DateRange>((ref, range) {
  return ref.watch(repositoryProvider).watchJournalEntries(start: range.start, end: range.end);
}, isAutoDispose: true);

/// Memories from the same month and day in earlier years. Watching the live
/// journal keeps this card fresh after a local save or a synced pull.
final journalOnThisDayProvider = StreamProvider.family<List<JournalEntry>, LocalDate>((ref, date) {
  return ref.watch(repositoryProvider).watchJournalEntries().map((entries) {
    final monthDay = date.key % 10000;
    final matches = [
      for (final entry in entries)
        if (entry.date.key < date.key && entry.date.key % 10000 == monthDay) entry,
    ]..sort((a, b) => b.date.key.compareTo(a.date.key));
    return matches.take(5).toList();
  });
}, isAutoDispose: true);

final homeItemsProvider = StreamProvider<List<HomeItem>>(
  (ref) => ref.watch(repositoryProvider).watchHomeItems(),
);

final shoppingItemsProvider = StreamProvider<List<ShoppingItem>>(
  (ref) => ref.watch(repositoryProvider).watchShoppingItems(),
);

final homeCategoriesProvider = StreamProvider<List<HomeCategory>>(
  (ref) => ref.watch(repositoryProvider).watchHomeCategories(),
);

final homeLocationsProvider = StreamProvider<List<HomeLocation>>(
  (ref) => ref.watch(repositoryProvider).watchHomeLocations(),
);

final homeUnitsProvider = StreamProvider<List<HomeUnit>>(
  (ref) => ref.watch(repositoryProvider).watchHomeUnits(),
);

final maintenanceLogsProvider = StreamProvider.family<List<MaintenanceLog>, String>(
  (ref, entryId) => ref.watch(repositoryProvider).watchMaintenanceLogs(entryId),
  isAutoDispose: true,
);

/// Open home gadgets regardless of how far their next due date is.
final maintenanceEntriesProvider = StreamProvider<List<Entry>>((ref) {
  final now = ref.watch(nowProvider);
  final timeZone = ref.watch(deviceTimeZoneProvider);
  final today = localDateAt(now, timeZone);
  return ref
      .watch(repositoryProvider)
      .watchOpenEntries(today.addDays(3650))
      .map((entries) => entries.where((entry) => entry.isMaintenance).toList());
});

final backupServiceProvider = Provider<BackupService>((ref) => BackupService(ref.watch(databaseProvider)));

final autoBackupServiceProvider = Provider<AutoBackupService>(
  (ref) => AutoBackupService(ref.watch(backupServiceProvider)),
);

final homeWidgetServiceProvider = Provider<HomeWidgetService>((ref) => HomeWidgetService());

/// Shared by the app shell and MCP write callbacks. The closures read the
/// latest providers instead of capturing settings from when the service was
/// created, and become no-ops once the provider scope is gone.
final homeWidgetRefreshProvider = Provider<HomeWidgetRefresh>((ref) {
  return HomeWidgetRefresh(
    repository: ref.watch(repositoryProvider),
    widgetService: ref.watch(homeWidgetServiceProvider),
    deviceTimeZone: () {
      if (!ref.mounted) return 'UTC';
      return ref.read(deviceTimeZoneProvider);
    },
    settings: () {
      if (!ref.mounted) return const AppSettings();
      return ref.read(settingsProvider);
    },
    clock: ref.read(clockProvider),
  );
});

class TagFilterController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void toggle(String tagId) {
    state = state.contains(tagId) ? (state.toSet()..remove(tagId)) : (state.toSet()..add(tagId));
  }

  void clear() => state = const <String>{};
}

final tagFilterProvider = NotifierProvider<TagFilterController, Set<String>>(TagFilterController.new);

/// Which space the phone's single Spaces destination is showing.
///
/// Session-scoped: the desktop rail lists all three spaces directly, and the
/// phone shelf reopens on the last space picked while the app is running.
class ViewerSpaceController extends Notifier<String> {
  @override
  String build() => 'work';

  void select(String spaceId) => state = spaceId;
}

final viewerSpaceProvider = NotifierProvider<ViewerSpaceController, String>(ViewerSpaceController.new);

/// Used only if a screen is built before the first space stream arrives.
/// The app seeds these rows on first launch.
const fallbackSpaces = <Space>[
  Space(id: 'personal', name: 'Personal', colorValue: 0xFFB07D5C, position: 0),
  Space(id: 'work', name: 'Work', colorValue: 0xFF4A6FA5, position: 1),
  Space(id: 'home', name: 'Home', colorValue: 0xFF5B7F6B, position: 2),
];

final entriesProvider = StreamProvider.family<List<EntryOccurrence>, DateRange>((ref, range) {
  final timeZone = ref.watch(deviceTimeZoneProvider);
  final filter = ref.watch(tagFilterProvider);
  final knownTags = ref.watch(tagsProvider).value;
  return ref.watch(repositoryProvider).watchEntries(range.start, range.end, timeZone).map((items) {
    final active = knownTags == null ? filter : filter.intersection(knownTags.map((tag) => tag.id).toSet());
    if (active.isEmpty) return items;
    return items.where((item) => item.entry.tagIds.any(active.contains)).toList();
  });
}, isAutoDispose: true);

final shiftsProvider = StreamProvider.family<List<ShiftOccurrence>, DateRange>((ref, range) {
  final timeZone = ref.watch(deviceTimeZoneProvider);
  final filter = ref.watch(tagFilterProvider);
  final knownTags = ref.watch(tagsProvider).value;
  return ref.watch(repositoryProvider).watchShifts(range.start, range.end, timeZone).map((items) {
    final active = knownTags == null ? filter : filter.intersection(knownTags.map((tag) => tag.id).toSet());
    if (active.isEmpty) return items;
    return items.where((item) => item.pattern.tagIds.any(active.contains)).toList();
  });
}, isAutoDispose: true);

final shiftPatternsProvider = StreamProvider<List<ShiftPattern>>(
  (ref) => ref.watch(repositoryProvider).watchShiftPatterns(),
);

final shiftChecklistItemsProvider = StreamProvider.family<List<ShiftChecklistItem>, String>(
  (ref, patternId) => ref.watch(repositoryProvider).watchShiftChecklistItems(patternId),
  isAutoDispose: true,
);

final identityServiceProvider = Provider<IdentityService>(
  (ref) => IdentityService(ref.watch(repositoryProvider)),
);

final identityProvider = FutureProvider<LocalIdentity?>(
  (ref) => ref.watch(repositoryProvider).readIdentity(),
);

final pairedDevicesProvider = StreamProvider<List<PairedDevice>>(
  (ref) => ref.watch(repositoryProvider).watchPairedDevices(),
);

final lanClientProvider = Provider<LanClient>(
  (ref) => LanClient(ref.read(repositoryProvider), clock: ref.read(clockProvider)),
);

final syncStoreProvider = Provider<SyncStore>((ref) => SyncStore(ref.read(databaseProvider)));

/// Read-only replica bookkeeping for the developer sync log. The stream
/// watches the sync tables, so new field-level changes appear without a manual
/// refresh. It stays alive only while the debug page listens.
final syncDebugSnapshotProvider = StreamProvider<SyncDebugSnapshot>(
  (ref) => ref.watch(syncStoreProvider).watchDebugSnapshot(),
  isAutoDispose: true,
);

final syncEngineProvider = Provider<SyncEngine>(
  (ref) => SyncEngine(store: ref.read(syncStoreProvider), transport: ref.read(lanClientProvider)),
);

final lanServerProvider = Provider<LanServer>(
  (ref) => LanServer(
    repository: ref.read(repositoryProvider),
    syncStore: ref.read(syncStoreProvider),
    deviceTimeZone: () => ref.read(deviceTimeZoneProvider),
    clock: ref.read(clockProvider),
  ),
);

final peerDiscoveryProvider = Provider<PeerDiscovery>((ref) => BonsoirPeerDiscovery());

final syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(
    repository: ref.read(repositoryProvider),
    identityService: ref.read(identityServiceProvider),
    client: ref.read(lanClientProvider),
    server: ref.read(lanServerProvider),
    discovery: ref.read(peerDiscoveryProvider),
    store: ref.read(syncStoreProvider),
    engine: ref.read(syncEngineProvider),
    backupBeforeReplace: () =>
        ref.read(autoBackupServiceProvider).runNow(keep: ref.read(settingsProvider).autoBackupKeep),
    clock: ref.read(clockProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

final mcpServerProvider = Provider<McpServer>((ref) {
  String deviceTimeZone() {
    if (!ref.mounted) return 'UTC';
    return ref.read(deviceTimeZoneProvider);
  }

  AppSettings settings() {
    if (!ref.mounted) return const AppSettings();
    return ref.read(settingsProvider);
  }

  Future<void> afterWrite() async {
    if (!ref.mounted) return;
    await ref.read(reminderCoordinatorProvider).reschedule();
    if (!ref.mounted) return;
    await ref.read(homeWidgetRefreshProvider).refresh();
  }

  final server = McpServer(
    repository: ref.read(repositoryProvider),
    deviceTimeZone: deviceTimeZone,
    settings: settings,
    clock: ref.read(clockProvider),
    afterWrite: afterWrite,
  );
  ref.onDispose(server.stop);
  return server;
});

final backgroundSyncProvider = Provider<BackgroundSync>((ref) => const AndroidBackgroundSync());

final serviceCoordinatorProvider = Provider<ServiceCoordinator>(
  (ref) => ServiceCoordinator(
    repository: ref.read(repositoryProvider),
    sync: ref.read(syncServiceProvider),
    mcp: ref.read(mcpServerProvider),
    background: ref.read(backgroundSyncProvider),
  ),
);

class ServiceCoordinator {
  ServiceCoordinator({
    required this.repository,
    required this.sync,
    required this.mcp,
    BackgroundSync? background,
  }) : background = background ?? const NoopBackgroundSync();

  final PlannerRepository repository;
  final SyncService sync;
  final McpServer mcp;

  /// Keeps the Android endpoint reachable while the planner is backgrounded.
  final BackgroundSync background;

  /// Applies the opt-in switches. Failures are surfaced through each service's
  /// own state; the planner keeps working either way.
  Future<void> apply(AppSettings settings) async {
    if (settings.onlineEnabled && settings.syncEnabled) {
      await sync.start();
      // Announce the service only once the endpoint is actually up: a missing
      // identity would otherwise leave a permanent notification for nothing.
      if (sync.state.value.running) {
        await background.start();
      } else {
        await background.stop();
      }
    } else {
      await sync.stop();
      await background.stop();
    }
    final identity = await repository.readIdentity();
    if (settings.onlineEnabled && settings.mcpEnabled && identity != null) {
      try {
        await mcp.start(identity: identity, writesEnabled: settings.mcpWritesEnabled, port: settings.mcpPort);
      } catch (_) {
        // A busy or invalid port must not take the app down. The switch checks
        // `mcp.lastError` and reverts with a notice.
      }
    } else {
      await mcp.stop();
    }
  }
}
