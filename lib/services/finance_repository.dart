import 'package:sundial_core/sundial_core.dart';

import '../models/finance.dart';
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

  Stream<Map<String, int>> watchBalances() => _database.watchFinanceBalances();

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
}
