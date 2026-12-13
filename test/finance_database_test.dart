import 'dart:ffi';

import 'package:drift/drift.dart' show Value, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sqlite3/open.dart';

void main() {
  // Fedora ships the runtime library as libsqlite3.so.0, not the unversioned
  // dev symlink package:sqlite3 looks for by default.
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  });

  late AppDatabase database;
  final now = DateTime.utc(2026, 12, 13, 9);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    await database.seedDefaults();
  });

  tearDown(() => database.close());

  Future<void> addAccount({String id = 'acc', int opening = 0, String currency = 'COP'}) {
    return database
        .into(database.financeAccountRecords)
        .insert(
          FinanceAccountRecordsCompanion.insert(
            id: id,
            name: 'Banco Atlántida',
            currency: currency,
            openingBalanceMinor: Value(opening),
            openingDateKey: 20261201,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> addTransaction({
    required String id,
    required String direction,
    required int amountMinor,
    String? recurringId,
    int? occurrenceDateKey,
    String? categoryId,
    String? transferGroupId,
    String? fxRate,
    int? fxConvertedMinor,
    String? fxDisplayCurrency,
  }) {
    return database
        .into(database.financeTransactionRecords)
        .insert(
          FinanceTransactionRecordsCompanion.insert(
            id: id,
            accountId: 'acc',
            dateKey: 20261213,
            direction: direction,
            amountMinor: amountMinor,
            currency: 'COP',
            categoryId: Value(categoryId),
            recurringId: Value(recurringId),
            occurrenceDateKey: Value(occurrenceDateKey),
            transferGroupId: Value(transferGroupId),
            fxRate: Value(fxRate),
            fxConvertedMinor: Value(fxConvertedMinor),
            fxDisplayCurrency: Value(fxDisplayCurrency),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> addRecurring(String id) {
    return database
        .into(database.financeRecurringRecords)
        .insert(
          FinanceRecurringRecordsCompanion.insert(
            id: id,
            name: 'Condominio',
            direction: 'out',
            accountId: 'acc',
            currency: 'COP',
            amountMode: 'variable',
            recurrenceJson: '{"frequency":"monthly","interval":1,"monthDay":1}',
            windowMode: const Value('dayOfMonth'),
            payByDay: const Value(11),
            startDateKey: 20260101,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> addOccurrence({
    String id = 'occ-1',
    String recurringId = 'condo',
    int occurrenceDateKey = 20270101,
  }) {
    return database
        .into(database.financeOccurrenceRecords)
        .insert(
          FinanceOccurrenceRecordsCompanion.insert(
            id: id,
            recurringId: recurringId,
            occurrenceDateKey: occurrenceDateKey,
            dueDateKey: occurrenceDateKey,
            windowEndKey: 20270111,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  test('stores an account and derives its balance from the ledger', () async {
    await addAccount(opening: 1000000);
    await addTransaction(id: 'out-1', direction: 'out', amountMinor: 250000);
    await addTransaction(id: 'in-1', direction: 'in', amountMinor: 50000);

    final row = await database
        .customSelect(
          'SELECT finance_account_records.opening_balance_minor + '
          'COALESCE(SUM(CASE WHEN direction = ? THEN amount_minor ELSE -amount_minor END), 0) AS balance '
          'FROM finance_account_records '
          'LEFT JOIN finance_transaction_records ON finance_transaction_records.account_id = finance_account_records.id '
          'WHERE finance_account_records.id = ?',
          variables: [Variable.withString('in'), Variable.withString('acc')],
        )
        .getSingle();

    expect(row.read<int>('balance'), 800000);
  });

  test('keeps the exchange-rate snapshot on the transaction', () async {
    await addAccount();
    await addTransaction(
      id: 'historical',
      direction: 'out',
      amountMinor: 25000000,
      fxRate: '4414.16',
      fxConvertedMinor: 5664,
      fxDisplayCurrency: 'USD',
    );

    final row = await (database.select(
      database.financeTransactionRecords,
    )..where((row) => row.id.equals('historical'))).getSingle();
    expect(row.fxRate, '4414.16');
    expect(row.fxConvertedMinor, 5664);
    expect(row.fxDisplayCurrency, 'USD');
  });

  test('one occurrence per template and date', () async {
    await addAccount();
    await addRecurring('condo');
    await addOccurrence();

    await expectLater(
      addOccurrence(id: 'occ-duplicate'),
      throwsA(isA<SqliteException>().having((error) => error.toString(), 'message', contains('UNIQUE'))),
    );
  });

  test('one posted transaction per occurrence, manual rows unaffected', () async {
    await addAccount();
    await addRecurring('condo');
    await addTransaction(
      id: 'post-1',
      direction: 'out',
      amountMinor: 128400000,
      recurringId: 'condo',
      occurrenceDateKey: 20270101,
    );

    await expectLater(
      addTransaction(
        id: 'post-duplicate',
        direction: 'out',
        amountMinor: 128400000,
        recurringId: 'condo',
        occurrenceDateKey: 20270101,
      ),
      throwsA(isA<SqliteException>().having((error) => error.toString(), 'message', contains('UNIQUE'))),
    );

    // Manual spending has no recurring link, so the partial index must let any
    // number of rows through for the same account and day.
    await addTransaction(id: 'manual-1', direction: 'out', amountMinor: 1000);
    await addTransaction(id: 'manual-2', direction: 'out', amountMinor: 2000);
    final count = await database
        .customSelect('SELECT COUNT(*) AS n FROM finance_transaction_records WHERE recurring_id IS NULL')
        .getSingle();
    expect(count.read<int>('n'), 2);
  });

  test('a transfer is two rows sharing one group id', () async {
    await addAccount();
    await addAccount(id: 'usd', currency: 'USD', opening: 30000);
    await addTransaction(
      id: 'transfer-out',
      direction: 'out',
      amountMinor: 104946000,
      transferGroupId: 'tg-1',
    );
    await database
        .into(database.financeTransactionRecords)
        .insert(
          FinanceTransactionRecordsCompanion.insert(
            id: 'transfer-in',
            accountId: 'usd',
            dateKey: 20261213,
            direction: 'in',
            amountMinor: 30000,
            currency: 'USD',
            transferGroupId: const Value('tg-1'),
            createdAt: now,
            updatedAt: now,
          ),
        );

    final rows = await (database.select(
      database.financeTransactionRecords,
    )..where((row) => row.transferGroupId.equals('tg-1'))).get();
    expect(rows.length, 2);
    expect(rows.map((row) => row.accountId).toSet(), {'acc', 'usd'});
  });

  test('foreign keys stop a transaction without an account', () async {
    await expectLater(
      database
          .into(database.financeTransactionRecords)
          .insert(
            FinanceTransactionRecordsCompanion.insert(
              id: 'no-account',
              accountId: 'missing',
              dateKey: 20261213,
              direction: 'out',
              amountMinor: 100,
              currency: 'COP',
              createdAt: now,
              updatedAt: now,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('the rate cache is keyed by pair and date', () async {
    Future<void> insertRate(String rate) => database
        .into(database.fxRateRecords)
        .insert(
          FxRateRecordsCompanion.insert(
            base: 'USD',
            quote: 'COP',
            rateDateKey: 20261213,
            rateText: rate,
            fetchedAt: now,
          ),
        );

    await insertRate('3507.56');
    await expectLater(insertRate('3508.00'), throwsA(isA<SqliteException>()));

    final row = await database.select(database.fxRateRecords).getSingle();
    expect(row.rateText, '3507.56');
    expect(row.source, 'frankfurter');
  });
}
