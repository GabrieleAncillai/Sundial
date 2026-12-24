import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_errors.dart';
import 'package:sundial/features/mcp/mcp_finance_tools.dart';
import 'package:sundial/features/mcp/mcp_tool_context.dart';
import 'package:sundial/features/mcp/mcp_tool_service.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/models/finance_recurring.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
  });

  late AppDatabase database;
  late PlannerRepository repository;
  late FinanceRepository finance;
  late McpFinanceTools module;
  late McpToolContext toolContext;
  late bool writesEnabled;
  late int afterWriteCount;
  final now = DateTime.utc(2026, 11, 9, 12);
  const timeZone = 'Europe/Madrid';
  final today = LocalDate(2026, 11, 9);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: timeZone);
    await database.seedDefaults();
    repository = PlannerRepository(database);
    finance = FinanceRepository(database);
    await finance.ensureDefaults();
    module = const McpFinanceTools();
    writesEnabled = true;
    afterWriteCount = 0;
    toolContext = McpToolContext(
      repository: repository,
      deviceTimeZone: () => timeZone,
      settings: () => const AppSettings(),
      clock: () => now,
      writesEnabled: () => writesEnabled,
      afterWrite: () async {
        afterWriteCount++;
      },
    );
  });

  tearDown(() => database.close());

  Future<Map<String, Object?>> call(String name, [Map<String, Object?> arguments = const {}]) =>
      module.handlers()[name]!(toolContext, arguments);

  McpToolService service() => McpToolService(
    repository: repository,
    deviceTimeZone: () => timeZone,
    settings: () => const AppSettings(),
    clock: () => now,
    writesEnabled: () => writesEnabled,
    afterWrite: () async {},
  );

  Matcher invalidParams(String message) => throwsA(
    isA<McpException>()
        .having((error) => error.code, 'code', -32602)
        .having((error) => error.message, 'message', message),
  );

  Map<String, Object?> mapOf(Object? value) => Map<String, Object?>.from(value as Map);

  List<Map<String, Object?>> listOf(Object? value) => [for (final item in value as List) mapOf(item)];

  Future<void> seedAccount({
    String id = 'acc',
    String name = 'Banco Atlántida',
    FinanceAccountKind kind = FinanceAccountKind.bank,
    String currency = 'COP',
    int opening = 100000,
  }) => finance.saveAccount(
    FinanceAccount(
      id: id,
      name: name,
      kind: kind,
      currency: currency,
      openingBalanceMinor: opening,
      openingDate: LocalDate(2026, 11, 1),
      createdAt: now,
      updatedAt: now,
    ),
  );

  FinanceRecurring recurringFixture({
    String id = 'rec',
    String name = 'Condominio',
    FinanceDirection direction = FinanceDirection.expense,
    FinanceAmountMode amountMode = FinanceAmountMode.fixed,
    int? fixedAmountMinor = 30000000,
    FinancePosting posting = FinancePosting.auto,
    bool active = true,
    LocalDate? startDate,
    RecurrenceRule? recurrence,
    FinanceWindow window = const FinanceWindow.dayOfMonth(11),
  }) {
    final start = startDate ?? LocalDate(2026, 11, 1);
    return FinanceRecurring(
      id: id,
      name: name,
      direction: direction,
      accountId: 'acc',
      currency: 'COP',
      amountMode: amountMode,
      fixedAmountMinor: fixedAmountMinor,
      payee: 'Administración',
      schedule: FinanceSchedule(
        recurrence: recurrence ?? const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 1),
        anchor: start,
        window: window,
      ),
      posting: posting,
      reminderOffsets: const [0, 7],
      startDate: start,
      active: active,
      notes: '',
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<String> createAccount({
    String name = 'Banco Atlántida',
    String openingBalance = '1.000.000,00',
    String currency = 'COP',
  }) async {
    final result = await call('finance.account.save', {
      'name': name,
      'currency': currency,
      'openingBalance': openingBalance,
    });
    return result['id']! as String;
  }

  test('advertises all finance reads and gated writes', () {
    final tools = module.tools();
    expect(tools.map((tool) => tool['name']).toList(), [
      'finance.accounts',
      'finance.account.balance',
      'finance.transactions',
      'finance.recurring',
      'finance.obligations',
      'finance.rates',
      'finance.account.save',
      'finance.transaction.create',
      'finance.transaction.delete',
      'finance.recurring.save',
      'finance.obligation.pay',
      'finance.obligation.skip',
    ]);
    const readTools = {
      'finance.accounts',
      'finance.account.balance',
      'finance.transactions',
      'finance.recurring',
      'finance.obligations',
      'finance.rates',
    };
    for (final tool in tools) {
      final name = tool['name']! as String;
      final annotations = tool['annotations'] as Map;
      expect(annotations['readOnlyHint'], readTools.contains(name), reason: name);
      expect(annotations['openWorldHint'], isFalse, reason: name);
      final properties = (tool['inputSchema'] as Map)['properties'] as Map;
      if (readTools.contains(name)) {
        expect(properties, isNot(contains('idempotencyKey')), reason: name);
      } else {
        expect(properties, contains('idempotencyKey'), reason: name);
      }
    }
  });

  test('reads accounts, balances, transactions, recurring, obligations and rates', () async {
    await seedAccount(opening: 100000);
    await finance.saveTransaction(
      FinanceTransaction(
        id: 'tx-food',
        accountId: 'acc',
        date: LocalDate(2026, 11, 5),
        direction: FinanceDirection.expense,
        amountMinor: 25000,
        currency: 'COP',
        categoryId: 'finance-cat-food',
        payee: 'Supermercado',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await finance.saveTransaction(
      FinanceTransaction(
        id: 'tx-salary',
        accountId: 'acc',
        date: LocalDate(2026, 11, 7),
        direction: FinanceDirection.income,
        amountMinor: 50000,
        currency: 'COP',
        categoryId: 'finance-cat-salary',
        payee: 'Employer',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await finance.saveRecurring(recurringFixture());
    await finance.saveRecurring(
      recurringFixture(
        id: 'rec-paused',
        name: 'Paused gym',
        amountMode: FinanceAmountMode.variable,
        fixedAmountMinor: null,
        posting: FinancePosting.manual,
        active: false,
      ),
    );
    await repository.generateFinanceOccurrences(from: LocalDate(2026, 11, 1), to: LocalDate(2026, 11, 30));
    await database.writeFxRate(
      FxRateEntry(
        base: 'USD',
        quote: 'COP',
        date: LocalDate(2026, 12, 13),
        rateText: '3507.56',
        source: 'frankfurter',
        provider: 'test',
        fetchedAt: now,
      ),
    );

    final accounts = await call('finance.accounts');
    expect(accounts['total'], 1);
    final account = listOf(accounts['accounts']).single;
    expect(account['id'], 'acc');
    expect(account['name'], 'Banco Atlántida');
    expect(account['kind'], 'bank');
    expect(account['currency'], 'COP');
    expect(account['openingBalanceMinor'], 100000);
    expect(account['openingDate'], '2026-11-01');
    expect(account['balanceMinor'], 125000);
    expect(account['archived'], isFalse);

    final balance = await call('finance.account.balance', {'accountId': 'acc'});
    expect(balance['accountId'], 'acc');
    expect(balance['currency'], 'COP');
    expect(balance['balanceMinor'], 125000);

    final transactions = await call('finance.transactions');
    expect(transactions['total'], 2);
    expect(transactions['limit'], 50);
    final rows = listOf(transactions['transactions']);
    expect(rows.map((row) => row['id']), ['tx-salary', 'tx-food']);
    expect(rows.first['direction'], 'income');
    expect(rows.first['amountMinor'], 50000);
    expect(rows.first['categoryId'], 'finance-cat-salary');
    expect(rows.first['date'], '2026-11-07');
    expect(rows.last['direction'], 'expense');
    expect(rows.last['payee'], 'Supermercado');

    final expenses = await call('finance.transactions', {'direction': 'expense'});
    expect(listOf(expenses['transactions']).map((row) => row['id']), ['tx-food']);
    final food = await call('finance.transactions', {'categoryId': 'finance-cat-food'});
    expect(listOf(food['transactions']).map((row) => row['id']), ['tx-food']);
    final inRange = await call('finance.transactions', {'from': '2026-11-06', 'to': '2026-11-06'});
    expect(inRange['total'], 0);
    final limited = await call('finance.transactions', {'limit': 1});
    expect(limited['total'], 2);
    expect(listOf(limited['transactions']).single['id'], 'tx-salary');
    final byAccount = await call('finance.transactions', {'accountId': 'acc'});
    expect(byAccount['total'], 2);

    final recurring = await call('finance.recurring');
    expect(recurring['total'], 2);
    final templates = listOf(recurring['templates']);
    final active = templates.singleWhere((template) => template['id'] == 'rec');
    expect(active['name'], 'Condominio');
    expect(active['amountMode'], 'fixed');
    expect(active['amountMinor'], 30000000);
    expect(active['posting'], 'auto');
    expect(active['postingMode'], 'auto');
    expect(active['active'], true);
    expect(mapOf(active['schedule'])['anchor'], '2026-11-01');
    expect(mapOf(active['schedule'])['recurrence'], mapOf(active['recurrence']));
    expect(mapOf(active['recurrence'])['frequency'], 'monthly');
    expect(mapOf(active['recurrence'])['monthDay'], 1);
    expect(mapOf(active['schedule'])['window'], {'mode': 'dayOfMonth', 'day': 11, 'days': null});
    final paused = templates.singleWhere((template) => template['id'] == 'rec-paused');
    expect(paused['active'], false);
    expect(paused['amountMode'], 'variable');
    expect(paused['amountMinor'], isNull);

    final obligations = await call('finance.obligations', {'recurringId': 'rec'});
    expect(obligations['total'], 1);
    final occurrence = listOf(obligations['obligations']).single;
    expect(occurrence['recurringId'], 'rec');
    expect(occurrence['templateName'], 'Condominio');
    expect(occurrence['occurrenceDate'], '2026-11-01');
    expect(occurrence['dueDate'], '2026-11-01');
    expect(occurrence['windowEnd'], '2026-11-11');
    expect(occurrence['status'], 'upcoming');
    expect(occurrence['amountMinor'], 30000000);
    expect(occurrence['overdue'], isFalse);
    final paidOnly = await call('finance.obligations', {'recurringId': 'rec', 'status': 'paid'});
    expect(paidOnly['total'], 0);
    final byTemplate = await call('finance.obligations', {'templateId': 'rec'});
    expect(byTemplate['total'], 1);

    final rates = await call('finance.rates');
    expect(rates['total'], 1);
    final rate = listOf(rates['rates']).single;
    expect(rate['base'], 'USD');
    expect(rate['quote'], 'COP');
    expect(rate['date'], '2026-12-13');
    expect(rate['rateText'], '3507.56');
    expect(rate['source'], 'frankfurter');
    expect(rate['provider'], 'test');
    final filteredRates = await call('finance.rates', {'base': 'usd', 'quote': 'cop', 'date': '2026-12-13'});
    expect(filteredRates['total'], 1);
    final noRates = await call('finance.rates', {'base': 'EUR'});
    expect(noRates['total'], 0);
  });

  test('rejects every write when the setting is off', () async {
    writesEnabled = false;
    for (final name in [
      'finance.account.save',
      'finance.transaction.create',
      'finance.transaction.delete',
      'finance.recurring.save',
      'finance.obligation.pay',
      'finance.obligation.skip',
    ]) {
      await expectLater(
        call(name, const {}),
        invalidParams('Write tools are disabled in Sundial settings'),
        reason: name,
      );
    }
  });

  test('saves, patches and archives an account with a parsed balance', () async {
    final created = await call('finance.account.save', {
      'name': '  Banco Atlántida  ',
      'kind': 'bank',
      'currency': 'cop',
      'openingBalance': '1.284.000,00',
      'openingDate': '2026-11-01',
      'institution': 'BAC',
      'notes': 'Main account',
    });
    expect(created['created'], true);
    expect(created['updated'], false);
    final accountId = created['id']! as String;
    final account = mapOf(created['account']);
    expect(account['name'], 'Banco Atlántida');
    expect(account['currency'], 'COP');
    expect(account['openingBalanceMinor'], 1284000);
    expect(account['balanceMinor'], 1284000);
    expect(account['institution'], 'BAC');
    expect(account['notes'], 'Main account');
    expect(afterWriteCount, 1);

    final listed = await call('finance.accounts');
    expect(listOf(listed['accounts']).single['id'], accountId);
    final balance = await call('finance.account.balance', {'accountId': accountId});
    expect(balance['balanceMinor'], 1284000);
    expect(balance['currency'], 'COP');

    final patched = await call('finance.account.save', {
      'accountId': accountId,
      'name': 'Banco',
      'archived': true,
    });
    expect(patched['updated'], true);
    final archived = mapOf(patched['account']);
    expect(archived['name'], 'Banco');
    expect(archived['kind'], 'bank');
    expect(archived['currency'], 'COP');
    expect(archived['openingBalanceMinor'], 1284000);
    expect(archived['archived'], true);
    expect(archived['archivedAt'], isNotNull);
    expect(afterWriteCount, 2);

    final hidden = await call('finance.accounts');
    expect(hidden['total'], 0);
    final shown = await call('finance.accounts', {'includeArchived': true});
    expect(shown['total'], 1);
    expect(listOf(shown['accounts']).single['archived'], true);

    final resumed = await call('finance.account.save', {'accountId': accountId, 'archived': false});
    expect(mapOf(resumed['account'])['archived'], false);
    expect((await call('finance.accounts'))['total'], 1);
  });

  test('posts transactions in the account currency and removes soft-deleted rows', () async {
    final accountId = await createAccount(openingBalance: '1.000.000,00');
    afterWriteCount = 0;
    final created = await call('finance.transaction.create', {
      'accountId': accountId,
      'direction': 'expense',
      'amount': '1.234,50',
      'categoryId': 'finance-cat-food',
      'payee': 'Supermercado',
      'notes': 'Groceries',
    });
    expect(created['created'], true);
    final transactionId = created['id']! as String;
    final transaction = mapOf(created['transaction']);
    expect(transaction['accountId'], accountId);
    expect(transaction['direction'], 'expense');
    expect(transaction['amountMinor'], 1235);
    expect(transaction['currency'], 'COP');
    expect(transaction['date'], today.iso);
    expect(transaction['categoryId'], 'finance-cat-food');
    expect(transaction['payee'], 'Supermercado');
    expect(transaction['notes'], 'Groceries');
    expect(transaction['transferGroupId'], isNull);
    expect(created['balanceMinor'], 1000000 - 1235);
    expect(created['currency'], 'COP');
    expect(afterWriteCount, 1);

    final listed = await call('finance.transactions');
    expect(listed['total'], 1);
    expect(listOf(listed['transactions']).single['id'], transactionId);
    final balance = await call('finance.account.balance', {'accountId': accountId});
    expect(balance['balanceMinor'], 1000000 - 1235);

    final deleted = await call('finance.transaction.delete', {'transactionId': transactionId});
    expect(deleted['deleted'], true);
    expect(deleted['transactionId'], transactionId);
    expect(mapOf(deleted['transaction'])['id'], transactionId);
    expect(afterWriteCount, 2);
    expect((await call('finance.transactions'))['total'], 0);
    expect((await call('finance.account.balance', {'accountId': accountId}))['balanceMinor'], 1000000);
    await expectLater(
      call('finance.transaction.delete', {'transactionId': transactionId}),
      invalidParams('Unknown transactionId: $transactionId'),
    );
  });

  test('validates arguments, amounts, currencies and template rules', () async {
    final accountId = await createAccount();

    await expectLater(
      service().call('finance.accounts', {'bogus': true}),
      invalidParams('Unknown argument for finance.accounts: bogus'),
    );
    await expectLater(
      call('finance.account.save', {'name': 'Bad', 'currency': 'US'}),
      invalidParams('currency must be a currency or asset code'),
    );
    await expectLater(
      call('finance.transaction.create', {'accountId': accountId, 'direction': 'expense', 'amount': '0'}),
      invalidParams('amount must be greater than zero'),
    );
    await expectLater(
      call('finance.transaction.create', {'accountId': accountId, 'direction': 'expense', 'amount': 'nope'}),
      invalidParams('amount is not a valid amount'),
    );
    await expectLater(
      call('finance.transaction.create', {
        'accountId': accountId,
        'direction': 'expense',
        'amount': '10',
        'categoryId': 'missing',
      }),
      invalidParams('Unknown categoryId: missing'),
    );
    await expectLater(
      call('finance.transaction.create', {
        'accountId': accountId,
        'direction': 'expense',
        'amount': '10',
        'categoryId': 'finance-cat-salary',
      }),
      invalidParams('categoryId does not match direction'),
    );
    await expectLater(
      call('finance.transaction.create', {
        'accountId': accountId,
        'direction': 'income',
        'amount': '10',
        'categoryId': 'finance-cat-food',
      }),
      invalidParams('categoryId does not match direction'),
    );

    await expectLater(
      call('finance.recurring.save', {
        'name': 'Variable auto',
        'accountId': accountId,
        'direction': 'expense',
        'amountMode': 'variable',
        'repeat': 'monthly',
        'anchorDay': 1,
        'postingMode': 'auto',
      }),
      invalidParams('Automatic posting requires a fixed amount'),
    );
    await expectLater(
      call('finance.recurring.save', {
        'name': 'Variable amount',
        'accountId': accountId,
        'direction': 'expense',
        'amountMode': 'variable',
        'amount': '10',
        'repeat': 'daily',
      }),
      invalidParams('A variable template carries no amount'),
    );
    await expectLater(
      call('finance.recurring.save', {
        'name': 'Bad anchor',
        'accountId': accountId,
        'direction': 'expense',
        'amountMode': 'fixed',
        'amount': '10',
        'repeat': 'monthly',
        'anchorDay': 0,
      }),
      invalidParams('anchorDay must not be zero'),
    );
    await expectLater(
      call('finance.recurring.save', {
        'name': 'Bad close',
        'accountId': accountId,
        'direction': 'expense',
        'amountMode': 'fixed',
        'amount': '10',
        'repeat': 'daily',
        'startDate': '2027-01-10',
        'closeDate': '2027-01-09',
      }),
      invalidParams('closeDate must not be before startDate'),
    );
    await expectLater(
      call('finance.recurring.save', {
        'name': 'Bad window',
        'accountId': accountId,
        'direction': 'expense',
        'amountMode': 'fixed',
        'amount': '10',
        'repeat': 'daily',
        'windowMode': 'dayOfMonth',
      }),
      invalidParams('day is required for a dayOfMonth window'),
    );
  });

  test('recurring.save stores a monthly template and obligations can be paid or skipped', () async {
    final accountId = await createAccount(openingBalance: '1.000.000,00');
    afterWriteCount = 0;
    final saved = await call('finance.recurring.save', {
      'name': 'Condominio',
      'accountId': accountId,
      'direction': 'expense',
      'amountMode': 'fixed',
      'amount': '300.000,00',
      'payee': 'Administración',
      'startDate': '2027-01-01',
      'repeat': 'monthly',
      'anchorDay': 1,
      'windowMode': 'dayOfMonth',
      'day': 11,
      'postingMode': 'auto',
      'reminderOffsets': [0, 7],
    });
    expect(saved['created'], true);
    expect(saved['updated'], false);
    final templateId = saved['id']! as String;
    final template = mapOf(saved['template']);
    expect(template['id'], templateId);
    expect(template['name'], 'Condominio');
    expect(template['amountMode'], 'fixed');
    expect(template['amountMinor'], 300000);
    expect(template['currency'], 'COP');
    expect(template['posting'], 'auto');
    expect(template['active'], true);
    expect(template['startDate'], '2027-01-01');
    expect(mapOf(template['schedule'])['anchor'], '2027-01-01');
    expect(mapOf(template['schedule'])['window'], {'mode': 'dayOfMonth', 'day': 11, 'days': null});
    expect(mapOf(template['recurrence'])['frequency'], 'monthly');
    expect(mapOf(template['recurrence'])['monthDay'], 1);
    expect(template['reminderOffsets'], [0, 7]);
    expect(afterWriteCount, 1);

    final listed = await call('finance.recurring', {'direction': 'expense'});
    expect(listed['total'], 1);
    expect(listOf(listed['templates']).single['id'], templateId);

    // Saving through MCP materialises the new template immediately.
    final obligations = await call('finance.obligations', {
      'recurringId': templateId,
      'from': '2027-01-01',
      'to': '2027-01-31',
    });
    final occurrence = listOf(obligations['obligations']).single;
    expect(occurrence['occurrenceDate'], '2027-01-01');
    expect(occurrence['dueDate'], '2027-01-01');
    expect(occurrence['windowEnd'], '2027-01-11');
    expect(occurrence['status'], 'upcoming');
    expect(occurrence['amountMinor'], 300000);
    final occurrenceId = occurrence['id']! as String;

    expect(
      await repository.generateFinanceOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31)),
      0,
    );

    final paid = await call('finance.obligation.pay', {
      'occurrenceId': occurrenceId,
      'amount': '350.000,00',
      'date': '2027-01-03',
      'accountId': accountId,
      'note': 'Pagado por transferencia',
    });
    expect(paid['paid'], true);
    expect(paid['occurrenceId'], occurrenceId);
    final transactionId = paid['transactionId']! as String;
    final paidOccurrence = mapOf(paid['occurrence']);
    expect(paidOccurrence['status'], 'paid');
    expect(paidOccurrence['amountMinor'], 350000);
    expect(paidOccurrence['transactionId'], transactionId);
    expect(paidOccurrence['paidAt'], isNotNull);
    final transaction = mapOf(paid['transaction']);
    expect(transaction['id'], transactionId);
    expect(transaction['accountId'], accountId);
    expect(transaction['direction'], 'expense');
    expect(transaction['amountMinor'], 350000);
    expect(transaction['date'], '2027-01-03');
    expect(transaction['recurringId'], templateId);
    expect(transaction['occurrenceDate'], '2027-01-01');
    expect(transaction['notes'], 'Pagado por transferencia');
    expect(paid['balanceMinor'], 1000000 - 350000);
    expect(afterWriteCount, 2);

    final paidFilter = await call('finance.obligations', {'recurringId': templateId, 'status': 'paid'});
    expect(listOf(paidFilter['obligations']).single['status'], 'paid');
    await expectLater(
      call('finance.obligation.pay', {
        'occurrenceId': occurrenceId,
        'amount': '350.000,00',
        'date': '2027-01-03',
      }),
      invalidParams('Only upcoming obligations can be paid (status: paid)'),
    );
    final transactions = await call('finance.transactions', {'accountId': accountId});
    expect(transactions['total'], 1);

    expect(
      await repository.generateFinanceOccurrences(from: LocalDate(2027, 2, 1), to: LocalDate(2027, 2, 28)),
      0,
    );
    final february = await call('finance.obligations', {
      'recurringId': templateId,
      'from': '2027-02-01',
      'to': '2027-02-28',
      'status': 'upcoming',
    });
    final februaryOccurrence = listOf(february['obligations']).single;
    expect(februaryOccurrence['occurrenceDate'], '2027-02-01');
    final februaryId = februaryOccurrence['id']! as String;
    final skipped = await call('finance.obligation.skip', {'occurrenceId': februaryId});
    expect(skipped['skipped'], true);
    expect(mapOf(skipped['occurrence'])['status'], 'skipped');
    expect(afterWriteCount, 3);
    final skippedFilter = await call('finance.obligations', {'recurringId': templateId, 'status': 'skipped'});
    expect(listOf(skippedFilter['obligations']).single['status'], 'skipped');
    await expectLater(
      call('finance.obligation.skip', {'occurrenceId': februaryId}),
      invalidParams('Only upcoming obligations can be skipped (status: skipped)'),
    );
    await expectLater(
      call('finance.obligation.pay', {'occurrenceId': februaryId, 'amount': '10'}),
      invalidParams('Only upcoming obligations can be paid (status: skipped)'),
    );
    expect((await call('finance.transactions'))['total'], 1);

    final paused = await call('finance.recurring.save', {'recurringId': templateId, 'active': false});
    expect(paused['updated'], true);
    expect(mapOf(paused['template'])['active'], false);
    expect(mapOf(paused['template'])['name'], 'Condominio');
    final pausedList = await call('finance.recurring', {'includeInactive': false});
    expect(pausedList['total'], 0);
    final resumed = await call('finance.recurring.save', {'recurringId': templateId, 'active': true});
    expect(mapOf(resumed['template'])['active'], true);
    expect(afterWriteCount, 5);
  });

  test('variable obligations require an explicit amount and validate accountId', () async {
    final accountId = await createAccount();
    await seedAccount(id: 'other', name: 'Other', opening: 0);
    final saved = await call('finance.recurring.save', {
      'name': 'Variable bill',
      'accountId': accountId,
      'direction': 'expense',
      'amountMode': 'variable',
      'repeat': 'weekly',
      'weekday': 1,
      'startDate': '2027-01-04',
      'windowMode': 'daysAfter',
      'days': 3,
      'postingMode': 'manual',
    });
    expect(saved['created'], true);
    final templateId = saved['id']! as String;
    final template = mapOf(saved['template']);
    expect(template['amountMode'], 'variable');
    expect(template['amountMinor'], isNull);
    expect(template['posting'], 'manual');
    expect(mapOf(template['recurrence'])['frequency'], 'weekly');
    expect(mapOf(template['recurrence'])['weekdays'], [1]);
    expect(mapOf(template['schedule'])['window'], {'mode': 'daysAfter', 'day': null, 'days': 3});

    expect(
      await repository.generateFinanceOccurrences(from: LocalDate(2027, 1, 1), to: LocalDate(2027, 1, 31)),
      0,
    );
    final obligations = await call('finance.obligations', {
      'recurringId': templateId,
      'from': '2027-01-01',
      'to': '2027-01-10',
      'status': 'upcoming',
    });
    final occurrence = listOf(obligations['obligations']).first;
    expect(occurrence['occurrenceDate'], '2027-01-04');
    expect(occurrence['windowEnd'], '2027-01-06');
    expect(occurrence['amountMinor'], isNull);
    final occurrenceId = occurrence['id']! as String;

    await expectLater(
      call('finance.obligation.pay', {'occurrenceId': occurrenceId}),
      invalidParams('amount is required for a variable obligation'),
    );
    await expectLater(
      call('finance.obligation.pay', {
        'occurrenceId': occurrenceId,
        'accountId': 'other',
        'amount': '45.000,50',
      }),
      invalidParams('accountId must match the template account'),
    );
    final paid = await call('finance.obligation.pay', {
      'occurrenceId': occurrenceId,
      'accountId': accountId,
      'amount': '45.000,50',
      'date': '2027-01-05',
      'note': 'Variable amount',
    });
    expect(paid['paid'], true);
    final transaction = mapOf(paid['transaction']);
    expect(transaction['amountMinor'], 45001);
    expect(transaction['date'], '2027-01-05');
    expect(transaction['notes'], 'Variable amount');
    expect(mapOf(paid['occurrence'])['status'], 'paid');
    expect(paid['balanceMinor'], 1000000 - 45001);
  });

  test('recurring.save accepts stored recurrence JSON directly', () async {
    final accountId = await createAccount();
    final saved = await call('finance.recurring.save', {
      'name': 'Rent',
      'accountId': accountId,
      'direction': 'expense',
      'amountMode': 'fixed',
      'amount': '900,00',
      'startDate': '2027-01-15',
      'recurrence': {'frequency': 'monthly', 'interval': 1, 'monthDay': 15, 'until': '2027-12-31'},
      'windowMode': 'none',
      'postingMode': 'manual',
    });
    expect(saved['created'], true);
    final template = mapOf(saved['template']);
    expect(template['recurrence'], {
      'frequency': 'monthly',
      'interval': 1,
      'monthDay': 15,
      'until': '2027-12-31',
    });
    expect(mapOf(template['schedule'])['window'], {'mode': 'none', 'day': null, 'days': null});
  });

  test('account.save accepts a five-character crypto asset like USDC', () async {
    final saved = await call('finance.account.save', {
      'name': 'USD Coin',
      'kind': 'crypto',
      'currency': 'usdc',
      'openingBalance': '12.5',
    });
    final account = mapOf(saved['account']);
    expect(account['currency'], 'USDC');
    expect(account['openingBalanceMinor'], 12500000);
    final listed = await call('finance.accounts');
    expect(listed['total'], 1);
    final rates = await call('finance.rates', {'base': 'USDC', 'quote': 'USD'});
    expect(rates['total'], 0);
  });

  test('card terms and crypto wallet metadata round-trip through account.save', () async {
    final card = await call('finance.account.save', {
      'name': 'Visa Platinum',
      'kind': 'card',
      'currency': 'COP',
      'openingBalance': '1.500.000',
      'creditLimit': '5.000.000',
      'statementDay': 15,
      'paymentDays': 21,
    });
    final cardJson = mapOf(card['account']);
    expect(cardJson['kind'], 'card');
    expect(cardJson['openingBalanceMinor'], 1500000);
    expect(cardJson['creditLimitMinor'], 5000000);
    expect(cardJson['statementDay'], 15);
    expect(cardJson['paymentDays'], 21);

    final cleared = await call('finance.account.save', {'accountId': card['id'], 'creditLimit': null});
    expect(mapOf(cleared['account'])['creditLimitMinor'], isNull);
    expect(mapOf(cleared['account'])['statementDay'], 15);

    final wallet = await call('finance.account.save', {
      'name': 'Ledger BTC',
      'kind': 'crypto',
      'currency': 'BTC',
      'openingBalance': '0.0125',
      'walletNetwork': 'Bitcoin',
      'walletAddress': 'bc1qexampleaddress',
    });
    final walletJson = mapOf(wallet['account']);
    expect(walletJson['kind'], 'crypto');
    expect(walletJson['currency'], 'BTC');
    expect(walletJson['openingBalanceMinor'], 1250000);
    expect(walletJson['walletNetwork'], 'Bitcoin');
    expect(walletJson['walletAddress'], 'bc1qexampleaddress');
    expect(walletJson['creditLimitMinor'], isNull);

    await expectLater(
      call('finance.account.save', {
        'name': 'Bad day',
        'kind': 'card',
        'currency': 'USD',
        'statementDay': 32,
      }),
      throwsA(isA<McpException>()),
    );
    await expectLater(
      call('finance.account.save', {
        'name': 'Bad period',
        'kind': 'card',
        'currency': 'USD',
        'paymentDays': 0,
      }),
      throwsA(isA<McpException>()),
    );
  });
}
