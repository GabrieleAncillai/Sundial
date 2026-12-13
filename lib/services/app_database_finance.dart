part of 'app_database.dart';

/// Finance data access.
///
/// Kept in its own part so the 5k-line database file does not grow another
/// thousand lines of ledger code. Rules that matter:
///
/// * balances are derived, never stored;
/// * transaction amounts are positive and [FinanceDirection] carries the sign;
/// * a transfer is two rows sharing one group id, written in one transaction;
/// * saving a transaction with a recurring link is idempotent by index, so a
///   retry fails instead of double-booking a bill.
extension FinanceDatabase on AppDatabase {
  // ── accounts ────────────────────────────────────────────────────────────

  Stream<List<FinanceAccount>> watchFinanceAccounts({bool includeArchived = false}) {
    final query = select(financeAccountRecords)
      ..where((row) => row.deletedAt.isNull())
      ..orderBy([
        (row) => OrderingTerm(expression: row.position),
        (row) => OrderingTerm(expression: row.createdAt),
      ]);
    if (!includeArchived) query.where((row) => row.archivedAt.isNull());
    return query.watch().map((rows) => rows.map(_financeAccountFromRow).toList());
  }

  Future<List<FinanceAccount>> readFinanceAccounts({bool includeArchived = false}) async {
    final query = select(financeAccountRecords)
      ..where((row) => row.deletedAt.isNull())
      ..orderBy([
        (row) => OrderingTerm(expression: row.position),
        (row) => OrderingTerm(expression: row.createdAt),
      ]);
    if (!includeArchived) query.where((row) => row.archivedAt.isNull());
    return (await query.get()).map(_financeAccountFromRow).toList();
  }

  Future<FinanceAccount?> readFinanceAccount(String id) async {
    final row = await (select(financeAccountRecords)..where((row) => row.id.equals(id))).getSingleOrNull();
    return row == null ? null : _financeAccountFromRow(row);
  }

  Future<void> saveFinanceAccount(FinanceAccount account) async {
    _validateFinanceCurrency(account.currency);
    if (account.name.trim().isEmpty) throw ArgumentError.value(account.name, 'name', 'Empty account name');
    final now = DateTime.now();
    await into(financeAccountRecords).insertOnConflictUpdate(
      FinanceAccountRecordsCompanion.insert(
        id: account.id,
        name: account.name.trim(),
        kind: Value(account.kind.name),
        currency: account.currency.toUpperCase(),
        openingBalanceMinor: Value(account.openingBalanceMinor),
        openingDateKey: account.openingDate.key,
        institution: Value(account.institution),
        icon: Value(account.icon),
        color: Value(account.colorValue),
        position: Value(account.position),
        notes: Value(account.notes),
        archivedAt: Value(account.archivedAt),
        createdAt: account.createdAt,
        updatedAt: now,
        deletedAt: Value(account.deletedAt),
      ),
    );
  }

  /// Sets or clears the archive mark. Archiving never touches the ledger.
  Future<void> setFinanceAccountArchived(String id, DateTime? archivedAt) async {
    await (update(financeAccountRecords)..where((row) => row.id.equals(id))).write(
      FinanceAccountRecordsCompanion(archivedAt: Value(archivedAt), updatedAt: Value(DateTime.now())),
    );
  }

