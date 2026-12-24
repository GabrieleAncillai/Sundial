import 'package:sundial_core/sundial_core.dart';

import '../models/finance.dart';
import '../models/finance_recurring.dart';
import '../models/home_item.dart';
import '../models/home_purchase.dart';
import '../models/home_reference.dart';
import '../models/journal_entry.dart';
import '../models/local_identity.dart';
import '../models/maintenance_log.dart';
import '../models/paired_device.dart';
import '../models/reminder.dart';
import '../models/search_results.dart';
import '../models/shift_checklist.dart';
import '../models/shopping_item.dart';
import '../models/time_entry.dart';
import '../features/media/journal_images.dart';
import 'app_database.dart';
import 'finance_repository.dart';

/// The single read/write seam for the planner.
///
/// UI and, later, the LAN server and MCP adapter call this instead of touching
/// Drift directly. That keeps the agent-facing tools on the same rules as the
/// screens.
class PlannerRepository {
  PlannerRepository(this._database);

  final AppDatabase _database;

  late final FinanceRepository _finance = FinanceRepository(_database);

  Stream<List<Space>> watchSpaces() => _database.watchSpaces();

  Stream<List<PlannerContext>> watchContexts({String? spaceId}) => _database.watchContexts(spaceId: spaceId);

  Future<void> saveContext(PlannerContext context) => _database.saveContext(context);

  Future<void> deleteContext(String id) => _database.softDeleteContext(id);

  Stream<List<Project>> watchProjects({String? spaceId, String? contextId}) =>
      _database.watchProjects(spaceId: spaceId, contextId: contextId);

  Future<void> saveProject(Project project) => _database.saveProject(project);

  Future<void> deleteProject(String id) => _database.softDeleteProject(id);

  Stream<List<Habit>> watchHabits({String? spaceId, String? contextId}) =>
      _database.watchHabits(spaceId: spaceId, contextId: contextId);

  Future<void> saveHabit(Habit habit) => _database.saveHabit(habit);

  Future<void> deleteHabit(String id) => _database.softDeleteHabit(id);

  Stream<Map<String, HabitCompletions>> watchHabitCompletions({String? habitId}) =>
      _database.watchHabitCompletions(habitId: habitId);

  Future<void> setHabitCompletionCount(String habitId, LocalDate date, int count) =>
      _database.setHabitCompletionCount(habitId, date, count);

  Future<void> adjustHabitCompletion(String habitId, LocalDate date, int delta) =>
      _database.adjustHabitCompletion(habitId, date, delta);

  Future<void> setHabitCompleted(String habitId, LocalDate date, {required bool completed}) =>
      _database.setHabitCompleted(habitId, date, completed: completed);

  Stream<List<Entry>> watchOpenEntries(LocalDate until) => _database.watchOpenEntries(until);

  Stream<List<Tag>> watchTags() => _database.watchTags();

  Future<void> saveTag(Tag tag) => _database.saveTag(tag);

  Future<void> deleteTag(String id) => _database.softDeleteTag(id);

  Stream<List<JournalEntry>> watchJournalEntries({LocalDate? start, LocalDate? end}) =>
      _database.watchJournalEntries(start: start, end: end);

  Future<List<JournalEntry>> readJournalEntries({
    LocalDate? start,
    LocalDate? end,
    Set<String>? tagIds,
    String? query,
    int? limit,
  }) => _database.readJournalEntries(start: start, end: end, tagIds: tagIds, query: query, limit: limit);

  Future<JournalEntry?> readJournalEntry(String id) => _database.readJournalEntry(id);

  Future<void> saveJournalEntry(JournalEntry entry, {Set<String>? removedTagIds}) =>
      _database.saveJournalEntry(entry, removedTagIds: removedTagIds);

  Future<void> deleteJournalEntry(String id) async {
    final imagePaths = await _database.readJournalImagePaths(id);
    await _database.softDeleteJournalEntry(id);
    for (final path in imagePaths) {
      try {
        await deleteJournalImageFile(path);
      } on Object {
        // A leftover photo is harmless; deleting the row is what matters.
      }
    }
  }

