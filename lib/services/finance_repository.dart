import 'package:sundial_core/sundial_core.dart';

import '../models/finance.dart';
import '../models/finance_recurring.dart';
import 'app_database.dart';

/// The read/write seam for the Finance module.
///
/// UI screens and, later, the MCP adapter call this instead of Drift, so the
/// agent-facing tools follow the same rules as the forms. Every method is thin on
/// purpose: the invariants live in [AppDatabase] where a test can reach them
/// without a widget.
class FinanceRepository {
  FinanceRepository(this._database);

  final AppDatabase _database;

  // ── accounts ────────────────────────────────────────────────────────────

  Stream<List<FinanceAccount>> watchAccounts({bool includeArchived = false}) =>
      _database.watchFinanceAccounts(includeArchived: includeArchived);

  Future<List<FinanceAccount>> readAccounts({bool includeArchived = false}) =>
      _database.readFinanceAccounts(includeArchived: includeArchived);

  Future<FinanceAccount?> readAccount(String id) => _database.readFinanceAccount(id);

  Future<void> saveAccount(FinanceAccount account) => _database.saveFinanceAccount(account);

  Future<void> setAccountArchived(String id, {required bool archived}) =>
      _database.setFinanceAccountArchived(id, archived ? DateTime.now() : null);

  Future<void> deleteAccount(String id) => _database.softDeleteFinanceAccount(id);

  // ── categories ──────────────────────────────────────────────────────────

  /// Creates the default categories if they are missing. Safe to call on every
  /// Finance open.
  Future<void> ensureDefaults() => _database.ensureFinanceCategories();

  Stream<List<FinanceCategory>> watchCategories({
    FinanceDirection? direction,
    bool includeArchived = false,
  }) => _database.watchFinanceCategories(direction: direction, includeArchived: includeArchived);

  Future<List<FinanceCategory>> readCategories({FinanceDirection? direction, bool includeArchived = false}) =>
      _database.readFinanceCategories(direction: direction, includeArchived: includeArchived);

  Future<void> saveCategory(FinanceCategory category) => _database.saveFinanceCategory(category);

  // ── ledger ──────────────────────────────────────────────────────────────

  Stream<List<FinanceTransaction>> watchTransactions({
    String? accountId,
    LocalDate? start,
    LocalDate? end,
    int? limit,
  }) => _database.watchFinanceTransactions(accountId: accountId, start: start, end: end, limit: limit);

  Future<List<FinanceTransaction>> readTransactions({
    String? accountId,
    LocalDate? start,
    LocalDate? end,
    int? limit,
  }) => _database.readFinanceTransactions(accountId: accountId, start: start, end: end, limit: limit);

  Future<void> saveTransaction(FinanceTransaction transaction) =>
      _database.saveFinanceTransaction(transaction);

  Future<void> deleteTransaction(String id) => _database.softDeleteFinanceTransaction(id);

  Future<int> accountBalance(String accountId) => _database.financeAccountBalance(accountId);

  /// Statement summary for a card account, or null when the card has no
  /// closing day/payment period configured. Reads the same non-deleted ledger
  /// rows the balance query uses, so both figures always agree.
  Future<CreditCardSummary?> readCardSummary(FinanceAccount account, {required LocalDate today}) async {
    final schedule = account.cardSchedule;
    if (schedule == null) return null;
    final transactions = await _database.readFinanceTransactions(accountId: account.id);
    final entries = <CardLedgerEntry>[
      for (final transaction in transactions)
        CardLedgerEntry(
          date: transaction.date,
          deltaMinor: transaction.direction == FinanceDirection.income
              ? transaction.amountMinor
              : -transaction.amountMinor,
        ),
    ];
    return CreditCardSummary.compute(
      openingBalanceMinor: account.openingBalanceMinor,
      schedule: schedule,
      entries: entries,
      today: today,
    );
  }

  Stream<Map<String, int>> watchBalances() => _database.watchFinanceBalances();

  /// Per-currency income/outflow totals for one inclusive month range,
  /// excluding transfers and soft-deleted rows.
  Stream<FinanceMonthTotals> watchMonthTotals({required LocalDate start, required LocalDate end}) =>
      _database.watchFinanceMonthTotals(start: start, end: end);

