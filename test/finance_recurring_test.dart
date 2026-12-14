import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/models/finance_recurring.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  // Fedora ships the runtime library as libsqlite3.so.0, not the unversioned
  // dev symlink package:sqlite3 looks for by default.
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  });

  late AppDatabase database;
  late FinanceRepository repository;
  final now = DateTime.utc(2026, 12, 13, 9);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    repository = FinanceRepository(database);
    await repository.saveAccount(
      FinanceAccount(
        id: 'acc',
        name: 'Banco Atlántida',
        kind: FinanceAccountKind.bank,
        currency: 'COP',
        openingBalanceMinor: 1000000,
        openingDate: LocalDate.parse('2026-12-01'),
        createdAt: now,
        updatedAt: now,
      ),
    );
  });

  tearDown(() => database.close());

  FinanceSchedule monthlySchedule({
    LocalDate? anchor,
    int monthDay = 1,
    FinanceWindow window = const FinanceWindow.dayOfMonth(11),
  }) => FinanceSchedule(
    recurrence: RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: monthDay),
    anchor: anchor ?? LocalDate.parse('2027-01-01'),
    window: window,
  );

  FinanceRecurring recurring({
    String id = 'rec',
    String name = 'Condominio',
    FinanceDirection direction = FinanceDirection.expense,
    String currency = 'COP',
    FinanceAmountMode amountMode = FinanceAmountMode.fixed,
    int? fixedAmountMinor = 30000000,
    FinanceSchedule? schedule,
    FinancePosting posting = FinancePosting.manual,
    List<int> reminderOffsets = const <int>[],
    LocalDate? startDate,
    bool active = true,
  }) {
    final plan = schedule ?? monthlySchedule();
    return FinanceRecurring(
      id: id,
      name: name,
      direction: direction,
      accountId: 'acc',
      currency: currency,
      amountMode: amountMode,
      fixedAmountMinor: fixedAmountMinor,
      payee: 'Administración',
      schedule: plan,
      posting: posting,
      reminderOffsets: reminderOffsets,
      startDate: startDate ?? plan.anchor,
      active: active,
      notes: '',
      createdAt: now,
      updatedAt: now,
    );
  }

  group('template validation', () {
    test('rejects automatic posting for a variable amount', () async {
      await expectLater(
        repository.saveRecurring(
          recurring(
            amountMode: FinanceAmountMode.variable,
            fixedAmountMinor: null,
            posting: FinancePosting.auto,
          ),
        ),
        throwsArgumentError,
      );
    });

    test('rejects a fixed template without an amount', () async {
      await expectLater(repository.saveRecurring(recurring(fixedAmountMinor: null)), throwsArgumentError);
    });

    test('rejects a variable template carrying an amount', () async {
      await expectLater(
        repository.saveRecurring(recurring(amountMode: FinanceAmountMode.variable)),
        throwsArgumentError,
      );
    });

    test('rejects a day-of-month window that also carries a window length', () async {
      final schedule = FinanceSchedule(
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 1),
        anchor: LocalDate.parse('2027-01-01'),
        window: const _WindowWithLength(),
      );
      await expectLater(repository.saveRecurring(recurring(schedule: schedule)), throwsArgumentError);
    });

    test('rejects a currency the account does not use', () async {
      await expectLater(repository.saveRecurring(recurring(currency: 'USD')), throwsArgumentError);
    });
  });

  group('reading templates', () {
    test('hides inactive templates unless asked', () async {
      await repository.saveRecurring(recurring(active: false));

      expect(await repository.readRecurring(), isEmpty);
      final all = await repository.readRecurring(includeInactive: true);
      expect(all.single.active, isFalse);
    });

    test('watch streams emit the template and its occurrences', () async {
      await repository.saveRecurring(recurring());
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));

      expect((await repository.watchRecurring().first).single.name, 'Condominio');
      expect((await repository.watchOccurrences().first).single.dueDate, LocalDate(2027, 1, 1));
    });
  });

  group('occurrence generation', () {
    test('materialises a monthly window and inserts nothing on a second run', () async {
      await repository.saveRecurring(recurring());
      final from = LocalDate.parse('2027-01-01');
      final to = LocalDate.parse('2027-03-31');

      expect(await repository.generateOccurrences(from: from, to: to), 3);
      final occurrences = await repository.readOccurrences();
      expect(occurrences.length, 3);
      expect(occurrences.map((occurrence) => occurrence.dueDate).toList(), [
        LocalDate(2027, 1, 1),
        LocalDate(2027, 2, 1),
        LocalDate(2027, 3, 1),
      ]);
      expect(occurrences.map((occurrence) => occurrence.windowEnd).toList(), [
        LocalDate(2027, 1, 11),
        LocalDate(2027, 2, 11),
        LocalDate(2027, 3, 11),
      ]);
      expect(
        occurrences.every((occurrence) => occurrence.status == FinanceOccurrenceStatus.upcoming),
        isTrue,
      );
      expect(occurrences.every((occurrence) => occurrence.amountMinor == 30000000), isTrue);

      expect(await repository.generateOccurrences(from: from, to: to), 0);
      expect((await repository.readOccurrences()).length, 3);
    });

    test('clamps a day-31 rule to the last day of February', () async {
      await repository.saveRecurring(
        recurring(
          name: 'Tarjeta',
          schedule: monthlySchedule(monthDay: 31, window: const FinanceWindow.dayOfMonth(31)),
        ),
      );

      expect(
        await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 3, 31)),
        3,
      );
      final february = (await repository.readOccurrences()).singleWhere(
        (occurrence) => occurrence.occurrenceDate == LocalDate(2027, 2, 28),
      );
      expect(february.dueDate, LocalDate(2027, 2, 28));
      expect(february.windowEnd, LocalDate(2027, 2, 28));
    });

    test('a variable template generates occurrences without an amount', () async {
      await repository.saveRecurring(
        recurring(amountMode: FinanceAmountMode.variable, fixedAmountMinor: null),
      );

      expect(
        await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31)),
        1,
      );
      expect((await repository.readOccurrences()).single.amountMinor, isNull);
    });
  });

  group('paying an occurrence', () {
    test('posts one transaction, moves the balance and closes the occurrence', () async {
      await repository.saveRecurring(recurring());
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));
      final occurrence = (await repository.readOccurrences()).single;

      final transactionId = await repository.payOccurrence(
        occurrenceId: occurrence.id,
        amountMinor: 35000000,
        paidOn: LocalDate(2027, 1, 3),
        note: 'Pagado por transferencia',
      );
      expect(transactionId, 'recurring-${occurrence.id}');

      final transactions = await repository.readTransactions();
      expect(transactions.length, 1);
      final transaction = transactions.single;
      expect(transaction.id, transactionId);
      expect(transaction.amountMinor, 35000000);
      expect(transaction.direction, FinanceDirection.expense);
      expect(transaction.recurringId, 'rec');
      expect(transaction.occurrenceDate, LocalDate(2027, 1, 1));
      expect(transaction.date, LocalDate(2027, 1, 3));
      expect(transaction.notes, 'Pagado por transferencia');
      expect(await repository.accountBalance('acc'), 1000000 - 35000000);

      final paid = (await repository.readOccurrences()).single;
      expect(paid.status, FinanceOccurrenceStatus.paid);
      expect(paid.amountMinor, 35000000);
      expect(paid.transactionId, transactionId);
      expect(paid.paidAt, isNotNull);
    });

    test('paying twice throws instead of booking the money twice', () async {
      await repository.saveRecurring(recurring());
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));
      final occurrence = (await repository.readOccurrences()).single;

      await repository.payOccurrence(
        occurrenceId: occurrence.id,
        amountMinor: 35000000,
        paidOn: LocalDate(2027, 1, 3),
      );

      await expectLater(
        repository.payOccurrence(
          occurrenceId: occurrence.id,
          amountMinor: 35000000,
          paidOn: LocalDate(2027, 1, 3),
        ),
        throwsStateError,
      );
      expect((await repository.readTransactions()).length, 1);
      expect(await repository.accountBalance('acc'), 1000000 - 35000000);
    });

    test('an income template posts an income transaction', () async {
      await repository.saveRecurring(
        recurring(
          id: 'salary',
          name: 'Salario',
          direction: FinanceDirection.income,
          fixedAmountMinor: 500000000,
        ),
      );
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));
      final occurrence = (await repository.readOccurrences()).single;

      await repository.payOccurrence(
        occurrenceId: occurrence.id,
        amountMinor: 500000000,
        paidOn: LocalDate(2027, 1, 1),
      );

      final transaction = (await repository.readTransactions()).single;
      expect(transaction.direction, FinanceDirection.income);
      expect(transaction.amountMinor, 500000000);
      expect(await repository.accountBalance('acc'), 1000000 + 500000000);
    });
  });

  group('skipping an occurrence', () {
    test('marks it skipped without touching the ledger', () async {
      await repository.saveRecurring(recurring());
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));
      final occurrence = (await repository.readOccurrences()).single;

      await repository.skipOccurrence(occurrence.id);

      final skipped = (await repository.readOccurrences()).single;
      expect(skipped.status, FinanceOccurrenceStatus.skipped);
      expect(skipped.transactionId, isNull);
      expect(await repository.readTransactions(), isEmpty);
      expect(await repository.accountBalance('acc'), 1000000);
    });
  });

  group('auto-posting', () {
    test('posts a missed fixed template once at its due date', () async {
      await repository.saveRecurring(recurring(posting: FinancePosting.auto));
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31));

      expect(await repository.autoPostDue(today: LocalDate(2027, 1, 5)), 1);

      final transaction = (await repository.readTransactions()).single;
      expect(transaction.date, LocalDate(2027, 1, 1));
      expect(transaction.postedLate, isTrue);
      expect(transaction.amountMinor, 30000000);

      final occurrence = (await repository.readOccurrences()).single;
      expect(occurrence.status, FinanceOccurrenceStatus.autoPosted);
      expect(occurrence.transactionId, transaction.id);

      expect(await repository.autoPostDue(today: LocalDate(2027, 1, 5)), 0);
      expect((await repository.readTransactions()).length, 1);
    });

    test('only the newest due occurrence posts and older misses stay upcoming', () async {
      await repository.saveRecurring(recurring(posting: FinancePosting.auto));
      await repository.generateOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 2, 28));
      expect((await repository.readOccurrences()).length, 2);

      expect(await repository.autoPostDue(today: LocalDate(2027, 3, 5)), 1);

      var occurrences = await repository.readOccurrences();
      final february = occurrences.singleWhere(
        (occurrence) => occurrence.occurrenceDate == LocalDate(2027, 2, 1),
      );
      final january = occurrences.singleWhere(
        (occurrence) => occurrence.occurrenceDate == LocalDate(2027, 1, 1),
      );
      expect(february.status, FinanceOccurrenceStatus.autoPosted);
      expect(january.status, FinanceOccurrenceStatus.upcoming);

      final transaction = (await repository.readTransactions()).single;
      expect(transaction.date, LocalDate(2027, 2, 1));
      expect(transaction.postedLate, isTrue);

      // A repeated call must not reach back and post the January miss.
      expect(await repository.autoPostDue(today: LocalDate(2027, 3, 5)), 0);
      occurrences = await repository.readOccurrences();
      expect(
        occurrences.singleWhere((occurrence) => occurrence.occurrenceDate == LocalDate(2027, 1, 1)).status,
        FinanceOccurrenceStatus.upcoming,
      );
    });
  });
}

/// A window that claims to be `dayOfMonth` but also reports a day count.
///
/// The public constructors cannot produce this state; a row restored from sync
/// or written by a future importer could, so validation must reject it.
class _WindowWithLength extends FinanceWindow {
  const _WindowWithLength() : super.dayOfMonth(11);

  @override
  int? get windowDays => 5;
}