  Future<List<JournalEntry>> readJournalOnThisDay(LocalDate date, {int limit = 5}) =>
      _database.readJournalOnThisDay(date, limit: limit);

  Future<JournalEntry?> readRandomJournalEntry() => _database.readRandomJournalEntry();

  Stream<List<HomeItem>> watchHomeItems() => _database.watchHomeItems();

  Future<void> saveHomeItem(HomeItem item, {bool updateGroup = false}) =>
      _database.saveHomeItem(item, updateGroup: updateGroup);

  Future<void> archiveHomeItem(String id) => _database.archiveHomeItem(id);

  Future<void> archiveHomeGroup(String groupId) => _database.archiveHomeGroup(groupId);

  Stream<List<HomeCategory>> watchHomeCategories() => _database.watchHomeCategories();

  Future<void> saveHomeCategory(HomeCategory category) => _database.saveHomeCategory(category);

  Future<void> deleteHomeCategory(String id) => _database.deleteHomeCategory(id);

  Stream<List<HomeLocation>> watchHomeLocations() => _database.watchHomeLocations();

  Future<void> saveHomeLocation(HomeLocation location) => _database.saveHomeLocation(location);

  Future<void> deleteHomeLocation(String id) => _database.deleteHomeLocation(id);

  Stream<List<HomeUnit>> watchHomeUnits() => _database.watchHomeUnits();

  Future<void> saveHomeUnit(HomeUnit unit) => _database.saveHomeUnit(unit);

  Future<void> deleteHomeUnit(String id) => _database.deleteHomeUnit(id);

  Future<void> repairHomeItemReferences() => _database.repairHomeItemReferences();

  Stream<List<ShoppingItem>> watchShoppingItems() => _database.watchShoppingItems();

  Future<void> saveShoppingItem(ShoppingItem item) => _database.saveShoppingItem(item);

  Future<void> deleteShoppingItem(String id) => _database.deleteShoppingItem(id);

  Future<void> setShoppingChecked(String id, bool checked) => _database.setShoppingChecked(id, checked);

  Future<void> moveShoppingItem(String id, int delta) => _database.moveShoppingItem(id, delta);

  Future<void> clearCheckedShopping({String? contextId}) =>
      _database.clearCheckedShopping(contextId: contextId);

  Future<void> adjustHomeQuantity(String id, double delta, {String note = ''}) =>
      _database.adjustHomeQuantity(id, delta, note: note);

  Future<List<HomePurchase>> readPurchaseHistory(String homeItemId, {int limit = 30}) =>
      _database.readPurchaseHistory(homeItemId, limit: limit);

  Future<List<ShiftChecklistItem>> readShiftChecklistItems(String patternId) =>
      _database.readShiftChecklistItems(patternId);

  Stream<List<ShiftChecklistItem>> watchShiftChecklistItems(String patternId) =>
      _database.watchShiftChecklistItems(patternId);

  Future<void> saveShiftChecklistItems(
    String patternId,
    List<ShiftChecklistItem> items, {
    Set<String>? previousIds,
  }) => _database.saveShiftChecklistItems(patternId, items, previousIds: previousIds);

  Future<Set<String>> readShiftChecklistCompletions(
    String patternId,
    LocalDate date, {
    required String slotKey,
  }) => _database.readShiftChecklistCompletions(patternId, date, slotKey: slotKey);

  Future<void> setShiftChecklistCompleted(
    String itemId,
    LocalDate date, {
    required bool completed,
    required String slotKey,
  }) => _database.setShiftChecklistCompleted(itemId, date, completed: completed, slotKey: slotKey);

  Future<bool> hasImportedEntry(String source, String externalId) =>
      _database.hasImportedEntry(source, externalId);

  Future<bool> hasEntryLike({
    required String title,
    required String spaceId,
    required LocalDate date,
    required bool allDay,
    required int? startMinute,
    required int? endMinute,
  }) => _database.hasEntryLike(
    title: title,
    spaceId: spaceId,
    date: date,
    allDay: allDay,
    startMinute: startMinute,
    endMinute: endMinute,
  );