  Future<FinanceMonthTotals> readMonthTotals({required LocalDate start, required LocalDate end}) =>
      _database.readFinanceMonthTotals(start: start, end: end);

  /// Writes both rows of a transfer atomically. Ids derive from
  /// [transferGroupId], so a retry cannot move money twice.
  Future<String> saveTransfer({
    required String transferGroupId,
    required String fromAccountId,
    required String toAccountId,
    required LocalDate date,
    required int fromAmountMinor,
    required int toAmountMinor,
    String rateText = '',
    String note = '',
  }) => _database.saveFinanceTransfer(
    transferGroupId: transferGroupId,
    fromAccountId: fromAccountId,
    toAccountId: toAccountId,
    date: date,
    fromAmountMinor: fromAmountMinor,
    toAmountMinor: toAmountMinor,
    rateText: rateText,
    note: note,
  );

  Future<void> deleteTransfer(String transferGroupId) => _database.softDeleteFinanceTransfer(transferGroupId);

  // ── recurring payments ──────────────────────────────────────────────────

  Stream<List<FinanceRecurring>> watchRecurring({bool includeInactive = false}) =>
      _database.watchFinanceRecurring(includeInactive: includeInactive);

  Future<List<FinanceRecurring>> readRecurring({bool includeInactive = false}) =>
      _database.readFinanceRecurring(includeInactive: includeInactive);

  Future<void> saveRecurring(FinanceRecurring recurring, {LocalDate? today}) =>
      _database.saveFinanceRecurring(recurring, today: today);

  /// Materialises every occurrence due in [from]..[to]. Idempotent: a second
  /// run over the same range inserts nothing and returns 0.
  Future<int> generateOccurrences({required LocalDate from, required LocalDate to, DateTime? now}) =>
      _database.generateFinanceOccurrences(from: from, to: to, now: now);

  /// Materialises the rolling horizon plus each active template's previous due
  /// occurrence, so a restored or backdated template can catch up once.
  Future<int> generateOccurrencesForMaintenance({required LocalDate today, DateTime? now}) =>
      _database.generateFinanceOccurrencesForMaintenance(today: today, now: now);

  Stream<List<FinanceOccurrence>> watchOccurrences({
    String? recurringId,
    LocalDate? start,
    LocalDate? end,
    Set<FinanceOccurrenceStatus>? statuses,
  }) =>
      _database.watchFinanceOccurrences(recurringId: recurringId, start: start, end: end, statuses: statuses);

  Future<List<FinanceOccurrence>> readOccurrences({
    String? recurringId,
    LocalDate? start,
    LocalDate? end,
    Set<FinanceOccurrenceStatus>? statuses,
  }) =>
      _database.readFinanceOccurrences(recurringId: recurringId, start: start, end: end, statuses: statuses);

  /// Posts the occurrence and its ledger row atomically, returning the
  /// transaction id. Paying twice throws a [StateError].
  Future<String> payOccurrence({
    required String occurrenceId,
    required int amountMinor,
    required LocalDate paidOn,
    String? note,
    FxSnapshot? fx,
  }) => _database.payFinanceOccurrence(
    occurrenceId: occurrenceId,
    amountMinor: amountMinor,
    paidOn: paidOn,
    note: note,
    fx: fx,
  );

  Future<void> skipOccurrence(String occurrenceId) => _database.skipFinanceOccurrence(occurrenceId);

  /// Posts at most one due occurrence per automatic template. Safe to call on
  /// every open or resume; returns how many rows it posted.
  Future<int> autoPostDue({required LocalDate today, DateTime? now}) =>
      _database.autoPostDueFinanceOccurrences(today: today, now: now);

  /// Soft-deletes a template and clears its still-upcoming occurrences so a
  /// deleted bill cannot keep surfacing in Coming up or Today.
  Future<void> deleteRecurring(String id) => _database.deleteFinanceRecurring(id);

  /// Hard-deletes every finance row plus the FX rate cache. Planner rows are
  /// untouched; the settings page removes receipt files separately.
  Future<void> deleteAllFinanceData() => _database.deleteAllFinanceData();
}
