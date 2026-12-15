import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  });

  late AppDatabase database;
  late FinanceRepository repository;
  final now = DateTime.utc(2026, 12, 13, 9);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    repository = FinanceRepository(database);
    await repository.ensureDefaults();
  });

  tearDown(() => database.close());

  FinanceAccount account({
    String id = 'acc',
    String currency = 'COP',
    int opening = 0,
    FinanceAccountKind kind = FinanceAccountKind.bank,
  }) => FinanceAccount(
    id: id,
    name: 'Banco Atlántida',
    kind: kind,
    currency: currency,
    openingBalanceMinor: opening,
    openingDate: LocalDate.parse('2026-12-01'),
    createdAt: now,
    updatedAt: now,
  );

  FinanceTransaction transaction({
    required String id,
    String accountId = 'acc',
    FinanceDirection direction = FinanceDirection.expense,
    int amountMinor = 1000,
    String currency = 'COP',
    String? categoryId,
    LocalDate? date,
  }) => FinanceTransaction(
    id: id,
    accountId: accountId,
    date: date ?? LocalDate.parse('2026-12-13'),
    direction: direction,
    amountMinor: amountMinor,
    currency: currency,
    categoryId: categoryId,
    createdAt: now,
    updatedAt: now,
  );

  test('seeds the default categories exactly once', () async {
    final first = await repository.readCategories();
    expect(first.length, 8);
    expect(first.where((category) => category.direction == FinanceDirection.income).single.name, 'Salary');

    await repository.ensureDefaults();
    expect((await repository.readCategories()).length, 8);
  });

  test('saves and reads an account with its dated anchor', () async {
    await repository.saveAccount(account(opening: 842000000));

    final saved = (await repository.readAccounts()).single;
    expect(saved.name, 'Banco Atlántida');
    expect(saved.kind, FinanceAccountKind.bank);
    expect(saved.currency, 'COP');
    expect(saved.openingBalanceMinor, 842000000);
    expect(saved.openingDate, LocalDate.parse('2026-12-01'));
    expect(saved.isCard, isFalse);
  });

  test('derives the balance from the ledger', () async {
    await repository.saveAccount(account(opening: 1000000));
    await repository.saveTransaction(transaction(id: 'out', amountMinor: 250000));
    await repository.saveTransaction(
      transaction(id: 'in', direction: FinanceDirection.income, amountMinor: 50000),
    );

    expect(await repository.accountBalance('acc'), 800000);
    expect((await repository.watchBalances().first)['acc'], 800000);
  });

  test('a deleted row leaves the balance', () async {
    await repository.saveAccount(account(opening: 1000000));
    await repository.saveTransaction(transaction(id: 'rent', amountMinor: 250000));

    await repository.deleteTransaction('rent');

    expect(await repository.accountBalance('acc'), 1000000);
    expect(await repository.readTransactions(), isEmpty);
  });

  test('rejects an amount in a foreign currency or a non-positive value', () async {
    await repository.saveAccount(account());

    await expectLater(
      repository.saveTransaction(transaction(id: 'usd', currency: 'USD')),
      throwsArgumentError,
    );
    await expectLater(
      repository.saveTransaction(transaction(id: 'zero', amountMinor: 0)),
      throwsArgumentError,
    );
  });

  test('writes both rows of a same-currency transfer', () async {
    await repository.saveAccount(account(opening: 1000000));
    await repository.saveAccount(account(id: 'cash', opening: 0));

    await repository.saveTransfer(
      transferGroupId: 'tg-1',
      fromAccountId: 'acc',
      toAccountId: 'cash',
      date: LocalDate.parse('2026-12-13'),
      fromAmountMinor: 200000,
      toAmountMinor: 200000,
    );

    expect(await repository.accountBalance('acc'), 800000);
    expect(await repository.accountBalance('cash'), 200000);
    final rows = await repository.readTransactions();
    expect(rows.length, 2);
    expect(rows.every((row) => row.transferGroupId == 'tg-1'), isTrue);

    await repository.deleteTransfer('tg-1');
    expect(await repository.accountBalance('acc'), 1000000);
    expect(await repository.accountBalance('cash'), 0);
  });

  test('a cross-currency transfer must record a rate that matches the amounts', () async {
    await repository.saveAccount(account(opening: 0));
    await repository.saveAccount(account(id: 'usd', currency: 'USD', opening: 30000));

    await expectLater(
      repository.saveTransfer(
        transferGroupId: 'tg-2',
        fromAccountId: 'usd',
        toAccountId: 'acc',
        date: LocalDate.parse('2026-12-13'),
        fromAmountMinor: 30000,
        toAmountMinor: 1049460,
      ),
      throwsArgumentError,
    );

    await expectLater(
      repository.saveTransfer(
        transferGroupId: 'tg-3',
        fromAccountId: 'usd',
        toAccountId: 'acc',
        date: LocalDate.parse('2026-12-13'),
        fromAmountMinor: 30000,
        toAmountMinor: 1049460,
        rateText: '3000.00',
      ),
      throwsArgumentError,
    );

    await repository.saveTransfer(
      transferGroupId: 'tg-4',
      fromAccountId: 'usd',
      toAccountId: 'acc',
      date: LocalDate.parse('2026-12-13'),
      fromAmountMinor: 30000,
      toAmountMinor: 1049460,
      rateText: '3498.20',
    );
    expect(await repository.accountBalance('usd'), 0);
    expect(await repository.accountBalance('acc'), 1049460);
  });

  test('a retried transfer fails instead of moving money twice', () async {
    await repository.saveAccount(account(opening: 1000000));
    await repository.saveAccount(account(id: 'cash', opening: 0));

    Future<String> run() => repository.saveTransfer(
      transferGroupId: 'tg-5',
      fromAccountId: 'acc',
      toAccountId: 'cash',
      date: LocalDate.parse('2026-12-13'),
      fromAmountMinor: 100000,
      toAmountMinor: 100000,
    );

    await run();
    await expectLater(run(), throwsA(isA<SqliteException>()));
    expect(await repository.accountBalance('cash'), 100000);
  });

  test('readCardSummary derives the statement from the ledger', () async {
    final created = DateTime.utc(2026, 11, 1, 9);
    await repository.saveAccount(
      FinanceAccount(
        id: 'visa',
        name: 'Visa Platinum',
        kind: FinanceAccountKind.card,
        currency: 'COP',
        openingBalanceMinor: 0,
        openingDate: LocalDate.parse('2026-11-01'),
        creditLimitMinor: 5000000,
        statementDay: 15,
        paymentDays: 21,
        createdAt: created,
        updatedAt: created,
      ),
    );
    Future<void> spend(
      String id,
      int day,
      int amount, {
      FinanceDirection direction = FinanceDirection.expense,
    }) => repository.saveTransaction(
      FinanceTransaction(
        id: id,
        accountId: 'visa',
        date: LocalDate(2026, 12, day),
        direction: direction,
        amountMinor: amount,
        currency: 'COP',
        createdAt: created,
        updatedAt: created,
      ),
    );
    await spend('dec-1', 1, 200000);
    await spend('dec-10', 10, 100000);
    await spend('dec-17', 17, 50000); // unbilled
    await spend('dec-18', 18, 80000, direction: FinanceDirection.income); // payment after cut

    final account = (await repository.readAccount('visa'))!;
    final summary = (await repository.readCardSummary(account, today: LocalDate(2026, 12, 20)))!;
    expect(summary.lastCut, LocalDate.parse('2026-12-15'));
    expect(summary.statementBalanceMinor, 300000);
    expect(summary.remainingStatementMinor, 220000);
    expect(summary.owedMinor, 270000);
    expect(summary.unbilledMinor, 50000);
    expect(summary.dueDate, LocalDate.parse('2027-01-05'));
    expect(summary.isOverdue, isFalse);

    final plain = account.copyWith(statementDay: null);
    expect(await repository.readCardSummary(plain, today: LocalDate(2026, 12, 20)), isNull);
  });

  test('account saves reject out-of-range card terms', () async {
    final created = DateTime.utc(2026, 11, 1, 9);
    FinanceAccount card({int? day, int? days, int? limit}) => FinanceAccount(
      id: 'bad-card',
      name: 'Bad card',
      kind: FinanceAccountKind.card,
      currency: 'USD',
      openingBalanceMinor: 0,
      openingDate: LocalDate.parse('2026-11-01'),
      statementDay: day,
      paymentDays: days,
      creditLimitMinor: limit,
      createdAt: created,
      updatedAt: created,
    );
    await expectLater(repository.saveAccount(card(day: 0, days: 21)), throwsArgumentError);
    await expectLater(repository.saveAccount(card(day: 15, days: 61)), throwsArgumentError);
    await expectLater(repository.saveAccount(card(day: 15, days: 21, limit: -1)), throwsArgumentError);
    await repository.saveAccount(card(day: 15, days: 21, limit: 0));
    expect((await repository.readAccount('bad-card'))?.statementDay, 15);
  });
}
