import 'dart:ffi';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/backup/auto_backup_service.dart';
import 'package:sundial/features/backup/backup_service.dart';
import 'package:sundial/features/finance/capture/receipt_store.dart';
import 'package:sundial/features/home_widget/home_widget_service.dart';
import 'package:sundial/features/media/media_store.dart';
import 'package:sundial/features/mcp/mcp_server.dart';
import 'package:sundial/features/settings/pages/settings_detail_page.dart';
import 'package:sundial/features/sync/sync_service.dart';
import 'package:sundial/models/local_identity.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/background_sync.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

import 'support/media_fixture.dart';

class _NoopSync implements SyncService {
  @override
  final ValueNotifier<SyncState> state = ValueNotifier(const SyncState());

  int stops = 0;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async => stops++;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _NoopMcp implements McpServer {
  int stops = 0;

  @override
  Future<int> start({
    required LocalIdentity identity,
    required bool writesEnabled,
    int port = 0,
    InternetAddress? address,
  }) async => port;

  @override
  Future<void> stop() async => stops++;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _FakeHomeWidget extends HomeWidgetService {
  int cleared = 0;

  @override
  Future<void> clear() async => cleared++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  });

  testWidgets('Delete all data clears the plan, receipts, backups and widget payload', (tester) async {
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    final root = Directory.systemTemp.createTempSync('sundial-delete-all');
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        pathProvider,
        null,
      );
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      pathProvider,
      (call) async => root.path,
    );

    final mediaDir = Directory('${root.path}/media');
    final backupDir = Directory('${root.path}/backups')..createSync(recursive: true);
    final receiptDir = Directory('${root.path}/receipts')..createSync(recursive: true);
    late AppDatabase database;
    late ReceiptStore receiptStore;
    late AutoBackupService autoBackup;
    await tester.runAsync(() async {
      database = AppDatabase(
        NativeDatabase.memory(),
        defaultTimeZone: 'Europe/Madrid',
        mediaStore: MediaStore(directory: mediaDir),
      );
      await database.seedDefaults();
      await database.saveEntry(
        Entry(
          id: 'task',
          spaceId: 'personal',
          title: 'Task',
          date: LocalDate.parse('2026-11-09'),
          allDay: true,
          createdAt: DateTime.utc(2026, 11, 1),
          updatedAt: DateTime.utc(2026, 11, 1),
        ),
      );
      receiptStore = ReceiptStore(root: () async => receiptDir);
      await receiptStore.save(tinyPng);
      autoBackup = AutoBackupService(BackupService(database, mediaDirectory: mediaDir), directory: backupDir);
      await autoBackup.runNow();
    });
    addTearDown(database.close);
    expect(receiptDir.listSync(), isNotEmpty);
    expect(backupDir.listSync(), isNotEmpty);

    final widget = _FakeHomeWidget();
    final sync = _NoopSync();
    final mcp = _NoopMcp();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          notificationServiceProvider.overrideWithValue(NotificationService()),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
          receiptStoreProvider.overrideWithValue(receiptStore),
          autoBackupServiceProvider.overrideWithValue(autoBackup),
          homeWidgetServiceProvider.overrideWithValue(widget),
          syncServiceProvider.overrideWithValue(sync),
          mcpServerProvider.overrideWithValue(mcp),
          backgroundSyncProvider.overrideWithValue(const NoopBackgroundSync()),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsDetailPage(section: SettingsDetailSection.data),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Delete all data'));
    await tester.tap(find.text('Delete all data'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      if (receiptDir.listSync().isEmpty && widget.cleared > 0) break;
    }
    await tester.pumpAndSettle();

    late Entry? deleted;
    await tester.runAsync(() async {
      deleted = await database.readEntry('task');
    });
    expect(deleted, isNull);
    expect(receiptDir.existsSync() ? receiptDir.listSync() : const <FileSystemEntity>[], isEmpty);
    expect(backupDir.existsSync() ? backupDir.listSync() : const <FileSystemEntity>[], isEmpty);
    expect(widget.cleared, 1);
    expect(sync.stops, greaterThanOrEqualTo(1));
    expect(mcp.stops, greaterThanOrEqualTo(1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
