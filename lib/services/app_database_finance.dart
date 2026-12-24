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
    final spec = syncEntity('financeAccount');
    await transaction(() async {
      final existing = await (select(
        financeAccountRecords,
      )..where((row) => row.id.equals(account.id))).getSingleOrNull();
      final currency = account.currency.toUpperCase();
      if (existing != null && existing.currency.toUpperCase() != currency) {
        // Changing the asset would reinterpret every stored amount, so it is
        // only allowed before the first movement or recurring template.
        final txRow =
            await (select(financeTransactionRecords)
                  ..where((row) => row.accountId.equals(account.id) & row.deletedAt.isNull())
                  ..limit(1))
                .getSingleOrNull();
        final templateRow =
            await (select(financeRecurringRecords)
                  ..where((row) => row.accountId.equals(account.id) & row.deletedAt.isNull())
                  ..limit(1))
                .getSingleOrNull();
        if (txRow != null || templateRow != null) {
          throw ArgumentError.value(
            account.currency,
            'currency',
            'Cannot change the currency of an account with transactions or recurring templates',
          );
        }
      }
      final before = await readSyncRow(spec, account.id);
      await into(financeAccountRecords).insertOnConflictUpdate(
        FinanceAccountRecordsCompanion.insert(
          id: account.id,
          name: account.name.trim(),
          kind: Value(account.kind.name),
          currency: currency,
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
      await recordSyncAfter(spec, account.id, before: before);
    });
  }

  /// Sets or clears the archive mark. Archiving never touches the ledger.
  Future<void> setFinanceAccountArchived(String id, DateTime? archivedAt) async {
    final spec = syncEntity('financeAccount');
    await transaction(() async {
      final before = await readSyncRow(spec, id);
      await (update(financeAccountRecords)..where((row) => row.id.equals(id))).write(
        FinanceAccountRecordsCompanion(archivedAt: Value(archivedAt), updatedAt: Value(DateTime.now())),
      );
      await recordSyncAfter(spec, id, before: before);
    });
  }

  /// Soft delete. The rows stay for sync tombstones and the ledger keeps its
  /// history; an account with movements should be archived instead.
  ///
  /// Deleting an account is a cascade: its transactions and recurring templates
  /// are soft-deleted too and their pending upcoming occurrences removed, so a
  /// deleted account cannot keep contributing to month totals, CSV or Today.
  Future<void> softDeleteFinanceAccount(String id) {
    return transaction(() async {
      final now = DateTime.now();
      final accountSpec = syncEntity('financeAccount');
      final accountBefore = await readSyncRow(accountSpec, id);
      await (update(financeAccountRecords)..where((row) => row.id.equals(id))).write(
        FinanceAccountRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await recordSyncDelete(accountSpec, id, lastRow: accountBefore);

      final transactionSpec = syncEntity('financeTransaction');
      final transactions = await (select(
        financeTransactionRecords,
      )..where((row) => row.accountId.equals(id) & row.deletedAt.isNull())).get();
      for (final row in transactions) {
        final before = transactionSpec.serialize(row);
        await (update(financeTransactionRecords)..where((item) => item.id.equals(row.id))).write(
          FinanceTransactionRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
        await recordSyncDelete(transactionSpec, row.id, lastRow: before);
      }

      final recurringSpec = syncEntity('financeRecurring');
      final occurrenceSpec = syncEntity('financeOccurrence');
      final templates = await (select(
        financeRecurringRecords,
      )..where((row) => row.accountId.equals(id) & row.deletedAt.isNull())).get();
      for (final template in templates) {
        final before = recurringSpec.serialize(template);
        await (update(financeRecurringRecords)..where((row) => row.id.equals(template.id))).write(
          FinanceRecurringRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
        await recordSyncDelete(recurringSpec, template.id, lastRow: before);
        final upcoming =
            await (select(financeOccurrenceRecords)..where(
                  (row) =>
                      row.recurringId.equals(template.id) &
                      row.status.equals(FinanceOccurrenceStatus.upcoming.storage),
                ))
                .get();
        for (final occurrence in upcoming) {
          final occurrenceBefore = occurrenceSpec.serialize(occurrence);
          await (delete(financeOccurrenceRecords)..where((row) => row.id.equals(occurrence.id))).go();
          await recordSyncDelete(occurrenceSpec, occurrence.id, lastRow: occurrenceBefore);
        }
      }
    });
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
    final spec = syncEntity('financeCategory');
    await transaction(() async {
      for (final seed in missing) {
        await into(financeCategoryRecords).insert(
          FinanceCategoryRecordsCompanion.insert(
            id: seed.id,
            name: seed.name,
            direction: Value(seed.direction.storage),
            icon: Value(seed.icon),
            position: Value(seed.position),
            createdAt: now,
            updatedAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
        final after = await readSyncRow(spec, seed.id);
        if (after != null) await recordSyncUpsert(spec, seed.id, after: after);
      }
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
    final spec = syncEntity('financeCategory');
    await transaction(() async {
      final before = await readSyncRow(spec, category.id);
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
      await recordSyncAfter(spec, category.id, before: before);
    });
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

  Future<void> saveFinanceTransaction(FinanceTransaction entry) async {
    if (entry.amountMinor <= 0) {
      throw ArgumentError.value(entry.amountMinor, 'amountMinor', 'Must be positive');
    }
    final account = await readFinanceAccount(entry.accountId);
    if (account == null) throw ArgumentError.value(entry.accountId, 'accountId', 'Unknown account');
    if (account.currency != entry.currency) {
      throw ArgumentError.value(
        entry.currency,
        'currency',
        'Amount must be in the account currency (${account.currency})',
      );
    }
    final recurrenceKey = entry.recurringId != null && entry.occurrenceDate != null;
    final now = DateTime.now();
    final spec = syncEntity('financeTransaction');
    // A row saved through any path (editor, MCP, capture) records the cached
    // rate at save time when exchange rates are on and the row is foreign.
    final fx =
        entry.fx ??
        await _cachedFinanceFxSnapshot(
          base: entry.currency,
          date: entry.date,
          amountMinor: entry.amountMinor,
        );
    await transaction(() async {
      final before = await readSyncRow(spec, entry.id);
      await into(financeTransactionRecords).insertOnConflictUpdate(
        FinanceTransactionRecordsCompanion.insert(
          id: entry.id,
          accountId: entry.accountId,
          dateKey: entry.date.key,
          direction: entry.direction.storage,
          amountMinor: entry.amountMinor,
          currency: entry.currency,
          categoryId: Value(entry.categoryId),
          payee: Value(entry.payee),
          notes: Value(entry.notes),
          recurringId: Value(entry.recurringId),
          occurrenceDateKey: Value(recurrenceKey ? entry.occurrenceDate!.key : null),
          transferGroupId: Value(entry.transferGroupId),
          attachmentMediaId: Value(entry.attachmentMediaId),
          fxRate: Value(fx?.rateText),
          fxRateDateKey: Value(fx?.rateDate?.key),
          fxSource: Value(fx?.source),
          fxConvertedMinor: Value(fx?.convertedMinor),
          fxDisplayCurrency: Value(fx?.displayCurrency),
          postedLate: Value(entry.postedLate),
          createdAt: entry.createdAt,
          updatedAt: now,
          deletedAt: Value(entry.deletedAt),
        ),
      );
      await recordSyncAfter(spec, entry.id, before: before);
    });
  }

  Future<void> softDeleteFinanceTransaction(String id) async {
    final now = DateTime.now();
    final transactionSpec = syncEntity('financeTransaction');
    await transaction(() async {
      final row = await (select(
        financeTransactionRecords,
      )..where((item) => item.id.equals(id))).getSingleOrNull();
      if (row == null) return;
      final before = transactionSpec.serialize(row);
      await (update(financeTransactionRecords)..where((item) => item.id.equals(id))).write(
        FinanceTransactionRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await recordSyncDelete(transactionSpec, id, lastRow: before);

      final recurringId = row.recurringId;
      if (recurringId == null) return;
      final occurrenceSpec = syncEntity('financeOccurrence');
      final occurrences = await (select(
        financeOccurrenceRecords,
      )..where((item) => item.recurringId.equals(recurringId))).get();
      for (final occurrence in occurrences) {
        final matches =
            occurrence.transactionId == id ||
            (row.occurrenceDateKey != null && occurrence.occurrenceDateKey == row.occurrenceDateKey);
        if (!matches) continue;
        final occurrenceBefore = occurrenceSpec.serialize(occurrence);
        final templateRow = await (select(
          financeRecurringRecords,
        )..where((item) => item.id.equals(recurringId))).getSingleOrNull();
        int? resetAmount;
        if (templateRow != null) {
          final template = _financeRecurringFromRow(templateRow);
          resetAmount = template.isFixed ? template.fixedAmountMinor : null;
        }
        await (update(financeOccurrenceRecords)..where((item) => item.id.equals(occurrence.id))).write(
          FinanceOccurrenceRecordsCompanion(
            status: Value(FinanceOccurrenceStatus.upcoming.storage),
            amountMinor: Value(resetAmount),
            paidAt: const Value<DateTime?>(null),
            transactionId: const Value<String?>(null),
            updatedAt: Value(now),
          ),
        );
        await recordSyncAfter(occurrenceSpec, occurrence.id, before: occurrenceBefore);
      }
    });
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
      final captured = <(SyncEntitySpec, String, Map<String, Object?>)>[];
      Future<void> capture(SyncEntitySpec spec) async {
        final rows = await select(spec.table).get();
        for (final row in rows) {
          final data = spec.serialize(row as DataClass);
          captured.add((spec, spec.rowKey(data), data));
        }
      }

      final accountSpec = syncEntity('financeAccount');
      final categorySpec = syncEntity('financeCategory');
      final recurringSpec = syncEntity('financeRecurring');
      final occurrenceSpec = syncEntity('financeOccurrence');
      final transactionSpec = syncEntity('financeTransaction');
      await capture(transactionSpec);
      await capture(occurrenceSpec);
      await capture(recurringSpec);
      await capture(categorySpec);
      await capture(accountSpec);

      await delete(financeTransactionRecords).go();
      await delete(financeOccurrenceRecords).go();
      await delete(financeRecurringRecords).go();
      await delete(financeCategoryRecords).go();
      await delete(financeAccountRecords).go();
      await delete(fxRateRecords).go();
      for (final id in receiptIds) {
        await (delete(mediaCacheRecords)..where((row) => row.mediaId.equals(id))).go();
      }
      for (final (spec, key, row) in captured) {
        await recordSyncDelete(spec, key, lastRow: row);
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
    FxSnapshot? fromFx;
    FxSnapshot? toFx;
    if (from.currency == to.currency) {
      if (fromAmountMinor != toAmountMinor) {
        throw ArgumentError('Same-currency transfers must move the same amount');
      }
    } else {
      if (rateText.trim().isEmpty) {
        throw ArgumentError('A cross-currency transfer must record the rate used');
      }
      final rate = ExchangeRate.parse(rateText);
      if (rate.convert(fromAmountMinor, fromCurrency: from.currency, toCurrency: to.currency) !=
          toAmountMinor) {
        throw ArgumentError('The recorded rate does not produce the stated amount');
      }
      fromFx = FxSnapshot(
        rateText: rate.value,
        rateDate: date,
        source: 'manual',
        convertedMinor: toAmountMinor,
        displayCurrency: to.currency,
      );
      toFx = FxSnapshot(
        rateText: rate.inverse.value,
        rateDate: date,
        source: 'manual',
        convertedMinor: fromAmountMinor,
        displayCurrency: from.currency,
      );
    }

    final now = DateTime.now();
    final transactionSpec = syncEntity('financeTransaction');
    final outId = '$transferGroupId-out';
    final inId = '$transferGroupId-in';
    await transaction(() async {
      final outBefore = await readSyncRow(transactionSpec, outId);
      final inBefore = await readSyncRow(transactionSpec, inId);
      await into(financeTransactionRecords).insert(
        FinanceTransactionRecordsCompanion.insert(
          id: outId,
          accountId: fromAccountId,
          dateKey: date.key,
          direction: FinanceDirection.expense.storage,
          amountMinor: fromAmountMinor,
          currency: from.currency,
          transferGroupId: Value(transferGroupId),
          notes: Value(note),
          fxRate: Value(fromFx?.rateText),
          fxRateDateKey: Value(fromFx?.rateDate?.key),
          fxSource: Value(fromFx?.source),
          fxConvertedMinor: Value(fromFx?.convertedMinor),
          fxDisplayCurrency: Value(fromFx?.displayCurrency),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await recordSyncAfter(transactionSpec, outId, before: outBefore);
      await into(financeTransactionRecords).insert(
        FinanceTransactionRecordsCompanion.insert(
          id: inId,
          accountId: toAccountId,
          dateKey: date.key,
          direction: FinanceDirection.income.storage,
          amountMinor: toAmountMinor,
          currency: to.currency,
          transferGroupId: Value(transferGroupId),
          notes: Value(note),
          fxRate: Value(toFx?.rateText),
          fxRateDateKey: Value(toFx?.rateDate?.key),
          fxSource: Value(toFx?.source),
          fxConvertedMinor: Value(toFx?.convertedMinor),
          fxDisplayCurrency: Value(toFx?.displayCurrency),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await recordSyncAfter(transactionSpec, inId, before: inBefore);
    });
    return transferGroupId;
  }

  /// Soft-deletes both rows of a transfer at once.
  Future<void> softDeleteFinanceTransfer(String transferGroupId) async {
    final now = DateTime.now();
    final spec = syncEntity('financeTransaction');
    await transaction(() async {
      final rows = await (select(
        financeTransactionRecords,
      )..where((row) => row.transferGroupId.equals(transferGroupId))).get();
      if (rows.isEmpty) return;
      final before = [for (final row in rows) (row.id, spec.serialize(row))];
      await (update(financeTransactionRecords)..where((row) => row.transferGroupId.equals(transferGroupId)))
          .write(FinanceTransactionRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)));
      for (final (id, lastRow) in before) {
        await recordSyncDelete(spec, id, lastRow: lastRow);
      }
    });
  }

  // ── recurring payments ──────────────────────────────────────────────────

  /// Validated upsert by id.
  ///
  /// The rules live here, not in the editor, because auto-posting reads these
  /// rows with no screen in front of it: a variable template with
  /// `posting = auto` would otherwise be asked for an amount nobody supplied.
  Future<void> saveFinanceRecurring(FinanceRecurring recurring, {LocalDate? today}) async {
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
    final spec = syncEntity('financeRecurring');
    final occurrenceSpec = syncEntity('financeOccurrence');
    await transaction(() async {
      final before = await readSyncRow(spec, recurring.id);
      if (today != null && before != null) {
        // Editing or pausing a template must not leave stale future
        // obligations behind. Paid, skipped and already-past rows stay.
        final stale =
            await (select(financeOccurrenceRecords)..where(
                  (row) =>
                      row.recurringId.equals(recurring.id) &
                      row.status.equals(FinanceOccurrenceStatus.upcoming.storage) &
                      row.occurrenceDateKey.isBiggerOrEqualValue(today.key),
                ))
                .get();
        for (final row in stale) {
          final lastRow = occurrenceSpec.serialize(row);
          await (delete(financeOccurrenceRecords)..where((item) => item.id.equals(row.id))).go();
          await recordSyncDelete(occurrenceSpec, row.id, lastRow: lastRow);
        }
      }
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
      await recordSyncAfter(spec, recurring.id, before: before);
      if (today != null && recurring.active && recurring.deletedAt == null) {
        final row = await (select(
          financeRecurringRecords,
        )..where((item) => item.id.equals(recurring.id))).getSingleOrNull();
        if (row != null) {
          await _materializeFinanceOccurrencesForTemplate(
            row,
            from: today,
            to: today.addDays(120),
            stamp: now,
          );
        }
      }
    });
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
      inserted += await _materializeFinanceOccurrencesForTemplate(row, from: from, to: to, stamp: stamp);
    }
    return inserted;
  }

  /// Materialises the rolling horizon plus every active template's previous due
  /// occurrence on or before [today].
  ///
  /// A template restored from a backup, copied from a peer or created with a
  /// backdated start can have its latest due date before today's horizon. Giving
  /// each template one bounded lookback lets auto-posting catch up once without
  /// materialising months of history.
  Future<int> generateFinanceOccurrencesForMaintenance({required LocalDate today, DateTime? now}) async {
    final stamp = now ?? DateTime.now();
    final horizon = today.addDays(120);
    final templates = await (select(
      financeRecurringRecords,
    )..where((row) => row.deletedAt.isNull() & row.active.equals(true))).get();
    var inserted = 0;
    for (final row in templates) {
      final template = _financeRecurringFromRow(row);
      final previous = _previousFinanceDueDate(template.schedule, today);
      final from = previous ?? today;
      inserted += await _materializeFinanceOccurrencesForTemplate(row, from: from, to: horizon, stamp: stamp);
    }
    return inserted;
  }

  Future<int> _materializeFinanceOccurrencesForTemplate(
    FinanceRecurringRow row, {
    required LocalDate from,
    required LocalDate to,
    required DateTime stamp,
  }) async {
    if (to.isBefore(from)) return 0;
    final template = _financeRecurringFromRow(row);
    final dates = template.schedule.occurrencesBetween(from, to);
    if (dates.isEmpty) return 0;
    final occurrenceSpec = syncEntity('financeOccurrence');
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
    var inserted = 0;
    for (final date in dates) {
      if (existing.contains(date.dueDate.key)) continue;
      final id = '${row.id}-${date.dueDate.key}';
      final before = await readSyncRow(occurrenceSpec, id);
      if (before != null) continue;
      await into(financeOccurrenceRecords).insert(
        FinanceOccurrenceRecordsCompanion.insert(
          id: id,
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
      final after = await readSyncRow(occurrenceSpec, id);
      if (after == null) continue;
      await recordSyncUpsert(occurrenceSpec, id, before: before, after: after);
      inserted++;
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
    final transactionSpec = syncEntity('financeTransaction');
    final occurrenceSpec = syncEntity('financeOccurrence');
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
      if (templateRow.deletedAt != null) {
        throw StateError('Occurrence $occurrenceId belongs to a deleted template');
      }
      final template = _financeRecurringFromRow(templateRow);
      final account = await readFinanceAccount(template.accountId);
      if (account == null) {
        throw StateError('Template ${template.id} points at a missing account');
      }
      if (account.deletedAt != null) {
        throw StateError('Template ${template.id} points at a deleted account');
      }
      if (account.currency != template.currency) {
        throw ArgumentError.value(
          amountMinor,
          'amountMinor',
          'Posted amount must be in ${template.currency}',
        );
      }
      final now = DateTime.now();
      final existingTransaction = await (select(
        financeTransactionRecords,
      )..where((row) => row.id.equals(transactionId))).getSingleOrNull();
      final transactionBefore = await readSyncRow(transactionSpec, transactionId);
      await into(financeTransactionRecords).insertOnConflictUpdate(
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
          postedLate: const Value(false),
          createdAt: existingTransaction?.createdAt ?? now,
          updatedAt: now,
          deletedAt: const Value<DateTime?>(null),
        ),
      );
      await recordSyncAfter(transactionSpec, transactionId, before: transactionBefore);
      final occurrenceBefore = await readSyncRow(occurrenceSpec, occurrenceId);
      await (update(financeOccurrenceRecords)..where((row) => row.id.equals(occurrenceId))).write(
        FinanceOccurrenceRecordsCompanion(
          status: Value(FinanceOccurrenceStatus.paid.storage),
          amountMinor: Value(amountMinor),
          paidAt: Value(now),
          transactionId: Value(transactionId),
          updatedAt: Value(now),
        ),
      );
      await recordSyncAfter(occurrenceSpec, occurrenceId, before: occurrenceBefore);
      return transactionId;
    });
  }

  /// Marks one occurrence skipped. Nothing is written to the ledger, so the
  /// balance and the transaction list stay untouched.
  Future<void> skipFinanceOccurrence(String occurrenceId) async {
    final spec = syncEntity('financeOccurrence');
    await transaction(() async {
      final row = await (select(
        financeOccurrenceRecords,
      )..where((item) => item.id.equals(occurrenceId))).getSingleOrNull();
      if (row == null) throw StateError('Unknown finance occurrence $occurrenceId');
      final status = FinanceOccurrenceStatus.parse(row.status);
      if (status == FinanceOccurrenceStatus.paid || status == FinanceOccurrenceStatus.autoPosted) {
        throw StateError('Occurrence $occurrenceId is already paid');
      }
      final before = await readSyncRow(spec, occurrenceId);
      await (update(financeOccurrenceRecords)..where((item) => item.id.equals(occurrenceId))).write(
        FinanceOccurrenceRecordsCompanion(
          status: Value(FinanceOccurrenceStatus.skipped.storage),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await recordSyncAfter(spec, occurrenceId, before: before);
    });
  }

  /// Posts the newest due occurrence of every active automatic template.
  ///
  /// At most one occurrence per template per call, at its due date but flagged
  /// `postedLate` when today is past it: opening the app after a week away must
  /// not backfill a month of bills. Only the newest due occurrence is a
  /// candidate; if it was already paid or skipped, older misses stay upcoming
  /// and surface as overdue instead of being posted behind the user's back.
  Future<FxSnapshot?> _cachedFinanceFxSnapshot({
    required String base,
    required LocalDate date,
    required int amountMinor,
  }) async {
    final settings = await readSettings();
    final online = settings['onlineEnabled'] == 'true';
    final fxEnabled = settings['financeFxEnabled'] == 'true';
    if (!online || !fxEnabled) return null;
    final display = (settings['financeDisplayCurrency'] ?? '').toUpperCase();
    if (display.isEmpty || base.toUpperCase() == display) return null;
    final cached = await readLatestFxRate(base, display, notAfter: date);
    if (cached == null) return null;
    try {
      final converted = ExchangeRate.parse(cached.rateText)
          .convert(amountMinor, fromCurrency: base, toCurrency: display);
      return FxSnapshot(
        rateText: cached.rateText,
        rateDate: cached.date,
        source: cached.source,
        convertedMinor: converted,
        displayCurrency: display,
      );
    } catch (_) {
      return null;
    }
  }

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
    final settingRows = await select(settingRecords).get();
    final settings = {for (final row in settingRows) row.key: row.value};
    final fxOnline = settings['financeFxEnabled'] == 'true' && settings['onlineEnabled'] == 'true';
    final displayCurrency = (settings['financeDisplayCurrency'] ?? '').trim().toUpperCase();
    final occurrenceSpec = syncEntity('financeOccurrence');
    final transactionSpec = syncEntity('financeTransaction');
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
      FxSnapshot? fx;
      if (fxOnline && displayCurrency.isNotEmpty && template.currency.toUpperCase() != displayCurrency) {
        final cached = await readLatestFxRate(template.currency, displayCurrency, notAfter: dueDate);
        if (cached != null) {
          try {
            final converted = ExchangeRate.parse(cached.rateText)
                .convert(amount, fromCurrency: template.currency, toCurrency: displayCurrency);
            fx = FxSnapshot(
              rateText: cached.rateText,
              rateDate: cached.date,
              source: cached.source,
              convertedMinor: converted,
              displayCurrency: displayCurrency,
            );
          } catch (_) {
            // A malformed or unsupported cached row leaves the snapshot absent.
          }
        }
      }
      await transaction(() async {
        final transactionId = await payFinanceOccurrence(
          occurrenceId: latest.id,
          amountMinor: amount,
          paidOn: dueDate,
          fx: fx,
        );
        final occurrenceBefore = await readSyncRow(occurrenceSpec, latest.id);
        await (update(
          financeOccurrenceRecords,
        )..where((occurrence) => occurrence.id.equals(latest.id))).write(
          FinanceOccurrenceRecordsCompanion(
            status: Value(FinanceOccurrenceStatus.autoPosted.storage),
            updatedAt: Value(stamp),
          ),
        );
        await recordSyncAfter(occurrenceSpec, latest.id, before: occurrenceBefore);
        final transactionBefore = await readSyncRow(transactionSpec, transactionId);
        await (update(financeTransactionRecords)..where((row) => row.id.equals(transactionId))).write(
          FinanceTransactionRecordsCompanion(postedLate: Value(postedLate), updatedAt: Value(stamp)),
        );
        await recordSyncAfter(transactionSpec, transactionId, before: transactionBefore);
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
    final spec = syncEntity('financeRecurring');
    final occurrenceSpec = syncEntity('financeOccurrence');
    await transaction(() async {
      final before = await readSyncRow(spec, id);
      await (update(financeRecurringRecords)..where((row) => row.id.equals(id))).write(
        FinanceRecurringRecordsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await recordSyncDelete(spec, id, lastRow: before);
      final upcoming =
          await (select(financeOccurrenceRecords)..where(
                (row) =>
                    row.recurringId.equals(id) & row.status.equals(FinanceOccurrenceStatus.upcoming.storage),
              ))
              .get();
      for (final occurrence in upcoming) {
        final lastRow = occurrenceSpec.serialize(occurrence);
        await (delete(financeOccurrenceRecords)..where((row) => row.id.equals(occurrence.id))).go();
        await recordSyncDelete(occurrenceSpec, occurrence.id, lastRow: lastRow);
      }
    });
  }
}

LocalDate? _previousFinanceDueDate(FinanceSchedule schedule, LocalDate date) {
  final anchor = schedule.anchor;
  if (date.isBefore(anchor)) return null;
  final rule = schedule.recurrence;
  final initialWindow = switch (rule.frequency) {
    RecurrenceFrequency.daily => 2 * (rule.interval + 1),
    RecurrenceFrequency.weekly => 2 * (7 * rule.interval + 7),
    RecurrenceFrequency.monthly => 2 * (31 * rule.interval + 31),
    RecurrenceFrequency.yearly => 2 * (366 * rule.interval + 366),
  };
  final cap = RecurrenceRule.maxRangeDays;
  var window = initialWindow < 1 ? 1 : (initialWindow > cap ? cap : initialWindow);
  while (true) {
    final start = LocalDate.max(anchor, date.addDays(-window));
    final dates = schedule.occurrencesBetween(start, date);
    if (dates.isNotEmpty) return dates.last.dueDate;
    if (!start.isAfter(anchor) || window >= cap) return null;
    final next = window * 2;
    window = next > cap ? cap : next;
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