  /// Soft delete. The rows stay for sync tombstones and the ledger keeps its
  /// history; an account with movements should be archived instead.
  Future<void> softDeleteFinanceAccount(String id) async {
    final now = DateTime.now();
    await (update(financeAccountRecords)..where((row) => row.id.equals(id))).write(
      FinanceAccountRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  // ── categories ──────────────────────────────────────────────────────────

  /// Creates the default categories that are missing. Idempotent, so it is safe
  /// to call on every Finance open.
  Future<void> ensureFinanceCategories() async {
    final existing = (await select(financeCategoryRecords).get()).map((row) => row.id).toSet();
    final now = DateTime.now();
    final missing = [
      for (final seed in defaultFinanceCategories)
        if (!existing.contains(seed.id)) seed,
    ];
    if (missing.isEmpty) return;
    await batch((batch) {
      batch.insertAll(financeCategoryRecords, [
        for (final seed in missing)
          FinanceCategoryRecordsCompanion.insert(
            id: seed.id,
            name: seed.name,
            direction: Value(seed.direction.storage),
            icon: Value(seed.icon),
            position: Value(seed.position),
            createdAt: now,
            updatedAt: now,
          ),
      ]);
    });
  }

  Stream<List<FinanceCategory>> watchFinanceCategories({
    FinanceDirection? direction,
    bool includeArchived = false,
  }) {
    final query = select(financeCategoryRecords)
      ..where((row) => row.deletedAt.isNull())
      ..orderBy([
        (row) => OrderingTerm(expression: row.position),
        (row) => OrderingTerm(expression: row.name),
      ]);
    if (!includeArchived) query.where((row) => row.archivedAt.isNull());
    if (direction != null) query.where((row) => row.direction.equals(direction.storage));
    return query.watch().map((rows) => rows.map(_financeCategoryFromRow).toList());
  }

  Future<List<FinanceCategory>> readFinanceCategories({
    FinanceDirection? direction,
    bool includeArchived = false,
  }) async {
    final query = select(financeCategoryRecords)
      ..where((row) => row.deletedAt.isNull())
      ..orderBy([
        (row) => OrderingTerm(expression: row.position),
        (row) => OrderingTerm(expression: row.name),
      ]);
    if (!includeArchived) query.where((row) => row.archivedAt.isNull());
    if (direction != null) query.where((row) => row.direction.equals(direction.storage));
    return (await query.get()).map(_financeCategoryFromRow).toList();
  }

  Future<void> saveFinanceCategory(FinanceCategory category) async {
    if (category.name.trim().isEmpty) throw ArgumentError.value(category.name, 'name', 'Empty category name');
    final now = DateTime.now();
    await into(financeCategoryRecords).insertOnConflictUpdate(
      FinanceCategoryRecordsCompanion.insert(
        id: category.id,
        name: category.name.trim(),
        direction: Value(category.direction.storage),
        icon: Value(category.icon),
        color: Value(category.colorValue),
        position: Value(category.position),
        archivedAt: Value(category.archivedAt),
        createdAt: category.createdAt,
        updatedAt: now,
        deletedAt: Value(category.deletedAt),
      ),
    );
  }

  // ── ledger ──────────────────────────────────────────────────────────────

  Stream<List<FinanceTransaction>> watchFinanceTransactions({
    String? accountId,
    LocalDate? start,
    LocalDate? end,
    int? limit,
  }) => _financeTransactionQuery(
    accountId: accountId,
    start: start,
    end: end,
    limit: limit,
  ).watch().map((rows) => rows.map(_financeTransactionFromRow).toList());

  Future<List<FinanceTransaction>> readFinanceTransactions({
    String? accountId,
    LocalDate? start,
    LocalDate? end,
    int? limit,
  }) async => (await _financeTransactionQuery(
    accountId: accountId,
    start: start,
    end: end,
    limit: limit,
  ).get()).map(_financeTransactionFromRow).toList();

  Selectable<FinanceTransactionRow> _financeTransactionQuery({
    String? accountId,
    LocalDate? start,
    LocalDate? end,
    int? limit,
  }) {
    final query = select(financeTransactionRecords)
      ..where((row) => row.deletedAt.isNull())
      ..orderBy([
        (row) => OrderingTerm(expression: row.dateKey, mode: OrderingMode.desc),
        (row) => OrderingTerm(expression: row.createdAt, mode: OrderingMode.desc),
      ]);
    if (accountId != null) query.where((row) => row.accountId.equals(accountId));
    if (start != null) query.where((row) => row.dateKey.isBiggerOrEqualValue(start.key));
    if (end != null) query.where((row) => row.dateKey.isSmallerOrEqualValue(end.key));
    if (limit != null) query.limit(limit);
    return query;
  }

  Future<void> saveFinanceTransaction(FinanceTransaction transaction) async {
    if (transaction.amountMinor <= 0) {
      throw ArgumentError.value(transaction.amountMinor, 'amountMinor', 'Must be positive');
    }
    final account = await readFinanceAccount(transaction.accountId);
    if (account == null) throw ArgumentError.value(transaction.accountId, 'accountId', 'Unknown account');
    if (account.currency != transaction.currency) {
      throw ArgumentError.value(
        transaction.currency,
        'currency',
        'Amount must be in the account currency (${account.currency})',
      );
    }
    final recurrenceKey = transaction.recurringId != null && transaction.occurrenceDate != null;
    final now = DateTime.now();
    await into(financeTransactionRecords).insertOnConflictUpdate(
      FinanceTransactionRecordsCompanion.insert(
        id: transaction.id,
        accountId: transaction.accountId,
        dateKey: transaction.date.key,
        direction: transaction.direction.storage,
        amountMinor: transaction.amountMinor,
        currency: transaction.currency,
        categoryId: Value(transaction.categoryId),
        payee: Value(transaction.payee),
        notes: Value(transaction.notes),
        recurringId: Value(transaction.recurringId),
        occurrenceDateKey: Value(recurrenceKey ? transaction.occurrenceDate!.key : null),
        transferGroupId: Value(transaction.transferGroupId),
        attachmentMediaId: Value(transaction.attachmentMediaId),
        fxRate: Value(transaction.fx?.rateText),
        fxRateDateKey: Value(transaction.fx?.rateDate?.key),
        fxSource: Value(transaction.fx?.source),
        fxConvertedMinor: Value(transaction.fx?.convertedMinor),
        fxDisplayCurrency: Value(transaction.fx?.displayCurrency),
        postedLate: Value(transaction.postedLate),
        createdAt: transaction.createdAt,
        updatedAt: now,
        deletedAt: Value(transaction.deletedAt),
      ),
    );
  }

  Future<void> softDeleteFinanceTransaction(String id) async {
    final now = DateTime.now();
    await (update(financeTransactionRecords)..where((row) => row.id.equals(id))).write(
      FinanceTransactionRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  /// Balance in the account's own currency, in minor units.
  Future<int> financeAccountBalance(String accountId) async {
    final account = await readFinanceAccount(accountId);
    if (account == null) throw ArgumentError.value(accountId, 'accountId', 'Unknown account');
    final row = await customSelect(
      'SELECT COALESCE(SUM(CASE WHEN direction = ? THEN amount_minor ELSE -amount_minor END), 0) AS movement '
      'FROM finance_transaction_records WHERE account_id = ? AND deleted_at IS NULL',
      variables: [Variable.withString(FinanceDirection.income.storage), Variable.withString(accountId)],
    ).getSingle();
    return account.openingBalanceMinor + row.read<int>('movement');
  }

  /// All non-archived balances in one query, keyed by account id.
  Stream<Map<String, int>> watchFinanceBalances() {
    return customSelect(
      'SELECT a.id AS id, a.opening_balance_minor + '
      'COALESCE(SUM(CASE WHEN t.direction = ? THEN t.amount_minor ELSE -t.amount_minor END), 0) AS balance '
      'FROM finance_account_records a '
      'LEFT JOIN finance_transaction_records t ON t.account_id = a.id AND t.deleted_at IS NULL '
      'WHERE a.deleted_at IS NULL AND a.archived_at IS NULL '
      'GROUP BY a.id',
      variables: [Variable.withString(FinanceDirection.income.storage)],
      readsFrom: {financeAccountRecords, financeTransactionRecords},
    ).watch().map((rows) => {for (final row in rows) row.read<String>('id'): row.read<int>('balance')});
  }

  /// Writes both rows of a transfer in one database transaction.
  ///
  /// Row ids derive from [transferGroupId], so retrying the same transfer fails
  /// on the primary key instead of moving money twice.
  Future<String> saveFinanceTransfer({
    required String transferGroupId,
    required String fromAccountId,
    required String toAccountId,
    required LocalDate date,
    required int fromAmountMinor,
    required int toAmountMinor,
    String rateText = '',
    String note = '',
  }) async {
    if (fromAccountId == toAccountId) {
      throw ArgumentError('A transfer needs two different accounts');
    }
    if (fromAmountMinor <= 0 || toAmountMinor <= 0) {
      throw ArgumentError('Transfer amounts must be positive');
    }
    final from = await readFinanceAccount(fromAccountId);
    final to = await readFinanceAccount(toAccountId);
    if (from == null || to == null) throw ArgumentError('Unknown transfer account');
    if (from.currency == to.currency) {
      if (fromAmountMinor != toAmountMinor) {
        throw ArgumentError('Same-currency transfers must move the same amount');
      }
    } else {
      if (rateText.trim().isEmpty) {
        throw ArgumentError('A cross-currency transfer must record the rate used');
      }
      if (ExchangeRate.parse(rateText)
              .convert(fromAmountMinor, fromCurrency: from.currency, toCurrency: to.currency) !=
          toAmountMinor) {
        throw ArgumentError('The recorded rate does not produce the stated amount');
      }
    }

    final now = DateTime.now();
    await transaction(() async {
      await into(financeTransactionRecords).insert(
        FinanceTransactionRecordsCompanion.insert(
          id: '$transferGroupId-out',
          accountId: fromAccountId,
          dateKey: date.key,
          direction: FinanceDirection.expense.storage,
          amountMinor: fromAmountMinor,
          currency: from.currency,
          transferGroupId: Value(transferGroupId),
          notes: Value(note),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await into(financeTransactionRecords).insert(
        FinanceTransactionRecordsCompanion.insert(
          id: '$transferGroupId-in',
          accountId: toAccountId,
          dateKey: date.key,
          direction: FinanceDirection.income.storage,
          amountMinor: toAmountMinor,
          currency: to.currency,
          transferGroupId: Value(transferGroupId),
          notes: Value(note),
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
    return transferGroupId;
  }

  /// Soft-deletes both rows of a transfer at once.
  Future<void> softDeleteFinanceTransfer(String transferGroupId) async {
    final now = DateTime.now();
    await (update(financeTransactionRecords)..where((row) => row.transferGroupId.equals(transferGroupId)))
        .write(FinanceTransactionRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)));
  }
}

void _validateFinanceCurrency(String currency) {
  if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency.toUpperCase())) {
    throw ArgumentError.value(currency, 'currency', 'Expected an ISO-4217 code');
  }
}

FinanceAccount _financeAccountFromRow(FinanceAccountRow row) => FinanceAccount(
  id: row.id,
  name: row.name,
  kind: FinanceAccountKind.parse(row.kind),
  currency: row.currency,
  openingBalanceMinor: row.openingBalanceMinor,
  openingDate: LocalDate.fromKey(row.openingDateKey),
  institution: row.institution,
  icon: row.icon,
  colorValue: row.color,
  position: row.position,
  notes: row.notes,
  archivedAt: row.archivedAt,
  createdAt: row.createdAt,
  updatedAt: row.updatedAt,
  deletedAt: row.deletedAt,
);

FinanceCategory _financeCategoryFromRow(FinanceCategoryRow row) => FinanceCategory(
  id: row.id,
  name: row.name,
  direction: FinanceDirection.parse(row.direction),
  icon: row.icon,
  colorValue: row.color,
  position: row.position,
  archivedAt: row.archivedAt,
  createdAt: row.createdAt,
  updatedAt: row.updatedAt,
  deletedAt: row.deletedAt,
);

FinanceTransaction _financeTransactionFromRow(FinanceTransactionRow row) {
  final fx = row.fxRate == null
      ? null
      : FxSnapshot(
          rateText: row.fxRate!,
          rateDate: row.fxRateDateKey == null ? null : LocalDate.fromKey(row.fxRateDateKey!),
          source: row.fxSource ?? 'manual',
          convertedMinor: row.fxConvertedMinor ?? 0,
          displayCurrency: row.fxDisplayCurrency ?? '',
        );
  return FinanceTransaction(
    id: row.id,
    accountId: row.accountId,
    date: LocalDate.fromKey(row.dateKey),
    direction: FinanceDirection.parse(row.direction),
    amountMinor: row.amountMinor,
    currency: row.currency,
    categoryId: row.categoryId,
    payee: row.payee,
    notes: row.notes,
    recurringId: row.recurringId,
    occurrenceDate: row.occurrenceDateKey == null ? null : LocalDate.fromKey(row.occurrenceDateKey!),
    transferGroupId: row.transferGroupId,
    attachmentMediaId: row.attachmentMediaId,
    fx: fx,
    postedLate: row.postedLate,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );
}