  Future<Entry?> readImportedEntry(String source, String externalId) =>
      _database.readImportedEntry(source, externalId);

  Future<LocalDate?> completeMaintenanceEntry(String id, LocalDate completionDate) =>
      _database.completeMaintenanceEntry(id, completionDate);

  /// Records a service on a gadget, optionally inserting the calendar event the
  /// user created for the work in the same transaction.
  Future<LocalDate?> logMaintenanceService({
    required String entryId,
    required LocalDate performedOn,
    String note = '',
    int? durationMinutes,
    Entry? calendarEvent,
  }) => _database.completeMaintenanceEntry(
    entryId,
    performedOn,
    note: note,
    durationMinutes: durationMinutes,
    calendarEvent: calendarEvent,
  );

  Stream<List<MaintenanceLog>> watchMaintenanceLogs(String entryId) =>
      _database.watchMaintenanceLogs(entryId);

  Future<LocalDate?> rescheduleMaintenance(String entryId, LocalDate nextDue) =>
      _database.rescheduleMaintenance(entryId, nextDue);

  Future<Map<String, String>> readSettings() => _database.readSettings();

  Future<LocalIdentity?> readIdentity() => _database.readIdentity();

  Future<void> saveIdentity(LocalIdentity identity) => _database.saveIdentity(identity);

  Stream<List<PairedDevice>> watchPairedDevices() => _database.watchPairedDevices();

  Future<List<PairedDevice>> readPairedDevices() => _database.readPairedDevices();

  Future<void> savePairedDevice(PairedDevice device) => _database.savePairedDevice(device);

  Future<void> removePairedDevice(String id) => _database.removePairedDevice(id);

  Future<void> updatePairedDevicePresence(
    String id, {
    required String host,
    required int port,
    required DateTime seenAt,
  }) => _database.updatePairedDevicePresence(id, host: host, port: port, seenAt: seenAt);

  Future<void> writeSetting(String key, String value) => _database.writeSetting(key, value);

  Future<String> ensureSyncDatasetId() => _database.ensureSyncDatasetId();

  Future<bool> hasUserData() => _database.hasUserData();

  /// Completion dates for every entry, used by list surfaces that show a
  /// recurring task without a calendar occurrence.
  Stream<Map<String, Set<LocalDate>>> watchEntryCompletions() => _database.watchEntryCompletions();

  /// Entries whose viewer-local date falls between [start] and [end].
  Stream<List<EntryOccurrence>> watchEntries(LocalDate start, LocalDate end, String viewerTimeZone) =>
      _database.watchEntriesBetween(start, end, viewerTimeZone);

  Future<List<EntryOccurrence>> loadEntries(LocalDate start, LocalDate end, String viewerTimeZone) =>
      _database.loadEntriesBetween(start, end, viewerTimeZone);

  Future<SearchResults> search(String query) => _database.search(query);

  /// Shifts whose viewer-local date falls between [start] and [end].
  Stream<List<ShiftOccurrence>> watchShifts(LocalDate start, LocalDate end, String viewerTimeZone) =>
      _database.watchShiftsBetween(start, end, viewerTimeZone);

  Stream<List<ShiftPattern>> watchShiftPatterns() => _database.watchShiftPatterns();

  Future<void> saveEntry(Entry entry, {Set<String>? removedTagIds}) =>
      _database.saveEntry(entry, removedTagIds: removedTagIds);

  Future<void> saveEntryChanges(
    Entry entry, {
    EntryStatus? status,
    LocalDate? occurrenceDate,
    LocalDate? performedOn,
    List<Reminder>? reminders,
    Set<String>? removedReminderIds,
    Set<String>? removedTagIds,
  }) => _database.saveEntryChanges(
    entry,
    status: status,
    occurrenceDate: occurrenceDate,
    performedOn: performedOn,
    reminders: reminders,
    removedReminderIds: removedReminderIds,
    removedTagIds: removedTagIds,
  );

  /// Importers replace their own read-only rows. User-facing writes use
  /// [saveEntry] and are rejected for those rows.
  Future<void> saveImportedEntry(Entry entry) => _database.saveEntry(entry, allowReadOnly: true);

