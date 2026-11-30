import 'dart:ffi';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/home_widget/home_widget_refresh.dart';
import 'package:sundial/features/home_widget/home_widget_service.dart';
import 'package:sundial/features/mcp/mcp_server.dart';
import 'package:sundial/features/mcp/pages/mcp_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/local_identity.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
  });

  final now = DateTime.utc(2026, 11, 9, 12);
  final today = LocalDate.parse('2026-11-09');
  final identity = LocalIdentity(
    deviceId: 'self',
    deviceName: 'Linux',
    username: 'tester',
    pinSalt: 'c2FsdA==',
    pinHash: 'aGFzaA==',
    certificatePem: 'cert',
    privateKeyPem: 'key',
    mcpToken: 'secret-token',
    createdAt: now,
    updatedAt: now,
  );

  Future<AppDatabase> openDatabase() async {
    final database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    await database.saveIdentity(identity);
    return database;
  }

  _FakeMcpServer buildServer(AppDatabase database, {int port = 0, String? error}) => _FakeMcpServer(
    repository: PlannerRepository(database),
    settings: () => const AppSettings(),
    port: port,
    error: error,
  );

  Future<void> pumpPage(
    WidgetTester tester, {
    required AppDatabase database,
    required McpServer server,
    required AppSettings settings,
  }) async {
    tester.view.physicalSize = const ui.Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
          initialSettingsProvider.overrideWithValue(settings),
          mcpServerProvider.overrideWithValue(server),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const McpPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Finder selectableText(String value) =>
      find.byWidgetPredicate((widget) => widget is SelectableText && widget.data == value);

  testWidgets('shows a stopped endpoint and the current tool names', (tester) async {
    final database = await openDatabase();
    addTearDown(database.close);
    final server = buildServer(database);

    await pumpPage(tester, database: database, server: server, settings: const AppSettings());

    expect(find.text('MCP endpoint is off.'), findsOneWidget);
    expect(server.boundPort, 0);
    final renderedTools = server.toolNames.join('\n');
    expect(renderedTools, isNotEmpty);
    expect(selectableText(renderedTools), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('shows the actual bound port and catalog when running', (tester) async {
    final database = await openDatabase();
    addTearDown(database.close);
    final server = buildServer(database, port: 18765);

    await pumpPage(
      tester,
      database: database,
      server: server,
      settings: const AppSettings(mcpEnabled: true, mcpPort: 18765),
    );

    expect(find.text('Listening on 127.0.0.1:18765'), findsOneWidget);
    expect(find.text('MCP endpoint is off.'), findsNothing);
    expect(selectableText(server.toolNames.join('\n')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('reports a bind failure as failed instead of stopped', () async {
    final database = await openDatabase();
    addTearDown(database.close);
    final server = buildServer(database, error: 'Address already in use');

    expect(server.boundPort, 0);
    expect(server.lastError, isNotNull);
    expect(mcpEndpointStatus(server), McpEndpointStatus.failed);
  });

  test('refreshes the home widget with the saved locale', () async {
    final database = await openDatabase();
    addTearDown(database.close);
    await database.saveEntry(
      Entry(
        id: 'plants',
        spaceId: 'home',
        title: 'Water the plants',
        date: today,
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final widgetService = _RecordingHomeWidgetService();
    var settings = const AppSettings();
    final refresh = HomeWidgetRefresh(
      repository: PlannerRepository(database),
      widgetService: widgetService,
      deviceTimeZone: () => 'Europe/Madrid',
      settings: () => settings,
      clock: () => now,
    );

    await refresh.refresh();
    expect(widgetService.last?.title, 'Today');
    expect(widgetService.last?.plan, contains('Water the plants'));

    settings = const AppSettings(locale: Locale('es'));
    await refresh.refresh();
    expect(widgetService.last?.title, 'Hoy');
    expect(widgetService.last?.plan, contains('Water the plants'));
  });
}

class _FakeMcpServer extends McpServer {
  _FakeMcpServer({required super.repository, required super.settings, required this.port, this.error})
    : super(
        deviceTimeZone: () => 'Europe/Madrid',
        clock: () => DateTime.utc(2026, 11, 9, 12),
        afterWrite: () async {},
      );

  final int port;
  final String? error;

  @override
  int get boundPort => port;

  @override
  String? get lastError => error;

  @override
  List<String> get toolNames => const [
    'plan.today',
    'plan.range',
    'plan.get',
    'home.shopping',
    'home.inventory',
    'work.next_shifts',
    'stats.summary',
  ];

  @override
  List<String> get allToolNames => toolNames;

  @override
  Future<void> stop() async {}
}

class _RecordingHomeWidgetService extends HomeWidgetService {
  HomeWidgetData? last;

  @override
  Future<void> update(HomeWidgetData data) async {
    last = data;
  }
}
