part of 'app_database.dart';

/// Income, spending and net for one currency over a month range.
class FinanceCurrencyTotals {
  const FinanceCurrencyTotals({required this.currency, required this.inMinor, required this.outMinor});

  final String currency;
  final int inMinor;
  final int outMinor;

  int get netMinor => inMinor - outMinor;
}

/// Per-currency movement totals for one inclusive month range.
///
/// Transfers and soft-deleted rows are excluded from both the sums and
/// [transactionCount], so an empty month is distinguishable from a month whose
/// income and spending happen to net to zero.
class FinanceMonthTotals {
  const FinanceMonthTotals({
    required this.monthStart,
    required this.monthEnd,
    required this.currencies,
    required this.transactionCount,
  });

  final LocalDate monthStart;
  final LocalDate monthEnd;
  final Map<String, FinanceCurrencyTotals> currencies;
  final int transactionCount;

  bool get isEmpty => transactionCount == 0;
}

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
    final statementDay = account.statementDay;
    if (statementDay != null && (statementDay < 1 || statementDay > 31)) {
      throw ArgumentError.value(statementDay, 'statementDay', 'Expected a day between 1 and 31');
    }
    final paymentDays = account.paymentDays;
    if (paymentDays != null && (paymentDays < 1 || paymentDays > 60)) {
      throw ArgumentError.value(paymentDays, 'paymentDays', 'Expected days between 1 and 60');
    }
    final creditLimit = account.creditLimitMinor;
    if (creditLimit != null && creditLimit < 0) {
      throw ArgumentError.value(creditLimit, 'creditLimitMinor', 'Credit limit cannot be negative');
    }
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
        creditLimitMinor: Value(account.creditLimitMinor),
        statementDay: Value(account.statementDay),
        paymentDays: Value(account.paymentDays),
        walletAddress: Value(account.walletAddress),
        walletNetwork: Value(account.walletNetwork),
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

  /// Per-currency income/outflow totals for [start]..[end], inclusive.
  ///
  /// Excludes soft-deleted rows and both legs of every transfer, because moving
  /// money between two accounts is not income or spending. The stream reads the
  /// transaction table, so saving or deleting a row refreshes the month card.
  Stream<FinanceMonthTotals> watchFinanceMonthTotals({required LocalDate start, required LocalDate end}) =>
      _financeMonthTotalsQuery(
        start,
        end,
      ).watch().map((rows) => _financeMonthTotalsFromRows(start, end, rows));

  Future<FinanceMonthTotals> readFinanceMonthTotals({
    required LocalDate start,
    required LocalDate end,
  }) async => _financeMonthTotalsFromRows(start, end, await _financeMonthTotalsQuery(start, end).get());

  Selectable<QueryRow> _financeMonthTotalsQuery(LocalDate start, LocalDate end) {
    return customSelect(
      'SELECT currency, '
      'COALESCE(SUM(CASE WHEN direction = ? THEN amount_minor ELSE 0 END), 0) AS in_minor, '
      'COALESCE(SUM(CASE WHEN direction = ? THEN amount_minor ELSE 0 END), 0) AS out_minor, '
      'COUNT(*) AS tx_count '
      'FROM finance_transaction_records '
      'WHERE deleted_at IS NULL AND transfer_group_id IS NULL '
      'AND date_key >= ? AND date_key <= ? '
      'GROUP BY currency ORDER BY currency',
      variables: [
        Variable.withString(FinanceDirection.income.storage),
        Variable.withString(FinanceDirection.expense.storage),
        Variable.withInt(start.key),
        Variable.withInt(end.key),
      ],
      readsFrom: {financeTransactionRecords},
    );
  }

  /// Hard-deletes every finance row and cached rate in one transaction.
  ///
  /// Children go first so the foreign keys stay satisfied. Planner tables,
  /// settings and sync bookkeeping are deliberately untouched: this is the
  /// Finance section's own reset, not the whole-app wipe.
  Future<void> deleteAllFinanceData() async {
    // Receipt bytes live in the shared media cache; delete-all finance must
    // drop those cache entries too (docs/finance §11), without touching
    // sticker media that no finance row references.
    final receiptIds = <String>{};
    final rows = await (select(
      financeTransactionRecords,
    )..where((row) => row.attachmentMediaId.isNotNull())).get();
    for (final row in rows) {
      final id = row.attachmentMediaId;
      if (id != null && isMediaId(id)) receiptIds.add(id);
    }
    await transaction(() async {
      await delete(financeTransactionRecords).go();
      await delete(financeOccurrenceRecords).go();
      await delete(financeRecurringRecords).go();
      await delete(financeCategoryRecords).go();
      await delete(financeAccountRecords).go();
      await delete(fxRateRecords).go();
      for (final id in receiptIds) {
        await (delete(mediaCacheRecords)..where((row) => row.mediaId.equals(id))).go();
      }
    });
    for (final id in receiptIds) {
      try {
        await mediaStore.deleteCached(id);
      } catch (_) {
        // An unreachable cache directory leaves an orphaned file, not data.
      }
    }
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

  // ── recurring payments ──────────────────────────────────────────────────

  /// Validated upsert by id.
  ///
  /// The rules live here, not in the editor, because auto-posting reads these
  /// rows with no screen in front of it: a variable template with
  /// `posting = auto` would otherwise be asked for an amount nobody supplied.
  Future<void> saveFinanceRecurring(FinanceRecurring recurring) async {
    final name = recurring.name.trim();
    if (name.isEmpty) throw ArgumentError.value(recurring.name, 'name', 'Empty recurring name');
    _validateFinanceCurrency(recurring.currency);
    final account = await readFinanceAccount(recurring.accountId);
    if (account == null) {
      throw ArgumentError.value(recurring.accountId, 'accountId', 'Unknown account');
    }
    if (account.currency != recurring.currency.toUpperCase()) {
      throw ArgumentError.value(
        recurring.currency,
        'currency',
        'Must match the account currency (${account.currency})',
      );
    }
    if (recurring.posting == FinancePosting.auto && recurring.amountMode != FinanceAmountMode.fixed) {
      throw ArgumentError('An automatic posting needs a fixed amount');
    }
    switch (recurring.amountMode) {
      case FinanceAmountMode.fixed:
        final amount = recurring.fixedAmountMinor;
        if (amount == null || amount <= 0) {
          throw ArgumentError.value(amount, 'fixedAmountMinor', 'A fixed template needs a positive amount');
        }
      case FinanceAmountMode.variable:
        if (recurring.fixedAmountMinor != null) {
          throw ArgumentError.value(
            recurring.fixedAmountMinor,
            'fixedAmountMinor',
            'A variable template carries no amount',
          );
        }
    }
    // The finance window constructors already keep these fields consistent; the
    // checks stay because a template may arrive from sync or a future importer,
    // not only from the editor.
    final window = recurring.schedule.window;
    switch (window.mode) {
      case FinanceWindowMode.none:
        if (window.payByDay != null || window.windowDays != null) {
          throw ArgumentError('A same-day window carries no pay-by fields');
        }
      case FinanceWindowMode.dayOfMonth:
        final day = window.payByDay;
        if (day == null || day < 1 || day > 31 || window.windowDays != null) {
          throw ArgumentError.value(day, 'payByDay', 'dayOfMonth needs a day in 1..31 and no windowDays');
        }
      case FinanceWindowMode.daysAfter:
        final days = window.windowDays;
        if (days == null || days < 1 || window.payByDay != null) {
          throw ArgumentError.value(days, 'windowDays', 'daysAfter needs at least one day and no payByDay');
        }
    }
    if (recurring.startDate != recurring.schedule.anchor) {
      throw ArgumentError.value(
        recurring.startDate.iso,
        'startDate',
        'Must equal the schedule anchor (${recurring.schedule.anchor.iso})',
      );
    }
    final now = DateTime.now();
    await into(financeRecurringRecords).insertOnConflictUpdate(
      FinanceRecurringRecordsCompanion.insert(
        id: recurring.id,
        name: name,
        direction: recurring.direction.storage,
        accountId: recurring.accountId,
        currency: recurring.currency.toUpperCase(),
        amountMode: recurring.amountMode.storage,
        fixedAmountMinor: Value(recurring.fixedAmountMinor),
        categoryId: Value(recurring.categoryId),
        payee: Value(recurring.payee),
        recurrenceJson: jsonEncode(recurring.schedule.recurrence.toJson()),
        windowMode: Value(window.mode.name),
        payByDay: Value(window.payByDay),
        windowDays: Value(window.windowDays),
        posting: Value(recurring.posting.storage),
        reminderOffsetsJson: Value(jsonEncode(recurring.reminderOffsets)),
        startDateKey: recurring.startDate.key,
        active: Value(recurring.active),
        notes: Value(recurring.notes),
        createdAt: recurring.createdAt,
        updatedAt: now,
        deletedAt: Value(recurring.deletedAt),
      ),
    );
  }

  Stream<List<FinanceRecurring>> watchFinanceRecurring({bool includeInactive = false}) {
    final query = select(financeRecurringRecords)
      ..where((row) => row.deletedAt.isNull())
      ..orderBy([(row) => OrderingTerm(expression: row.name)]);
    if (!includeInactive) query.where((row) => row.active.equals(true));
    return query.watch().map((rows) => rows.map(_financeRecurringFromRow).toList());
  }

  Future<List<FinanceRecurring>> readFinanceRecurring({bool includeInactive = false}) async {
    final query = select(financeRecurringRecords)
      ..where((row) => row.deletedAt.isNull())
      ..orderBy([(row) => OrderingTerm(expression: row.name)]);
    if (!includeInactive) query.where((row) => row.active.equals(true));
    return (await query.get()).map(_financeRecurringFromRow).toList();
  }

  /// Materialises every occurrence due inside [from]..[to].
  ///
  /// The unique index on (template, occurrence date) makes a second run a
  /// no-op, so callers can ask for the same horizon on every open. Only rows
  /// that were actually missing are counted, which keeps the return value
  /// honest even though the insert itself also ignores conflicts.
  Future<int> generateFinanceOccurrences({
    required LocalDate from,
    required LocalDate to,
    DateTime? now,
  }) async {
    if (to.isBefore(from)) return 0;
    final stamp = now ?? DateTime.now();
    final templates = await (select(
      financeRecurringRecords,
    )..where((row) => row.deletedAt.isNull() & row.active.equals(true))).get();
    var inserted = 0;
    for (final row in templates) {
      final template = _financeRecurringFromRow(row);
      final dates = template.schedule.occurrencesBetween(from, to);
      if (dates.isEmpty) continue;
      final existing =
          (await (select(financeOccurrenceRecords)..where(
                    (occurrence) =>
                        occurrence.recurringId.equals(row.id) &
                        occurrence.occurrenceDateKey.isBiggerOrEqualValue(from.key) &
                        occurrence.occurrenceDateKey.isSmallerOrEqualValue(to.key),
                  ))
                  .get())
              .map((occurrence) => occurrence.occurrenceDateKey)
              .toSet();
      for (final date in dates) {
        if (existing.contains(date.dueDate.key)) continue;
        await into(financeOccurrenceRecords).insert(
          FinanceOccurrenceRecordsCompanion.insert(
            id: '${row.id}-${date.dueDate.key}',
            recurringId: row.id,
            occurrenceDateKey: date.dueDate.key,
            dueDateKey: date.dueDate.key,
            windowEndKey: date.closes.key,
            status: Value(FinanceOccurrenceStatus.upcoming.storage),
            amountMinor: Value(template.isFixed ? template.fixedAmountMinor : null),
            note: const Value(''),
            createdAt: stamp,
            updatedAt: stamp,
          ),
          mode: InsertMode.insertOrIgnore,
        );
        inserted++;
      }
    }
    return inserted;
  }

  Stream<List<FinanceOccurrence>> watchFinanceOccurrences({
    String? recurringId,
    LocalDate? start,
    LocalDate? end,
    Set<FinanceOccurrenceStatus>? statuses,
  }) => _financeOccurrenceQuery(
    recurringId: recurringId,
    start: start,
    end: end,
    statuses: statuses,
  ).watch().map(_financeOccurrencesFromRows);

  Future<List<FinanceOccurrence>> readFinanceOccurrences({
    String? recurringId,
    LocalDate? start,
    LocalDate? end,
    Set<FinanceOccurrenceStatus>? statuses,
  }) async => _financeOccurrencesFromRows(
    await _financeOccurrenceQuery(recurringId: recurringId, start: start, end: end, statuses: statuses).get(),
  );

  Selectable<TypedResult> _financeOccurrenceQuery({
    String? recurringId,
    LocalDate? start,
    LocalDate? end,
    Set<FinanceOccurrenceStatus>? statuses,
  }) {
    final query = select(financeOccurrenceRecords).join([
      innerJoin(
        financeRecurringRecords,
        financeRecurringRecords.id.equalsExp(financeOccurrenceRecords.recurringId),
      ),
    ]);
    query.where(financeRecurringRecords.deletedAt.isNull());
    if (recurringId != null) query.where(financeOccurrenceRecords.recurringId.equals(recurringId));
    // An obligation matters from its due date until its window closes, so a
    // range picks rows that overlap it rather than only rows due inside it.
    if (start != null) {
      query.where(financeOccurrenceRecords.windowEndKey.isBiggerOrEqualValue(start.key));
    }
    if (end != null) query.where(financeOccurrenceRecords.dueDateKey.isSmallerOrEqualValue(end.key));
    if (statuses != null && statuses.isNotEmpty) {
      query.where(financeOccurrenceRecords.status.isIn([for (final status in statuses) status.storage]));
    }
    query.orderBy([
      OrderingTerm(expression: financeOccurrenceRecords.windowEndKey),
      OrderingTerm(expression: financeRecurringRecords.name),
    ]);
    return query;
  }

  List<FinanceOccurrence> _financeOccurrencesFromRows(List<TypedResult> rows) => [
    for (final row in rows) _financeOccurrenceFromRow(row.readTable(financeOccurrenceRecords)),
  ];

  /// Posts one occurrence and its ledger row in one transaction.
  ///
  /// The transaction id derives from the occurrence id, so a retry meets the
  /// primary key instead of moving the money twice. The template only supplies
  /// the account, payee and direction; the amount and date are the ones the
  /// user confirmed.
  Future<String> payFinanceOccurrence({
    required String occurrenceId,
    required int amountMinor,
    required LocalDate paidOn,
    String? note,
    FxSnapshot? fx,
  }) async {
    final transactionId = 'recurring-$occurrenceId';
    return transaction(() async {
      final occurrenceRow = await (select(
        financeOccurrenceRecords,
      )..where((row) => row.id.equals(occurrenceId))).getSingleOrNull();
      if (occurrenceRow == null) {
        throw StateError('Unknown finance occurrence $occurrenceId');
      }
      final status = FinanceOccurrenceStatus.parse(occurrenceRow.status);
      if (status == FinanceOccurrenceStatus.paid || status == FinanceOccurrenceStatus.autoPosted) {
        throw StateError('Occurrence $occurrenceId is already paid');
      }
      if (amountMinor <= 0) {
        throw ArgumentError.value(amountMinor, 'amountMinor', 'Must be positive');
      }
      final templateRow = await (select(
        financeRecurringRecords,
      )..where((row) => row.id.equals(occurrenceRow.recurringId))).getSingleOrNull();
      if (templateRow == null) {
        throw StateError('Occurrence $occurrenceId has no template');
      }
      final template = _financeRecurringFromRow(templateRow);
      final account = await readFinanceAccount(template.accountId);
      if (account == null) {
        throw StateError('Template ${template.id} points at a missing account');
      }
      if (account.currency != template.currency) {
        throw ArgumentError.value(
          amountMinor,
          'amountMinor',
          'Posted amount must be in ${template.currency}',
        );
      }
      final now = DateTime.now();
      await into(financeTransactionRecords).insert(
        FinanceTransactionRecordsCompanion.insert(
          id: transactionId,
          accountId: template.accountId,
          dateKey: paidOn.key,
          direction: template.direction.storage,
          amountMinor: amountMinor,
          currency: template.currency,
          categoryId: Value(template.categoryId),
          payee: Value(template.payee),
          notes: Value(note ?? ''),
          recurringId: Value(template.id),
          occurrenceDateKey: Value(occurrenceRow.occurrenceDateKey),
          fxRate: Value(fx?.rateText),
          fxRateDateKey: Value(fx?.rateDate?.key),
          fxSource: Value(fx?.source),
          fxConvertedMinor: Value(fx?.convertedMinor),
          fxDisplayCurrency: Value(fx?.displayCurrency),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await (update(financeOccurrenceRecords)..where((row) => row.id.equals(occurrenceId))).write(
        FinanceOccurrenceRecordsCompanion(
          status: Value(FinanceOccurrenceStatus.paid.storage),
          amountMinor: Value(amountMinor),
          paidAt: Value(now),
          transactionId: Value(transactionId),
          updatedAt: Value(now),
        ),
      );
      return transactionId;
    });
  }

  /// Marks one occurrence skipped. Nothing is written to the ledger, so the
  /// balance and the transaction list stay untouched.
  Future<void> skipFinanceOccurrence(String occurrenceId) async {
    final row = await (select(
      financeOccurrenceRecords,
    )..where((row) => row.id.equals(occurrenceId))).getSingleOrNull();
    if (row == null) throw StateError('Unknown finance occurrence $occurrenceId');
    final status = FinanceOccurrenceStatus.parse(row.status);
    if (status == FinanceOccurrenceStatus.paid || status == FinanceOccurrenceStatus.autoPosted) {
      throw StateError('Occurrence $occurrenceId is already paid');
    }
    await (update(financeOccurrenceRecords)..where((row) => row.id.equals(occurrenceId))).write(
      FinanceOccurrenceRecordsCompanion(
        status: Value(FinanceOccurrenceStatus.skipped.storage),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Posts the newest due occurrence of every active automatic template.
  ///
  /// At most one occurrence per template per call, at its due date but flagged
  /// `postedLate` when today is past it: opening the app after a week away must
  /// not backfill a month of bills. Only the newest due occurrence is a
  /// candidate; if it was already paid or skipped, older misses stay upcoming
  /// and surface as overdue instead of being posted behind the user's back.
  Future<int> autoPostDueFinanceOccurrences({required LocalDate today, DateTime? now}) async {
    final stamp = now ?? DateTime.now();
    final templates =
        await (select(financeRecurringRecords)..where(
              (row) =>
                  row.deletedAt.isNull() &
                  row.active.equals(true) &
                  row.posting.equals(FinancePosting.auto.storage),
            ))
            .get();
    var posted = 0;
    for (final row in templates) {
      final latest =
          await (select(financeOccurrenceRecords)
                ..where(
                  (occurrence) =>
                      occurrence.recurringId.equals(row.id) &
                      occurrence.dueDateKey.isSmallerOrEqualValue(today.key),
                )
                ..orderBy([
                  (occurrence) => OrderingTerm(expression: occurrence.dueDateKey, mode: OrderingMode.desc),
                ])
                ..limit(1))
              .getSingleOrNull();
      if (latest == null) continue;
      if (FinanceOccurrenceStatus.parse(latest.status) != FinanceOccurrenceStatus.upcoming) continue;
      if (latest.transactionId != null) continue;
      final template = _financeRecurringFromRow(row);
      final amount = template.fixedAmountMinor;
      if (amount == null) continue;
      final dueDate = LocalDate.fromKey(latest.dueDateKey);
      final postedLate = today.isAfter(dueDate);
      await transaction(() async {
        final transactionId = await payFinanceOccurrence(
          occurrenceId: latest.id,
          amountMinor: amount,
          paidOn: dueDate,
        );
        await (update(
          financeOccurrenceRecords,
        )..where((occurrence) => occurrence.id.equals(latest.id))).write(
          FinanceOccurrenceRecordsCompanion(
            status: Value(FinanceOccurrenceStatus.autoPosted.storage),
            updatedAt: Value(stamp),
          ),
        );
        await (update(financeTransactionRecords)..where((row) => row.id.equals(transactionId))).write(
          FinanceTransactionRecordsCompanion(postedLate: Value(postedLate), updatedAt: Value(stamp)),
        );
      });
      posted++;
    }
    return posted;
  }

  /// Soft-deletes a template and hard-deletes its still-upcoming occurrences.
  ///
  /// Paid, skipped and auto-posted rows stay for history; upcoming rows would
  /// otherwise sit in the table with no template to explain them.
  Future<void> deleteFinanceRecurring(String id) async {
    final now = DateTime.now();
    await transaction(() async {
      await (update(financeRecurringRecords)..where((row) => row.id.equals(id))).write(
        FinanceRecurringRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await (delete(financeOccurrenceRecords)..where(
            (row) => row.recurringId.equals(id) & row.status.equals(FinanceOccurrenceStatus.upcoming.storage),
          ))
          .go();
    });
  }
}

void _validateFinanceCurrency(String currency) {
  // Three-letter ISO codes plus the four-letter crypto assets (USDC, USDT,
  // AAVE...). The catalog is the source of names; this only blocks junk.
  if (!RegExp(r'^[A-Z]{3,5}$').hasMatch(currency.toUpperCase())) {
    throw ArgumentError.value(currency, 'currency', 'Expected a currency or asset code');
  }
}

FinanceMonthTotals _financeMonthTotalsFromRows(LocalDate start, LocalDate end, List<QueryRow> rows) {
  final currencies = <String, FinanceCurrencyTotals>{};
  var count = 0;
  for (final row in rows) {
    final currency = row.read<String>('currency');
    currencies[currency] = FinanceCurrencyTotals(
      currency: currency,
      inMinor: row.read<int>('in_minor'),
      outMinor: row.read<int>('out_minor'),
    );
    count += row.read<int>('tx_count');
  }
  return FinanceMonthTotals(
    monthStart: start,
    monthEnd: end,
    currencies: currencies,
    transactionCount: count,
  );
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
  creditLimitMinor: row.creditLimitMinor,
  statementDay: row.statementDay,
  paymentDays: row.paymentDays,
  walletAddress: row.walletAddress,
  walletNetwork: row.walletNetwork,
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

FinanceRecurring _financeRecurringFromRow(FinanceRecurringRow row) {
  final anchor = LocalDate.fromKey(row.startDateKey);
  return FinanceRecurring(
    id: row.id,
    name: row.name,
    direction: FinanceDirection.parse(row.direction),
    accountId: row.accountId,
    currency: row.currency,
    amountMode: FinanceAmountMode.parse(row.amountMode),
    fixedAmountMinor: row.fixedAmountMinor,
    categoryId: row.categoryId,
    payee: row.payee,
    schedule: FinanceSchedule(
      recurrence: RecurrenceRule.fromJson(Map<String, Object?>.from(jsonDecode(row.recurrenceJson) as Map)),
      anchor: anchor,
      window: _financeWindowFromRow(row),
    ),
    posting: FinancePosting.parse(row.posting),
    reminderOffsets: _decodeReminderOffsets(row.reminderOffsetsJson),
    startDate: anchor,
    active: row.active,
    notes: row.notes,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );
}

FinanceWindow _financeWindowFromRow(FinanceRecurringRow row) {
  switch (FinanceWindowMode.values.byName(row.windowMode)) {
    case FinanceWindowMode.none:
      return const FinanceWindow.none();
    case FinanceWindowMode.dayOfMonth:
      return FinanceWindow.dayOfMonth(row.payByDay ?? 1);
    case FinanceWindowMode.daysAfter:
      return FinanceWindow.daysAfter(row.windowDays ?? 1);
  }
}

List<int> _decodeReminderOffsets(String source) {
  final decoded = jsonDecode(source);
  if (decoded is! List) return const <int>[];
  return [
    for (final value in decoded)
      if (value is int) value,
  ];
}

FinanceOccurrence _financeOccurrenceFromRow(FinanceOccurrenceRow row) => FinanceOccurrence(
  id: row.id,
  recurringId: row.recurringId,
  occurrenceDate: LocalDate.fromKey(row.occurrenceDateKey),
  dueDate: LocalDate.fromKey(row.dueDateKey),
  windowEnd: LocalDate.fromKey(row.windowEndKey),
  status: FinanceOccurrenceStatus.parse(row.status),
  amountMinor: row.amountMinor,
  paidAt: row.paidAt,
  transactionId: row.transactionId,
  note: row.note,
  createdAt: row.createdAt,
  updatedAt: row.updatedAt,
);