  /// Runs multi-row imports and other batch edits atomically. Nested work that
  /// calls [saveEntry] is part of the same transaction.
  Future<T> runInTransaction<T>(Future<T> Function() action) => _database.transaction(action);

  Future<Entry?> readEntry(String id) => _database.readEntry(id);

  Future<Map<String, Entry>> readEntriesByIds(Set<String> ids) => _database.readEntriesByIds(ids);

  Future<List<Reminder>> readRemindersForEntry(String entryId) => _database.readRemindersForEntry(entryId);

  Future<Map<String, List<Reminder>>> readAllReminders() => _database.readAllReminders();

  Future<void> saveRemindersForEntry(
    String entryId,
    List<Reminder> reminders, {
    Set<String>? removedReminderIds,
  }) => _database.saveRemindersForEntry(entryId, reminders, removedReminderIds: removedReminderIds);

  Future<void> setEntryStatus(String id, EntryStatus status) => _database.setEntryStatus(id, status);

  Future<void> setOccurrenceCompleted(String entryId, LocalDate date, bool completed) =>
      _database.setOccurrenceCompleted(entryId, date, completed: completed);

  /// One completion path for every task surface.
  ///
  /// Recurring tasks are completed per occurrence, maintenance tasks advance
  /// their next date, and a running clock session is closed when the task is
  /// marked done. Read-only imports are refused by the database layer.
  Future<void> setCompletion(EntryOccurrence occurrence, {required bool completed, DateTime? at}) async {
    final entry = occurrence.entry;
    if (entry.readOnly) throw StateError('Imported entries are read-only');
    if (completed) {
      if (entry.repeatAfterCompletionDays != null) {
        await _database.completeMaintenanceEntry(entry.id, occurrence.date);
        return;
      }
      if (entry.recurrence != null) {
        await _database.setOccurrenceCompleted(entry.id, occurrence.date, completed: true, at: at);
        return;
      }
      await _database.setEntryStatus(entry.id, EntryStatus.done, at: at);
      return;
    }

    if (entry.recurrence != null) {
      await _database.setOccurrenceCompleted(entry.id, occurrence.date, completed: false);
    } else {
      await _database.setEntryStatus(entry.id, EntryStatus.open);
    }
  }

  Future<void> deleteEntry(String id) => _database.softDeleteEntry(id);

  Stream<List<TimeEntry>> watchTimeEntriesForEntry(String entryId) =>
      _database.watchTimeEntriesForEntry(entryId);

  /// Every session still running, across all entries.
  Stream<List<TimeEntry>> watchOpenTimeEntries() => _database.watchOpenTimeEntries();

  /// Stops one stored session by its entry and occurrence keys.
  Future<TimeEntry?> stopSession(TimeEntry session, {DateTime? at}) =>
      _database.stopTimeEntry(session.entryId, occurrenceDateKey: session.occurrenceDateKey, at: at);

  /// Undated entries completed inside the given UTC window, newest first.
  Stream<List<Entry>> watchUndatedCompletedBetween(DateTime startUtc, DateTime endUtc) =>
      _database.watchUndatedCompletedBetween(startUtc, endUtc);

  Future<TimeEntry?> readTimeEntry(String id) => _database.readTimeEntry(id);

  Future<TimeEntry?> readOpenTimeEntry(String entryId, {int? occurrenceDateKey}) =>
      _database.readOpenTimeEntry(entryId, occurrenceDateKey: occurrenceDateKey);

  Future<TimeEntry> updateTimeEntry(String id, {DateTime? startedAt, DateTime? endedAt, String? note}) =>
      _database.updateTimeEntry(id, startedAt: startedAt, endedAt: endedAt, note: note);

  Future<bool> deleteTimeEntry(String id) => _database.deleteTimeEntry(id);

  Future<TimeEntry> insertTimeEntryAt({
    required String entryId,
    int? occurrenceDateKey,
    required DateTime startedAt,
    required DateTime endedAt,
    String note = '',
  }) => _database.insertTimeEntryAt(
    entryId: entryId,
    occurrenceDateKey: occurrenceDateKey,
    startedAt: startedAt,
    endedAt: endedAt,
    note: note,
  );

