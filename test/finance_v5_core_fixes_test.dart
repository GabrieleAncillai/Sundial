import 'dart:ffi';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/models/finance_recurring.dart';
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
  });

  tearDown(() => database.close());

  FinanceAccount account({
    String id = 'acc',
    String currency = 'COP',
    int opening = 1000000,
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
    String id = 'tx',
    String accountId = 'acc',
    String currency = 'COP',
    int amountMinor = 250000,
  }) => FinanceTransaction(
    id: id,
    accountId: accountId,
    date: LocalDate.parse('2026-12-13'),
    direction: FinanceDirection.expense,
    amountMinor: amountMinor,
    currency: currency,
    createdAt: now,
    updatedAt: now,
  );

  FinanceRecurring recurring({
    String id = 'rec',
    String accountId = 'acc',
    String currency = 'COP',
    int fixedAmountMinor = 30000000,
    FinancePosting posting = FinancePosting.manual,
    FinanceSchedule? schedule,
    LocalDate? anchor,
    int monthDay = 1,
    FinanceWindow window = const FinanceWindow.dayOfMonth(11),
    bool active = true,
  }) {
    final start = anchor ?? LocalDate.parse('2027-01-01');
    final plan =
        schedule ??
        FinanceSchedule(
          recurrence: RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: monthDay),
          anchor: start,
          window: window,
        );
    return FinanceRecurring(
      id: id,
      name: 'Condominio',
      direction: FinanceDirection.expense,
      accountId: accountId,
      currency: currency,
      amountMode: FinanceAmountMode.fixed,
      fixedAmountMinor: fixedAmountMinor,
      payee: 'Administración',
      schedule: plan,
      posting: posting,
      startDate: start,
      active: active,
      createdAt: now,
      updatedAt: now,
    );
  }

  group('sync changes', () {
    test('repository writes record all five finance entities and deletes leave a tombstone', () async {
      await repository.ensureDefaults();
      await repository.saveCategory(
        FinanceCategory(
          id: 'cat-custom',
          name: 'Pets',
          direction: FinanceDirection.expense,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repository.saveAccount(account());
      await repository.saveTransaction(transaction(id: 'tx-change'));
      await repository.saveRecurring(recurring());
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));

      final changes = await database.select(database.syncChangeRecords).get();
      final entities = changes.map((change) => change.entity).toSet();
      expect(
        entities,
        containsAll([
          'financeAccount',
          'financeCategory',
          'financeRecurring',
          'financeOccurrence',
          'financeTransaction',
        ]),
      );
      expect(
        changes.where((change) => change.entity == 'financeCategory' && change.rowKey == 'cat-custom'),
        hasLength(1),
      );
      expect(changes.where((change) => change.entity == 'financeOccurrence'), isNotEmpty);

      await repository.deleteTransaction('tx-change');

      final afterDelete = await database.select(database.syncChangeRecords).get();
      expect(
        afterDelete.where(
          (change) =>
              change.entity == 'financeTransaction' && change.rowKey == 'tx-change' && change.op == 'delete',
        ),
        hasLength(1),
      );
      final tombstones = await database.select(database.syncTombstoneRecords).get();
      expect(
        tombstones.where(
          (tombstone) => tombstone.entity == 'financeTransaction' && tombstone.rowKey == 'tx-change',
        ),
        hasLength(1),
      );
    });

    test('deleting an account cascades and records sync for every affected row', () async {
      await repository.saveAccount(account(opening: 1000000));
      await repository.saveTransaction(transaction(id: 'acc-tx'));
      await repository.saveRecurring(recurring(id: 'acc-rec'));
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 3, 31));

      await repository.deleteAccount('acc');

      final rawTransactions = await database.select(database.financeTransactionRecords).get();
      expect(rawTransactions.single.deletedAt, isNotNull);
      final rawRecurring = await database.select(database.financeRecurringRecords).get();
      expect(rawRecurring.single.deletedAt, isNotNull);
      final rawAccount = await database.select(database.financeAccountRecords).getSingle();
      expect(rawAccount.deletedAt, isNotNull);
      expect(await database.select(database.financeOccurrenceRecords).get(), isEmpty);

      final changes = await database.select(database.syncChangeRecords).get();
      expect(
        changes.where((change) => change.entity == 'financeAccount' && change.op == 'delete'),
        isNotEmpty,
      );
      expect(
        changes.where(
          (change) =>
              change.entity == 'financeTransaction' && change.rowKey == 'acc-tx' && change.op == 'delete',
        ),
        hasLength(1),
      );
      expect(
        changes.where(
          (change) =>
              change.entity == 'financeRecurring' && change.rowKey == 'acc-rec' && change.op == 'delete',
        ),
        hasLength(1),
      );
      expect(
        changes.where((change) => change.entity == 'financeOccurrence' && change.op == 'delete'),
        hasLength(3),
      );
    });
  });

  group('recurring materialisation', () {
    test('a new template appears immediately when saved with today', () async {
      await repository.saveAccount(account());
      final today = LocalDate(2027, 1, 10);
      await repository.saveRecurring(recurring(anchor: today, monthDay: 10), today: today);

      final occurrences = await repository.readOccurrences();
      expect(occurrences, isNotEmpty);
      expect(occurrences.map((occurrence) => occurrence.dueDate), contains(today));
      expect(
        occurrences.every((occurrence) => occurrence.status == FinanceOccurrenceStatus.upcoming),
        isTrue,
      );
    });

    test('editing cadence removes stale future rows and preserves paid past rows', () async {
      await repository.saveAccount(account());
      final anchor = LocalDate.parse('2026-12-01');
      await repository.saveRecurring(recurring(anchor: anchor, monthDay: 1));
      await repository.generateOccurrences(
        from: LocalDate.parse('2026-12-01'),
        to: LocalDate.parse('2027-04-30'),
      );
      final december = (await repository.readOccurrences()).singleWhere(
        (occurrence) => occurrence.dueDate == LocalDate(2026, 12, 1),
      );
      await repository.payOccurrence(
        occurrenceId: december.id,
        amountMinor: 35000000,
        paidOn: LocalDate(2026, 12, 2),
      );

      final today = LocalDate(2027, 1, 2);
      final updated = recurring(anchor: anchor, monthDay: 15, fixedAmountMinor: 40000000).copyWith(
        schedule: FinanceSchedule(
          recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 15),
          anchor: anchor,
          window: const FinanceWindow.daysAfter(5),
        ),
      );
      await repository.saveRecurring(updated, today: today);

      final occurrences = await repository.readOccurrences();
      final dates = occurrences.map((occurrence) => occurrence.dueDate).toList();
      expect(dates.where((date) => date == LocalDate(2027, 2, 1)), isEmpty);
      expect(dates.where((date) => date == LocalDate(2027, 3, 1)), isEmpty);
      expect(dates.where((date) => date == LocalDate(2027, 4, 1)), isEmpty);
      expect(dates.toSet(), {
        LocalDate(2026, 12, 1),
        LocalDate(2027, 1, 1),
        LocalDate(2027, 1, 15),
        LocalDate(2027, 2, 15),
        LocalDate(2027, 3, 15),
        LocalDate(2027, 4, 15),
      });
      expect(dates.length, dates.toSet().length);

      final paid = occurrences.singleWhere((occurrence) => occurrence.dueDate == LocalDate(2026, 12, 1));
      expect(paid.status, FinanceOccurrenceStatus.paid);
      expect(paid.amountMinor, 35000000);
      expect(paid.transactionId, 'recurring-${december.id}');

      final future = occurrences.singleWhere((occurrence) => occurrence.dueDate == LocalDate(2027, 1, 15));
      expect(future.status, FinanceOccurrenceStatus.upcoming);
      expect(future.amountMinor, 40000000);
      expect(future.windowEnd, updated.schedule.window.closeDateFor(LocalDate(2027, 1, 15)));
    });

    test('maintenance catches up a restored past-start auto template exactly once', () async {
      await repository.saveAccount(account());
      await repository.saveRecurring(
        recurring(
          id: 'rec',
          anchor: LocalDate.parse('2026-12-01'),
          monthDay: 1,
          posting: FinancePosting.auto,
        ),
      );
      expect(await repository.readOccurrences(), isEmpty);

      final today = LocalDate(2027, 3, 5);
      final generated = await repository.generateOccurrencesForMaintenance(
        today: today,
        now: DateTime.utc(2027, 3, 5, 9),
      );
      expect(generated, 5);
      var occurrences = await repository.readOccurrences();
      expect(occurrences.map((occurrence) => occurrence.dueDate).toSet(), {
        LocalDate(2027, 3, 1),
        LocalDate(2027, 4, 1),
        LocalDate(2027, 5, 1),
        LocalDate(2027, 6, 1),
        LocalDate(2027, 7, 1),
      });

      expect(await repository.autoPostDue(today: today, now: DateTime.utc(2027, 3, 5, 9)), 1);
      final transactions = await repository.readTransactions();
      expect(transactions, hasLength(1));
      expect(transactions.single.date, LocalDate(2027, 3, 1));
      expect(transactions.single.postedLate, isTrue);
      occurrences = await repository.readOccurrences();
      final march = occurrences.singleWhere((occurrence) => occurrence.dueDate == LocalDate(2027, 3, 1));
      expect(march.status, FinanceOccurrenceStatus.autoPosted);
      expect(march.transactionId, transactions.single.id);
      expect(await repository.autoPostDue(today: today), 0);
    });
  });

  group('deleting a paid recurring transaction', () {
    test('reopens the occurrence, restores the balance and allows paying again', () async {
      await repository.saveAccount(account(opening: 1000000));
      await repository.saveRecurring(recurring(anchor: LocalDate.parse('2027-01-01'), monthDay: 1));
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));
      final occurrence = (await repository.readOccurrences()).single;
      final firstId = await repository.payOccurrence(
        occurrenceId: occurrence.id,
        amountMinor: 35000000,
        paidOn: LocalDate(2027, 1, 3),
      );
      expect(await repository.accountBalance('acc'), 1000000 - 35000000);

      await repository.deleteTransaction(firstId);

      final reopened = (await repository.readOccurrences()).single;
      expect(reopened.status, FinanceOccurrenceStatus.upcoming);
      expect(reopened.transactionId, isNull);
      expect(reopened.paidAt, isNull);
      expect(reopened.amountMinor, 30000000);
      expect(await repository.accountBalance('acc'), 1000000);
      expect(await repository.readTransactions(), isEmpty);

      final secondId = await repository.payOccurrence(
        occurrenceId: occurrence.id,
        amountMinor: 30000000,
        paidOn: LocalDate(2027, 1, 5),
      );
      expect(secondId, firstId);
      final paid = (await repository.readOccurrences()).single;
      expect(paid.status, FinanceOccurrenceStatus.paid);
      expect(paid.amountMinor, 30000000);
      expect(await repository.accountBalance('acc'), 1000000 - 30000000);
      final transactions = await repository.readTransactions();
      expect(transactions, hasLength(1));
      expect(transactions.single.amountMinor, 30000000);
      final allRows = await database.select(database.financeTransactionRecords).get();
      expect(allRows.where((row) => row.deletedAt == null), hasLength(1));
    });
  });

  group('cross-currency transfers', () {
    test('both legs keep the validated rate snapshot and the inverse round-trips', () async {
      await repository.saveAccount(account(id: 'usd', currency: 'USD', opening: 30000));
      await repository.saveAccount(account(id: 'cop', currency: 'COP', opening: 0));
      final date = LocalDate.parse('2026-12-13');

      await repository.saveTransfer(
        transferGroupId: 'tg-fx',
        fromAccountId: 'usd',
        toAccountId: 'cop',
        date: date,
        fromAmountMinor: 30000,
        toAmountMinor: 1049460,
        rateText: '3498.20',
      );

      final rows = await repository.readTransactions();
      final outRow = rows.singleWhere((row) => row.id == 'tg-fx-out');
      final inRow = rows.singleWhere((row) => row.id == 'tg-fx-in');
      expect(outRow.fx, isNotNull);
      expect(outRow.fx!.rateText, '3498.20');
      expect(outRow.fx!.rateDate, date);
      expect(outRow.fx!.source, 'manual');
      expect(outRow.fx!.convertedMinor, 1049460);
      expect(outRow.fx!.displayCurrency, 'COP');
      expect(inRow.fx, isNotNull);
      expect(inRow.fx!.rateText, ExchangeRate.parse('3498.20').inverse.value);
      expect(inRow.fx!.rateDate, date);
      expect(inRow.fx!.source, 'manual');
      expect(inRow.fx!.convertedMinor, 30000);
      expect(inRow.fx!.displayCurrency, 'USD');
      expect(
        ExchangeRate.parse(inRow.fx!.rateText).convert(1049460, fromCurrency: 'COP', toCurrency: 'USD'),
        30000,
      );

      await repository.saveAccount(account(id: 'cash', currency: 'COP', opening: 0));
      await repository.saveTransfer(
        transferGroupId: 'tg-same',
        fromAccountId: 'cop',
        toAccountId: 'cash',
        date: date,
        fromAmountMinor: 5000,
        toAmountMinor: 5000,
      );
      final sameRows = await repository.readTransactions();
      expect(
        sameRows.where((row) => row.transferGroupId == 'tg-same').every((row) => row.fx == null),
        isTrue,
      );
    });
  });

  group('account lifecycle', () {
    test('changing currency is rejected once movements or templates exist', () async {
      await repository.saveAccount(account(id: 'with-tx', opening: 100000));
      await repository.saveTransaction(transaction(id: 'tx-1', accountId: 'with-tx'));
      await expectLater(
        repository.saveAccount(account(id: 'with-tx', opening: 100000).copyWith(currency: 'USD')),
        throwsArgumentError,
      );
      expect((await repository.readAccount('with-tx'))!.currency, 'COP');

      await repository.saveAccount(account(id: 'with-rec', opening: 100000));
      await repository.saveRecurring(recurring(id: 'rec-2', accountId: 'with-rec'));
      await expectLater(
        repository.saveAccount(account(id: 'with-rec', opening: 100000).copyWith(currency: 'USD')),
        throwsArgumentError,
      );
      expect((await repository.readAccount('with-rec'))!.currency, 'COP');

      await repository.saveAccount(account(id: 'empty', opening: 100000));
      await repository.saveAccount(account(id: 'empty', opening: 100000).copyWith(currency: 'USD'));
      expect((await repository.readAccount('empty'))!.currency, 'USD');
    });

    test('deleting an account hides its ledger and templates from reads', () async {
      await repository.saveAccount(account(opening: 1000000));
      await repository.saveTransaction(transaction(id: 'acc-tx'));
      await repository.saveRecurring(recurring(id: 'acc-rec'));
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 2, 28));

      await repository.deleteAccount('acc');

      expect(await repository.readAccounts(), isEmpty);
      expect(await repository.readTransactions(), isEmpty);
      expect(await repository.readRecurring(includeInactive: true), isEmpty);
      expect(await repository.readOccurrences(), isEmpty);
      final totals = await repository.readMonthTotals(
        start: LocalDate(2027, 1, 1),
        end: LocalDate(2027, 1, 31),
      );
      expect(totals.isEmpty, isTrue);
    });

    test('paying an occurrence rejects a soft-deleted template or account', () async {
      await repository.saveAccount(account());
      await repository.saveRecurring(recurring(anchor: LocalDate.parse('2027-01-01'), monthDay: 1));
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));
      final occurrence = (await repository.readOccurrences()).single;

      await (database.update(database.financeRecurringRecords)..where((row) => row.id.equals('rec'))).write(
        FinanceRecurringRecordsCompanion(deletedAt: Value(DateTime.utc(2027, 1, 1))),
      );
      await expectLater(
        repository.payOccurrence(
          occurrenceId: occurrence.id,
          amountMinor: 30000000,
          paidOn: LocalDate(2027, 1, 2),
        ),
        throwsA(isA<StateError>().having((error) => error.message, 'message', contains('deleted template'))),
      );
      await (database.update(database.financeRecurringRecords)..where((row) => row.id.equals('rec'))).write(
        const FinanceRecurringRecordsCompanion(deletedAt: Value<DateTime?>(null)),
      );

      await (database.update(database.financeAccountRecords)..where((row) => row.id.equals('acc'))).write(
        FinanceAccountRecordsCompanion(deletedAt: Value(DateTime.utc(2027, 1, 1))),
      );
      await expectLater(
        repository.payOccurrence(
          occurrenceId: occurrence.id,
          amountMinor: 30000000,
          paidOn: LocalDate(2027, 1, 2),
        ),
        throwsA(isA<StateError>().having((error) => error.message, 'message', contains('deleted account'))),
      );
      expect(await repository.readTransactions(), isEmpty);
    });
  });

  group('auto-post fx snapshot', () {
    test('posts the latest cached rate on or before the due date', () async {
      await repository.saveAccount(account(opening: 0));
      await repository.saveRecurring(
        recurring(anchor: LocalDate.parse('2027-01-01'), monthDay: 1, posting: FinancePosting.auto),
      );
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));
      await database.writeSetting('financeFxEnabled', 'true');
      await database.writeSetting('onlineEnabled', 'true');
      await database.writeSetting('financeDisplayCurrency', 'USD');
      await database.writeFxRate(
        FxRateEntry(
          base: 'COP',
          quote: 'USD',
          date: LocalDate.parse('2026-12-31'),
          rateText: '0.00025',
          source: 'frankfurter',
          provider: 'frankfurter',
          fetchedAt: DateTime.utc(2026, 12, 31, 9),
        ),
      );
      await database.writeFxRate(
        FxRateEntry(
          base: 'COP',
          quote: 'USD',
          date: LocalDate.parse('2027-01-03'),
          rateText: '0.0003',
          source: 'frankfurter',
          provider: 'frankfurter',
          fetchedAt: DateTime.utc(2027, 1, 3, 9),
        ),
      );

      expect(await repository.autoPostDue(today: LocalDate(2027, 1, 5), now: DateTime.utc(2027, 1, 5, 9)), 1);
      final transaction = (await repository.readTransactions()).single;
      expect(transaction.fx, isNotNull);
      expect(transaction.fx!.rateText, '0.00025');
      expect(transaction.fx!.rateDate, LocalDate.parse('2026-12-31'));
      expect(transaction.fx!.source, 'frankfurter');
      expect(transaction.fx!.convertedMinor, 750000);
      expect(transaction.fx!.displayCurrency, 'USD');
    });

    test('leaves fx absent when exchange rates are off', () async {
      await repository.saveAccount(account(opening: 0));
      await repository.saveRecurring(
        recurring(anchor: LocalDate.parse('2027-01-01'), monthDay: 1, posting: FinancePosting.auto),
      );
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));
      await database.writeSetting('financeDisplayCurrency', 'USD');
      await database.writeFxRate(
        FxRateEntry(
          base: 'COP',
          quote: 'USD',
          date: LocalDate.parse('2026-12-31'),
          rateText: '0.00025',
          source: 'frankfurter',
          provider: 'frankfurter',
          fetchedAt: DateTime.utc(2026, 12, 31, 9),
        ),
      );

      expect(await repository.autoPostDue(today: LocalDate(2027, 1, 5)), 1);
      expect((await repository.readTransactions()).single.fx, isNull);
    });
  });

  group('transaction save cached fx snapshot', () {
    test('records the cached rate at save time for any caller and leaves it absent when off', () async {
      await repository.saveAccount(account());
      await database.writeSetting('financeFxEnabled', 'true');
      await database.writeSetting('onlineEnabled', 'true');
      await database.writeSetting('financeDisplayCurrency', 'USD');
      await database.writeFxRate(
        FxRateEntry(
          base: 'COP',
          quote: 'USD',
          date: LocalDate.parse('2026-12-12'),
          rateText: '0.00025',
          source: 'manual',
          provider: 'manual',
          fetchedAt: DateTime.utc(2026, 12, 12, 9),
        ),
      );
      await repository.saveTransaction(transaction());
      final withFx = (await repository.readTransactions()).single;
      expect(withFx.fx, isNotNull);
      expect(withFx.fx!.rateText, '0.00025');
      expect(withFx.fx!.rateDate, LocalDate.parse('2026-12-12'));
      expect(withFx.fx!.convertedMinor, 6250);
      expect(withFx.fx!.displayCurrency, 'USD');

      await database.writeSetting('onlineEnabled', 'false');
      await repository.saveTransaction(transaction(id: 'tx2'));
      final withoutFx = (await repository.readTransactions()).firstWhere((row) => row.id == 'tx2');
      expect(withoutFx.fx, isNull);
    });
  });
}
