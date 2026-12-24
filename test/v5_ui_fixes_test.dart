import 'dart:async';
import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/capture/receipt_store.dart';
import 'package:sundial/features/finance/pages/manual_rates_page.dart';
import 'package:sundial/features/journal/widgets/journal_entry_sheet.dart';
import 'package:sundial/features/settings/pages/settings_detail_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/journal_entry.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

class _DelayedPlannerRepository extends PlannerRepository {
  // ignore: use_super_parameters
  _DelayedPlannerRepository(AppDatabase database) : super(database);

  final gate = Completer<void>();

  @override
  Future<void> saveJournalEntry(JournalEntry entry, {Set<String>? removedTagIds}) async {
    await gate.future;
    await super.saveJournalEntry(entry, removedTagIds: removedTagIds);
  }
}

class _NoopReceiptStore extends ReceiptStore {
  @override
  Future<void> deleteAll() async {}
}

class _FinanceCacheProbe extends ConsumerWidget {
  const _FinanceCacheProbe();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rates = ref.watch(fxRatesProvider).value?.length;
    final manual = ref.watch(manualFxRatesProvider).value?.length;
    final categories = ref.watch(financeCategoriesProvider).value?.length;
    return Text('probe:$rates:$manual:$categories', key: const ValueKey('finance-probe'));
  }
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  final now = DateTime.utc(2026, 11, 9, 12);

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
  });

  tearDown(() => database.close());

  Widget app(Widget child, {PlannerRepository? repository, ReceiptStore? receiptStore}) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(const AppSettings()),
      receiptUsageProvider.overrideWith((ref) async => const ReceiptUsage(count: 0, totalBytes: 0)),
      if (repository != null) repositoryProvider.overrideWithValue(repository),
      if (receiptStore != null) receiptStoreProvider.overrideWithValue(receiptStore),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );

  testWidgets('journal sheet blocks dismissal while the save is pending', (tester) async {
    await database.seedDefaults();
    final existing = JournalEntry(
      id: 'entry',
      date: LocalDate.parse('2026-11-09'),
      text: 'Original',
      createdAt: now,
      updatedAt: now,
    );
    await database.saveJournalEntry(existing);
    final repository = _DelayedPlannerRepository(database);

    await tester.pumpWidget(
      app(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showJournalEntrySheet(context, entry: existing),
              child: const Text('Open sheet'),
            ),
          ),
        ),
        repository: repository,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntrySheet), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Changed');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pump();
    expect(find.byWidgetPredicate((widget) => widget is PopScope && !widget.canPop), findsOneWidget);

    final navigator = Navigator.of(tester.element(find.byType(JournalEntrySheet)));
    await navigator.maybePop();
    await tester.pump();
    expect(find.byType(JournalEntrySheet), findsOneWidget);

    repository.gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntrySheet), findsNothing);
    expect((await database.readJournalEntries()).single.text, 'Changed');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('delete-all finance clears cached rates and re-seeds categories', (tester) async {
    tester.view.physicalSize = const Size(900, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await database.seedDefaults();
    final repository = FinanceRepository(database);
    await repository.ensureDefaults();
    await database.writeFxRate(
      FxRateEntry(
        base: 'USD',
        quote: 'COP',
        date: LocalDate(2026, 12, 14),
        rateText: '4000',
        source: 'frankfurter',
        provider: 'frankfurter',
        fetchedAt: now,
      ),
    );

    await tester.pumpWidget(
      app(
        const Scaffold(
          body: Column(
            children: [
              Expanded(child: SettingsDetailPage(section: SettingsDetailSection.data)),
              _FinanceCacheProbe(),
            ],
          ),
        ),
        receiptStore: _NoopReceiptStore(),
      ),
    );
    await tester.pumpAndSettle();

    String probe() => tester.widget<Text>(find.byKey(const ValueKey('finance-probe'))).data!;
    final before = probe().split(':');
    expect(int.parse(before[1]), 1);
    expect(int.parse(before[2]), 0);
    expect(int.parse(before[3]), greaterThan(0));

    await tester.tap(find.text('Delete all finance data'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Delete'));
      for (var index = 0; index < 10; index++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (var index = 0; index < 5; index++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();

    final after = probe().split(':');
    expect(int.parse(after[1]), 0);
    expect(int.parse(after[2]), 0);
    expect(int.parse(after[3]), greaterThan(0));
    expect(await database.readFxRate('USD', 'COP', LocalDate(2026, 12, 14)), isNull);
    expect(await repository.readCategories(includeArchived: true), isNotEmpty);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