  Future<List<TimeEntry>> readTimeEntriesBetween(DateTime startUtc, DateTime endUtc) =>
      _database.readTimeEntriesBetween(startUtc, endUtc);

  Stream<List<TimeEntry>> watchTimeEntriesBetween(DateTime startUtc, DateTime endUtc) =>
      _database.watchTimeEntriesBetween(startUtc, endUtc);

  Future<TimeEntry> clockIn(EntryOccurrence occurrence, {DateTime? at}) => _database.startTimeEntry(
    entryId: occurrence.entry.id,
    occurrenceDateKey: _occurrenceDateKey(occurrence),
    at: at,
  );

  /// Stops the running session and returns it, or null if none was running.
  ///
  /// Pausing never rewrites the entry: a clock-in task keeps its start and no
  /// end, so it stays resumable on a later day. Finishing is separate.
  Future<TimeEntry?> clockOut(EntryOccurrence occurrence, {DateTime? at}) =>
      _database.stopTimeEntry(occurrence.entry.id, occurrenceDateKey: _occurrenceDateKey(occurrence), at: at);

  /// Stops the running session and, for a clock-in task, records the entry's
  /// end. With [complete] the entry (or the recurring occurrence) is marked done
  /// in the same transaction, at the session's end instant.
  Future<TimeEntry?> finishTracked(EntryOccurrence occurrence, {DateTime? at, bool complete = false}) async {
    final entry = occurrence.entry;
    if (entry.readOnly) throw StateError('Imported entries are read-only');
    return _database.transaction(() async {
      final stopped = await _database.stopTimeEntry(
        occurrence.entry.id,
        occurrenceDateKey: _occurrenceDateKey(occurrence),
        at: at,
      );
      if (entry.isClockInTask && entry.timeZone != null) {
        final endedAt = stopped?.endedAt ?? at ?? DateTime.now().toUtc();
        var minute = localMinuteAt(endedAt, entry.timeZone!);
        if (minute <= entry.startMinute!) minute += 1440;
        await saveEntry(entry.copyWith(endMinute: minute, updatedAt: DateTime.now().toUtc()));
      }
      if (complete) {
        await setCompletion(occurrence, completed: true, at: at ?? stopped?.endedAt);
      }
      return stopped;
    });
  }

  int? _occurrenceDateKey(EntryOccurrence occurrence) =>
      occurrence.entry.recurrence == null ? null : occurrence.date.key;

  Future<void> clearAllData() => _database.clearAllData();

  Future<void> saveShiftPattern(ShiftPattern pattern, {ShiftPattern? previous}) =>
      _database.saveShiftPattern(pattern, previous: previous);

  /// Sets or clears the shift override for one pattern on one date. A null
  /// [exception] restores the pattern's own slots for that day.
  Future<void> setShiftDayOverride(String patternId, LocalDate date, ShiftException? exception) =>
      _database.setShiftDayOverride(patternId, date, exception);

  Future<void> deleteShiftPattern(String id) => _database.softDeleteShiftPattern(id);

  // ── finance ─────────────────────────────────────────────────────────────

  Future<List<FinanceAccount>> readFinanceAccounts({bool includeArchived = false}) =>
      _finance.readAccounts(includeArchived: includeArchived);

  Future<FinanceAccount?> readFinanceAccount(String id) => _finance.readAccount(id);

  Future<void> saveFinanceAccount(FinanceAccount account) => _finance.saveAccount(account);

  Future<void> setFinanceAccountArchived(String id, {required bool archived}) =>
      _finance.setAccountArchived(id, archived: archived);

  Future<List<FinanceCategory>> readFinanceCategories({
    FinanceDirection? direction,
    bool includeArchived = false,
  }) => _finance.readCategories(direction: direction, includeArchived: includeArchived);

