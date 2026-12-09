// Device-test entrypoint. It seeds an isolated plan and then boots the real
// app, so a physical Android run can exercise the phone Plan/Today fixes with
// deterministic data. It is not referenced by the production entrypoint.
//
// Build:
//   flutter build apk --debug --target=tool/device_seed/main.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:sundial/app/sundial_app.dart';
import 'package:sundial/features/mcp/mcp_server.dart';
import 'package:sundial/features/sync/identity_service.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/visual_style.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial_core/sundial_core.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  initializeTimeZones();
  final timeZone = await _deviceTimeZone();
  final database = AppDatabase.open(defaultTimeZone: timeZone);
  await database.seedDefaults();
  await _seed(database, timeZone);
  final settings = AppSettings.fromMap(await database.readSettings())
      .copyWith(visualStyle: SundialVisualStyle.aero, themeMode: ThemeMode.dark, locale: const Locale('en'));
  final notifications = NotificationService();
  await notifications.initialize(deviceTimeZone: timeZone, alarmSound: settings.alarmSound);

  // A loopback MCP endpoint gives the device run a way to verify the v3
  // application/json fix from the host through adb forward.
  final repository = PlannerRepository(database);
  final identity =
      await repository.readIdentity() ??
      await IdentityService(repository).create(username: 'device-test', deviceName: 'MAR-LX3A', pin: '1234');
  final mcp = McpServer(repository: repository, deviceTimeZone: () => timeZone, settings: () => settings);
  await mcp.start(identity: identity, writesEnabled: true, port: 8765);
  debugPrint('DEVICE_MCP_TOKEN=${identity.mcpToken}');

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: timeZone)),
        notificationServiceProvider.overrideWithValue(notifications),
        initialSettingsProvider.overrideWithValue(settings),
      ],
      child: const SundialApp(),
    ),
  );
}

Future<String> _deviceTimeZone() async {
  try {
    final zone = await FlutterTimezone.getLocalTimezone();
    if (isKnownTimeZone(zone.identifier)) return zone.identifier;
  } catch (_) {
    // Fall through to UTC on platforms without a zone lookup.
  }
  return 'UTC';
}

Future<void> _seed(AppDatabase database, String timeZone) async {
  // Keep completions and any manual edits made during a device run.
  if (await database.readEntry('dev-condo') != null) return;

  final now = DateTime.now().toUtc();
  final today = localDateAt(now, timeZone);
  final monday = today.startOfWeek(DateTime.monday);

  Future<void> save(Entry entry) => database.saveEntry(entry);

  Entry allDay({
    required String id,
    required String spaceId,
    required String title,
    LocalDate? date,
    EntryKind kind = EntryKind.task,
    EntryPriority priority = EntryPriority.none,
    EntryStatus status = EntryStatus.open,
    RecurrenceRule? recurrence,
  }) => Entry(
    id: id,
    spaceId: spaceId,
    title: title,
    kind: kind,
    date: date,
    allDay: true,
    priority: priority,
    status: status,
    completedAt: status == EntryStatus.done ? now : null,
    recurrence: recurrence,
    createdAt: now,
    updatedAt: now,
  );

  Entry timed({
    required String id,
    required String title,
    required int startMinute,
    required int endMinute,
    EntryStatus status = EntryStatus.open,
  }) => Entry(
    id: id,
    spaceId: 'home',
    title: title,
    date: today,
    startMinute: startMinute,
    endMinute: endMinute,
    timeZone: timeZone,
    status: status,
    completedAt: status == EntryStatus.done ? now : null,
    createdAt: now,
    updatedAt: now,
  );

  // Personal: priority order and the completed sink on Today.
  await save(
    allDay(id: 'dev-high', spaceId: 'personal', title: '[Device] High undated', priority: EntryPriority.high),
  );
  await save(
    allDay(
      id: 'dev-medium',
      spaceId: 'personal',
      title: '[Device] Medium dated today',
      date: today,
      priority: EntryPriority.medium,
    ),
  );
  await save(
    allDay(
      id: 'dev-low',
      spaceId: 'personal',
      title: '[Device] Open low today',
      date: today,
      priority: EntryPriority.low,
    ),
  );
  await save(
    allDay(
      id: 'dev-done-high',
      spaceId: 'personal',
      title: '[Device] Done high today',
      date: today,
      priority: EntryPriority.high,
      status: EntryStatus.done,
    ),
  );

  // Home: a busy all-day strip and a realistic day lane.
  const longTitles = [
    '[Device] Agente de IA con acceso a los documentos para tareas internas',
    '[Device] Digitalizar y centralizar los documentos en un servicio cloud',
    '[Device] Mejorar las herramientas del equipo: office suite, Linux y agentes de IA',
    '[Device] Pago de Internet Datalink',
    '[Device] Buscar la pizza para la fumigación',
    '[Device] Revisar el inventario de la cámara',
  ];
  for (var index = 0; index < longTitles.length; index++) {
    await save(
      allDay(
        id: 'dev-open-$index',
        spaceId: 'home',
        title: longTitles[index],
        date: today,
        kind: EntryKind.obligation,
      ),
    );
  }
  await save(
    allDay(
      id: 'dev-condo',
      spaceId: 'home',
      title: '[Device] Pago de condominio',
      date: today,
      kind: EntryKind.obligation,
      status: EntryStatus.done,
      recurrence: RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: today.day),
    ),
  );
  await save(
    timed(id: 'dev-timed-open', title: '[Device] Timed open 10:00', startMinute: 10 * 60, endMinute: 11 * 60),
  );
  await save(
    timed(
      id: 'dev-timed-done',
      title: '[Device] Timed done 12:00',
      startMinute: 12 * 60,
      endMinute: 12 * 60 + 30,
      status: EntryStatus.done,
    ),
  );

  // Other days, so the phone week agenda has something to scroll through.
  await save(allDay(id: 'dev-monday', spaceId: 'home', title: '[Device] Monday errand', date: monday));
  await save(
    allDay(id: 'dev-saturday', spaceId: 'home', title: '[Device] Saturday errand', date: monday.addDays(5)),
  );
}
