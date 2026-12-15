import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/backup/backup_service.dart';
import 'package:sundial/features/media/media_store.dart';
import 'package:sundial/features/sync/sync_store.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

import 'support/media_fixture.dart';

/// Backup and replica-sync coverage for the v22 finance tables.
///
/// The finance rows are written through the generated companions rather than
/// the repository: this test owns the storage/sync contract, not the ledger
/// rules, and must keep working while the repository layer is edited.
void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  final now = DateTime.utc(2026, 12, 1, 9);
  final accountStart = LocalDate.parse('2026-01-01');
  final rentDay = LocalDate.parse('2026-12-01');
  final rentPaidOn = LocalDate.parse('2026-12-02');
  final cafeDay = LocalDate.parse('2026-12-03');

  late AppDatabase source;

  setUp(() async {
    source = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await source.seedDefaults();
  });

  tearDown(() => source.close());

  Future<void> seedFinance(AppDatabase database) async {
    await database
        .into(database.financeCategoryRecords)
        .insert(
          FinanceCategoryRecordsCompanion.insert(
            id: 'fin-cat-food',
            name: 'Food',
            direction: const Value('out'),
            icon: const Value('shopping_basket'),
            color: const Value(0xFFB07D5C),
            position: const Value(3),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await database
        .into(database.financeAccountRecords)
        .insert(
          FinanceAccountRecordsCompanion.insert(
            id: 'fin-acc-bank',
            name: 'Main bank',
            kind: const Value('bank'),
            currency: 'EUR',
            openingBalanceMinor: const Value(100000),
            openingDateKey: accountStart.key,
            institution: const Value('Banco'),
            icon: const Value('account_balance'),
            color: const Value(0xFF2F7ED8),
            position: const Value(0),
            notes: const Value('Salary account'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await database
        .into(database.financeRecurringRecords)
        .insert(
          FinanceRecurringRecordsCompanion.insert(
            id: 'fin-rec-rent',
            name: 'Rent',
            direction: 'out',
            accountId: 'fin-acc-bank',
            currency: 'EUR',
            amountMode: 'fixed',
            fixedAmountMinor: const Value(85000),
            categoryId: const Value('fin-cat-food'),
            payee: const Value('Landlord'),
            recurrenceJson: jsonEncode(
              const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 1).toJson(),
            ),
            windowMode: const Value('dayOfMonth'),
            payByDay: const Value(11),
            posting: const Value('manual'),
            reminderOffsetsJson: const Value('[1440,60]'),
            startDateKey: accountStart.key,
            notes: const Value('Flat'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await database
        .into(database.financeOccurrenceRecords)
        .insert(
          FinanceOccurrenceRecordsCompanion.insert(
            id: 'fin-occ-rent-2026-12',
            recurringId: 'fin-rec-rent',
            occurrenceDateKey: rentDay.key,
            dueDateKey: rentDay.key,
            windowEndKey: LocalDate.parse('2026-12-11').key,
            status: const Value('auto_posted'),
            amountMinor: const Value(85000),
            paidAt: Value(DateTime.utc(2026, 12, 2, 8)),
            transactionId: const Value('fin-tx-rent'),
            note: const Value('Paid early'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await database
        .into(database.financeTransactionRecords)
        .insert(
          FinanceTransactionRecordsCompanion.insert(
            id: 'fin-tx-rent',
            accountId: 'fin-acc-bank',
            dateKey: rentPaidOn.key,
            direction: 'out',
            amountMinor: 85000,
            currency: 'EUR',
            categoryId: const Value('fin-cat-food'),
            payee: const Value('Landlord'),
            notes: const Value('December rent'),
            recurringId: const Value('fin-rec-rent'),
            occurrenceDateKey: Value(rentDay.key),
            createdAt: now,
            updatedAt: now,
          ),
        );
    // The fx columns are an immutable snapshot: a restore must keep them
    // exactly, even though the rate cache itself never travels.
    await database
        .into(database.financeTransactionRecords)
        .insert(
          FinanceTransactionRecordsCompanion.insert(
            id: 'fin-tx-cafe',
            accountId: 'fin-acc-bank',
            dateKey: cafeDay.key,
            direction: 'out',
            amountMinor: 1250,
            currency: 'EUR',
            categoryId: const Value('fin-cat-food'),
            payee: const Value('Cafe'),
            notes: const Value('Coffee in Madrid'),
            fxRate: const Value('4414.16'),
            fxRateDateKey: Value(rentPaidOn.key),
            fxSource: const Value('frankfurter'),
            fxConvertedMinor: const Value(5517700),
            fxDisplayCurrency: const Value('COP'),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> adoptDataset(AppDatabase target, AppDatabase from) async {
    final state = await from.syncDeviceState();
    await target.customStatement("UPDATE sync_device_state_records SET dataset_id = ? WHERE id = 'local'", [
      state.datasetId,
    ]);
  }

  test('backup schema 23 carries finance rows and never the rate cache', () async {
    await seedFinance(source);
    await source
        .into(source.fxRateRecords)
        .insert(
          FxRateRecordsCompanion.insert(
            base: 'EUR',
            quote: 'USD',
            rateDateKey: rentDay.key,
            rateText: '1.1111',
            provider: const Value('test'),
            fetchedAt: now,
          ),
        );

    final exported = await BackupService(source).exportJson();
    final payload = jsonDecode(exported) as Map<String, Object?>;

    expect(BackupService.currentSchemaVersion, 23);
    expect(payload['schemaVersion'], 23);
    expect(
      payload.keys.where((key) => key.startsWith('finance')),
      unorderedEquals([
        'financeAccounts',
        'financeCategories',
        'financeRecurring',
        'financeOccurrences',
        'financeTransactions',
      ]),
    );
    expect(payload.containsKey('fxRates'), isFalse);
    expect(exported, isNot(contains('1.1111')));
    expect(exported, isNot(contains('fx_rate_records')));

    // Every non-device-local column travels. Comparing whole key sets means a
    // column dropped from the export map fails here instead of silently
    // defaulting on restore.
    Map<String, Object?> firstRow(Object? rows) => (rows! as List).cast<Map<String, Object?>>().first;
    expect(firstRow(payload['financeAccounts']).keys.toSet(), {
      'id',
      'name',
      'kind',
      'currency',
      'openingBalanceMinor',
      'openingDateKey',
      'institution',
      'icon',
      'color',
      'position',
      'notes',
      'creditLimitMinor',
      'statementDay',
      'paymentDays',
      'walletAddress',
      'walletNetwork',
      'archivedAt',
      'createdAt',
      'updatedAt',
      'deletedAt',
    });
    expect(firstRow(payload['financeCategories']).keys.toSet(), {
      'id',
      'name',
      'direction',
      'icon',
      'color',
      'position',
      'archivedAt',
      'createdAt',
      'updatedAt',
      'deletedAt',
    });
    expect(firstRow(payload['financeRecurring']).keys.toSet(), {
      'id',
      'name',
      'direction',
      'accountId',
      'currency',
      'amountMode',
      'fixedAmountMinor',
      'categoryId',
      'payee',
      'recurrenceJson',
      'windowMode',
      'payByDay',
      'windowDays',
      'posting',
      'reminderOffsetsJson',
      'startDateKey',
      'active',
      'notes',
      'createdAt',
      'updatedAt',
      'deletedAt',
    });
    expect(firstRow(payload['financeOccurrences']).keys.toSet(), {
      'id',
      'recurringId',
      'occurrenceDateKey',
      'dueDateKey',
      'windowEndKey',
      'status',
      'amountMinor',
      'paidAt',
      'transactionId',
      'note',
      'createdAt',
      'updatedAt',
    });
    expect(firstRow(payload['financeTransactions']).keys.toSet(), {
      'id',
      'accountId',
      'dateKey',
      'direction',
      'amountMinor',
      'currency',
      'categoryId',
      'payee',
      'notes',
      'recurringId',
      'occurrenceDateKey',
      'transferGroupId',
      'attachmentMediaId',
      'fxRate',
      'fxRateDateKey',
      'fxSource',
      'fxConvertedMinor',
      'fxDisplayCurrency',
      'postedLate',
      'createdAt',
      'updatedAt',
      'deletedAt',
    });

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(exported);

    // Every finance field survives, including the transaction's fx snapshot.
    final accounts = await target.select(target.financeAccountRecords).get();
    expect(accounts.single.id, 'fin-acc-bank');
    expect(accounts.single.name, 'Main bank');
    expect(accounts.single.kind, 'bank');
    expect(accounts.single.currency, 'EUR');
    expect(accounts.single.openingBalanceMinor, 100000);
    expect(accounts.single.openingDateKey, accountStart.key);
    expect(accounts.single.institution, 'Banco');
    expect(accounts.single.icon, 'account_balance');
    expect(accounts.single.color, 0xFF2F7ED8);
    expect(accounts.single.notes, 'Salary account');

    final categories = await target.select(target.financeCategoryRecords).get();
    expect(categories.single.id, 'fin-cat-food');
    expect(categories.single.direction, 'out');
    expect(categories.single.icon, 'shopping_basket');
    expect(categories.single.position, 3);

    final templates = await target.select(target.financeRecurringRecords).get();
    expect(templates.single.id, 'fin-rec-rent');
    expect(templates.single.direction, 'out');
    expect(templates.single.accountId, 'fin-acc-bank');
    expect(templates.single.categoryId, 'fin-cat-food');
    expect(templates.single.amountMode, 'fixed');
    expect(templates.single.fixedAmountMinor, 85000);
    expect(templates.single.windowMode, 'dayOfMonth');
    expect(templates.single.payByDay, 11);
    expect(templates.single.posting, 'manual');
    expect(templates.single.reminderOffsetsJson, '[1440,60]');
    expect(templates.single.startDateKey, accountStart.key);
    expect(
      RecurrenceRule.fromJson(Map<String, Object?>.from(jsonDecode(templates.single.recurrenceJson) as Map)),
      isA<RecurrenceRule>().having((rule) => rule.monthDay, 'monthDay', 1),
    );

    final occurrences = await target.select(target.financeOccurrenceRecords).get();
    expect(occurrences.single.id, 'fin-occ-rent-2026-12');
    expect(occurrences.single.recurringId, 'fin-rec-rent');
    expect(occurrences.single.status, 'auto_posted');
    expect(occurrences.single.amountMinor, 85000);
    expect(occurrences.single.paidAt?.toUtc(), DateTime.utc(2026, 12, 2, 8));
    expect(occurrences.single.transactionId, 'fin-tx-rent');

    final transactions = await target.select(target.financeTransactionRecords).get();
    expect(transactions, hasLength(2));
    final cafe = transactions.firstWhere((row) => row.id == 'fin-tx-cafe');
    expect(cafe.accountId, 'fin-acc-bank');
    expect(cafe.dateKey, cafeDay.key);
    expect(cafe.direction, 'out');
    expect(cafe.amountMinor, 1250);
    expect(cafe.currency, 'EUR');
    expect(cafe.categoryId, 'fin-cat-food');
    expect(cafe.payee, 'Cafe');
    expect(cafe.fxRate, '4414.16');
    expect(cafe.fxRateDateKey, rentPaidOn.key);
    expect(cafe.fxSource, 'frankfurter');
    expect(cafe.fxConvertedMinor, 5517700);
    expect(cafe.fxDisplayCurrency, 'COP');
    final rent = transactions.firstWhere((row) => row.id == 'fin-tx-rent');
    expect(rent.recurringId, 'fin-rec-rent');
    expect(rent.occurrenceDateKey, rentDay.key);
    expect(rent.fxRate, isNull);
    expect(rent.notes, 'December rent');

    // The cache is device-local, so a restore must not invent rows from it.
    expect(await target.select(target.fxRateRecords).get(), isEmpty);

    final before = Map<String, Object?>.from(payload);
    final after = Map<String, Object?>.from(jsonDecode(await BackupService(target).exportJson()) as Map);
    before.remove('exportedAt');
    after.remove('exportedAt');
    expect(after, before);
  });

  test('a v21 payload without finance keys imports and clears finance rows', () async {
    await source.saveEntry(
      Entry(
        id: 'keep',
        spaceId: 'personal',
        title: 'Keep me',
        date: LocalDate.parse('2026-12-01'),
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    expect((payload['financeTransactions'] as List), isEmpty);
    payload['schemaVersion'] = 21;
    for (final key in const [
      'financeAccounts',
      'financeCategories',
      'financeRecurring',
      'financeOccurrences',
      'financeTransactions',
    ]) {
      payload.remove(key);
    }

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await target.seedDefaults();
    await seedFinance(target);
    expect(await target.select(target.financeAccountRecords).get(), isNotEmpty);

    await BackupService(target).importJson(jsonEncode(payload));

    expect(await target.select(target.financeAccountRecords).get(), isEmpty);
    expect(await target.select(target.financeCategoryRecords).get(), isEmpty);
    expect(await target.select(target.financeRecurringRecords).get(), isEmpty);
    expect(await target.select(target.financeOccurrenceRecords).get(), isEmpty);
    expect(await target.select(target.financeTransactionRecords).get(), isEmpty);
    expect((await target.readEntry('keep'))?.title, 'Keep me');
  });

  test('finance entities sync parent-first and the rate cache is not an entity', () {
    final names = [for (final spec in source.syncEntities) spec.name];
    expect(
      names,
      containsAll([
        'financeAccount',
        'financeCategory',
        'financeRecurring',
        'financeOccurrence',
        'financeTransaction',
      ]),
    );

    final account = source.syncEntity('financeAccount');
    final category = source.syncEntity('financeCategory');
    final recurring = source.syncEntity('financeRecurring');
    final occurrence = source.syncEntity('financeOccurrence');
    final transaction = source.syncEntity('financeTransaction');

    expect(account.rank, SyncRank.financeAccount);
    expect(category.rank, SyncRank.financeCategory);
    expect(recurring.rank, SyncRank.financeRecurring);
    expect(occurrence.rank, SyncRank.financeOccurrence);
    expect(transaction.rank, SyncRank.financeTransaction);

    // Existing ranks keep their numbers; finance sits above them.
    expect(SyncRank.setting, 18);
    for (final rank in [account.rank, category.rank, recurring.rank, occurrence.rank, transaction.rank]) {
      expect(rank, greaterThan(SyncRank.setting));
    }
    expect(recurring.rank, greaterThan(account.rank));
    expect(recurring.rank, greaterThan(category.rank));
    expect(occurrence.rank, greaterThan(recurring.rank));
    expect(transaction.rank, greaterThan(recurring.rank));

    for (final spec in [account, category, recurring, occurrence, transaction]) {
      expect(spec.keyColumns, ['id']);
      expect(spec.unmappedColumns, isEmpty, reason: spec.name);
    }
    for (final spec in [account, category, recurring, transaction]) {
      expect(spec.softDelete, isTrue, reason: spec.name);
    }
    // Occurrences have no deleted_at column.
    expect(occurrence.softDelete, isFalse);
    expect(occurrence.fields.where((field) => field.columns.contains('deleted_at')), isEmpty);

    expect(names, isNot(contains('fxRate')));
    expect(source.syncEntities.where((spec) => spec.table.actualTableName == 'fx_rate_records'), isEmpty);
    expect(() => source.syncEntity('fxRate'), throwsArgumentError);
  });

  test('a snapshot applies finance rows and merges transaction fields per group', () async {
    await seedFinance(source);
    for (final name in const [
      'financeAccount',
      'financeCategory',
      'financeRecurring',
      'financeOccurrence',
      'financeTransaction',
    ]) {
      final spec = source.syncEntity(name);
      for (final row in await source.readSyncRows(spec)) {
        await source.recordSyncAfter(spec, spec.rowKey(row));
      }
    }

    final second = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(second.close);
    await second.seedDefaults();
    await adoptDataset(second, source);

    final store = SyncStore(source);
    final changed = <String>{};
    String? cursor;
    do {
      final page = await store.snapshotPage(cursor: cursor, limit: 4);
      final result = await SyncStore(second).applySnapshotPage(page, peerDeviceId: 'device-a');
      changed.addAll(result.changedEntities);
      cursor = page.cursor;
    } while (cursor != null);

    expect(changed, containsAll(['financeAccount', 'financeCategory', 'financeRecurring']));
    expect(changed, containsAll(['financeOccurrence', 'financeTransaction']));

    final account = (await second.select(second.financeAccountRecords).get()).single;
    expect(account.name, 'Main bank');
    expect(account.openingDateKey, accountStart.key);
    expect(account.color, 0xFF2F7ED8);
    final category = (await second.select(second.financeCategoryRecords).get()).single;
    expect(category.direction, 'out');
    final template = (await second.select(second.financeRecurringRecords).get()).single;
    expect(template.accountId, 'fin-acc-bank');
    expect(template.reminderOffsetsJson, '[1440,60]');
    final occurrence = (await second.select(second.financeOccurrenceRecords).get()).single;
    expect(occurrence.status, 'auto_posted');
    expect(occurrence.transactionId, 'fin-tx-rent');

    var cafe = (await second.select(second.financeTransactionRecords).get()).firstWhere(
      (row) => row.id == 'fin-tx-cafe',
    );
    expect(cafe.fxRate, '4414.16');
    expect(cafe.fxConvertedMinor, 5517700);
    expect(cafe.fxDisplayCurrency, 'COP');

    // Two devices edit different merge groups of the same transaction while
    // apart: the payee from the desktop and the notes from the phone must both
    // survive the exchange, and the fx group must stay untouched.
    Future<void> edit(AppDatabase database, {String? payee, String? notes}) async {
      final spec = database.syncEntity('financeTransaction');
      final before = await database.readSyncRow(spec, 'fin-tx-cafe');
      await (database.update(
        database.financeTransactionRecords,
      )..where((row) => row.id.equals('fin-tx-cafe'))).write(
        FinanceTransactionRecordsCompanion(
          payee: payee == null ? const Value.absent() : Value(payee),
          notes: notes == null ? const Value.absent() : Value(notes),
        ),
      );
      await database.recordSyncAfter(spec, 'fin-tx-cafe', before: before);
    }

    Future<void> pullChanges({
      required AppDatabase from,
      required AppDatabase to,
      required String peerId,
    }) async {
      var since = 0;
      while (true) {
        final page = await SyncStore(from).changesPage(since: since, limit: 50);
        await SyncStore(to).applyChangesPage(page, peerDeviceId: peerId);
        if (!page.hasMore) break;
        since = page.nextSince;
      }
    }

    await edit(source, payee: 'Cafe Central');
    await edit(second, notes: 'Coffee, paid by card');
    await pullChanges(from: source, to: second, peerId: 'device-a');
    await pullChanges(from: second, to: source, peerId: 'device-b');

    for (final database in [source, second]) {
      cafe = (await database.select(database.financeTransactionRecords).get()).firstWhere(
        (row) => row.id == 'fin-tx-cafe',
      );
      expect(cafe.payee, 'Cafe Central');
      expect(cafe.notes, 'Coffee, paid by card');
      expect(cafe.fxRate, '4414.16');
      expect(cafe.fxConvertedMinor, 5517700);
    }
  });

  test('a receipt id travels with its cached bytes', () async {
    final sourceMedia = await Directory.systemTemp.createTemp('sundial-finance-media');
    final restoreMedia = await Directory.systemTemp.createTemp('sundial-finance-restore');
    addTearDown(() async {
      for (final directory in [sourceMedia, restoreMedia]) {
        if (directory.existsSync()) await directory.delete(recursive: true);
      }
    });
    final mediaId = MediaStore.hashBytes(tinyPng);
    await writePng(Directory('${sourceMedia.path}/cache'), '$mediaId.png', tinyPng);

    await seedFinance(source);
    await (source.update(source.financeTransactionRecords)..where((row) => row.id.equals('fin-tx-cafe')))
        .write(FinanceTransactionRecordsCompanion(attachmentMediaId: Value(mediaId)));

    final exported = await BackupService(source, mediaDirectory: sourceMedia).exportJson();
    final media = (jsonDecode(exported) as Map<String, Object?>)['media']! as Map<String, Object?>;
    expect(media.keys, contains('${sourceMedia.path}/cache/$mediaId.png'));

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target, mediaDirectory: restoreMedia).importJson(exported);

    final cafe = (await target.select(target.financeTransactionRecords).get()).firstWhere(
      (row) => row.id == 'fin-tx-cafe',
    );
    expect(cafe.attachmentMediaId, mediaId);
    expect(File('${restoreMedia.path}/cache/$mediaId.png').existsSync(), isTrue);
    expect(
      (await target.select(target.mediaCacheRecords).get()).map((row) => row.mediaId),
      contains(mediaId),
    );
  });

  test('a malformed finance row is rejected before the plan is replaced', () async {
    await seedFinance(source);
    await source.saveEntry(
      Entry(
        id: 'keep',
        spaceId: 'personal',
        title: 'Keep me',
        date: LocalDate.parse('2026-12-01'),
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;

    final cases = <(String, void Function(Map<String, Object?>))>[
      ('financeAccounts', (row) => row['kind'] = 'cheque'),
      ('financeCategories', (row) => row['direction'] = 'incoming'),
      ('financeRecurring', (row) => row['amountMode'] = 'guess'),
      ('financeRecurring', (row) => row['posting'] = 'later'),
      ('financeRecurring', (row) => row['recurrenceJson'] = '{"frequency":"hourly"}'),
      ('financeRecurring', (row) => row['reminderOffsetsJson'] = '{"minutes":15}'),
      ('financeOccurrences', (row) => row['status'] = 'forgiven'),
      ('financeOccurrences', (row) => row['recurringId'] = 'fin-rec-missing'),
      ('financeTransactions', (row) => row['fxRate'] = 'not-a-rate'),
      ('financeTransactions', (row) => row['accountId'] = 'fin-acc-missing'),
      ('financeTransactions', (row) => row['dateKey'] = 20261340),
    ];

    for (final (key, mutate) in cases) {
      final copy = jsonDecode(jsonEncode(payload)) as Map<String, Object?>;
      mutate((copy[key]! as List).cast<Map<String, Object?>>().first);

      await expectLater(
        BackupService(source).importJson(jsonEncode(copy)),
        throwsA(isA<BackupFormatException>()),
        reason: key,
      );

      expect((await source.readEntry('keep'))?.title, 'Keep me');
      expect(await source.select(source.financeAccountRecords).get(), hasLength(1));
      expect(await source.select(source.financeTransactionRecords).get(), hasLength(2));
    }
  });

  test('backup restores card terms and crypto wallet metadata', () async {
    await seedFinance(source);
    await source
        .into(source.financeAccountRecords)
        .insert(
          FinanceAccountRecordsCompanion.insert(
            id: 'fin-acc-card',
            name: 'Visa Platinum',
            kind: const Value('card'),
            currency: 'COP',
            openingBalanceMinor: const Value(-1500000),
            openingDateKey: accountStart.key,
            creditLimitMinor: const Value(5000000),
            statementDay: const Value(15),
            paymentDays: const Value(21),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await source
        .into(source.financeAccountRecords)
        .insert(
          FinanceAccountRecordsCompanion.insert(
            id: 'fin-acc-btc',
            name: 'Ledger BTC',
            kind: const Value('crypto'),
            currency: 'BTC',
            openingBalanceMinor: const Value(1250000),
            openingDateKey: accountStart.key,
            walletNetwork: const Value('Bitcoin'),
            walletAddress: const Value('bc1qexampleaddress'),
            createdAt: now,
            updatedAt: now,
          ),
        );

    final exported = await BackupService(source).exportJson();
    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(exported);

    final card = (await target.select(target.financeAccountRecords).get()).firstWhere(
      (row) => row.id == 'fin-acc-card',
    );
    expect(card.creditLimitMinor, 5000000);
    expect(card.statementDay, 15);
    expect(card.paymentDays, 21);
    final wallet = (await target.select(target.financeAccountRecords).get()).firstWhere(
      (row) => row.id == 'fin-acc-btc',
    );
    expect(wallet.kind, 'crypto');
    expect(wallet.currency, 'BTC');
    expect(wallet.walletNetwork, 'Bitcoin');
    expect(wallet.walletAddress, 'bc1qexampleaddress');
  });
}