  Future<List<FinanceTransaction>> readFinanceTransactions({
    String? accountId,
    String? categoryId,
    LocalDate? from,
    LocalDate? to,
    FinanceDirection? direction,
    int? limit,
  }) async {
    final rows = await _finance.readTransactions(accountId: accountId, start: from, end: to);
    final filtered = rows
        .where(
          (row) =>
              (categoryId == null || row.categoryId == categoryId) &&
              (direction == null || row.direction == direction),
        )
        .toList();
    return limit == null ? filtered : filtered.take(limit).toList();
  }

  Future<FinanceTransaction?> readFinanceTransaction(String id) async {
    final rows = await _finance.readTransactions();
    for (final row in rows) {
      if (row.id == id) return row;
    }
    return null;
  }

  Future<void> saveFinanceTransaction(FinanceTransaction transaction) =>
      _finance.saveTransaction(transaction);

  Future<void> deleteFinanceTransaction(String id) => _finance.deleteTransaction(id);

  Future<int> financeAccountBalance(String accountId) => _finance.accountBalance(accountId);

  Future<List<FinanceRecurring>> readFinanceRecurring({bool includeInactive = false}) =>
      _finance.readRecurring(includeInactive: includeInactive);

  Future<FinanceRecurring?> readFinanceRecurringById(String id) async {
    final rows = await _finance.readRecurring(includeInactive: true);
    for (final row in rows) {
      if (row.id == id) return row;
    }
    return null;
  }

  Future<void> saveFinanceRecurring(FinanceRecurring recurring, {LocalDate? today}) =>
      _finance.saveRecurring(recurring, today: today);

  Future<int> generateFinanceOccurrences({required LocalDate from, required LocalDate to, DateTime? now}) =>
      _finance.generateOccurrences(from: from, to: to, now: now);

  Future<int> generateFinanceOccurrencesForMaintenance({required LocalDate today, DateTime? now}) =>
      _finance.generateOccurrencesForMaintenance(today: today, now: now);

  Future<int> autoPostDueFinanceOccurrences({required LocalDate today, DateTime? now}) =>
      _finance.autoPostDue(today: today, now: now);

  Future<List<FinanceOccurrence>> readFinanceOccurrences({
    String? recurringId,
    LocalDate? start,
    LocalDate? end,
    Set<FinanceOccurrenceStatus>? statuses,
  }) => _finance.readOccurrences(recurringId: recurringId, start: start, end: end, statuses: statuses);

  Future<FinanceOccurrence?> readFinanceOccurrence(String id) async {
    final rows = await _finance.readOccurrences();
    for (final row in rows) {
      if (row.id == id) return row;
    }
    return null;
  }

  Future<String> payFinanceOccurrence({
    required String occurrenceId,
    required int amountMinor,
    required LocalDate paidOn,
    String? note,
  }) => _finance.payOccurrence(
    occurrenceId: occurrenceId,
    amountMinor: amountMinor,
    paidOn: paidOn,
    note: note,
  );

  Future<void> skipFinanceOccurrence(String occurrenceId) => _finance.skipOccurrence(occurrenceId);

  /// Cached FX rows, read from the local database only. This never triggers a
  /// network refresh.
  Future<List<FxRateEntry>> readFxRates({String? base, String? quote, LocalDate? date}) async {
    final query = _database.select(_database.fxRateRecords);
    if (base != null) query.where((row) => row.base.equals(base.toUpperCase()));
    if (quote != null) query.where((row) => row.quote.equals(quote.toUpperCase()));
    if (date != null) query.where((row) => row.rateDateKey.equals(date.key));
    final rows = await query.get();
    final entries = [
      for (final row in rows)
        FxRateEntry(
          base: row.base,
          quote: row.quote,
          date: LocalDate.fromKey(row.rateDateKey),
          rateText: row.rateText,
          source: row.source,
          provider: row.provider,
          fetchedAt: row.fetchedAt,
        ),
    ];
    entries.sort((a, b) {
      final byBase = a.base.compareTo(b.base);
      if (byBase != 0) return byBase;
      final byQuote = a.quote.compareTo(b.quote);
      if (byQuote != 0) return byQuote;
      return b.date.compareTo(a.date);
    });
    return entries;
  }
}
