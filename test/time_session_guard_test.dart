import 'dart:async';
import 'dart:ffi' show DynamicLibrary;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/time_entry.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial/services/time_session_guard.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';
import 'package:timezone/data/latest.dart' as tzdata;

class _FakeTimer implements Timer {
  _FakeTimer(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  bool _active = true;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;

  @override
  void cancel() => _active = false;

  void fire() {
    if (!_active) return;
    _active = false;
    callback();
  }
}

class _RecordingNotifications extends NotificationService {
  final warnings = <({int id, String title, String body})>[];

  @override
  Future<void> showRunawayWarning({
    required int notificationId,
    required String title,
    required String body,
  }) async {
    warnings.add((id: notificationId, title: title, body: body));
  }
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    tzdata.initializeTimeZones();
  });

  const zone = 'Europe/Madrid';
  late AppDatabase database;
  late PlannerRepository repository;
  late _RecordingNotifications notifications;
  late List<_FakeTimer> timers;
  late AppSettings settings;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: zone);
    await database.seedDefaults();
    repository = PlannerRepository(database);
    notifications = _RecordingNotifications();
    timers = [];
    settings = const AppSettings();
  });

  tearDown(() => database.close());

  Future<TimeEntry> startSession(String entryId, DateTime at) async {
    await database.saveEntry(
      Entry(id: entryId, spaceId: 'personal', title: 'Runaway task', createdAt: at, updatedAt: at),
    );
    return database.startTimeEntry(entryId: entryId, at: at);
  }

  TimeSessionGuard guardAt(DateTime now) => TimeSessionGuard(
    repository: repository,
    notifications: notifications,
    settings: () => settings,
    deviceTimeZone: () => zone,
    clock: () => now,
    timerFactory: (duration, callback) {
      final timer = _FakeTimer(duration, callback);
      timers.add(timer);
      return timer;
    },
  );

  test('warns once when a running session crosses the threshold', () async {
    final now = DateTime.utc(2026, 12, 9, 19);
    await startSession('runaway', now.subtract(const Duration(hours: 9)));
    settings = const AppSettings(runawayWarnHours: 8);

    final guard = guardAt(now);
    addTearDown(guard.dispose);
    guard.start();
    await pumpEventQueue();
    expect(timers, hasLength(1));
    expect(timers.single.duration, Duration.zero);

    timers.single.fire();
    await pumpEventQueue();

    expect(notifications.warnings, hasLength(1));
    expect(notifications.warnings.single.title, contains('Runaway task'));
    expect(notifications.warnings.single.body, contains('8'));

    // A rebuild must not repeat the warning for the same session.
    await guard.rebuild();
    await pumpEventQueue();
    expect(notifications.warnings, hasLength(1));
  });

  test('does not warn when the threshold is off', () async {
    final now = DateTime.utc(2026, 12, 9, 19);
    await startSession('quiet', now.subtract(const Duration(hours: 9)));
    settings = const AppSettings(runawayWarnHours: 0);

    final guard = guardAt(now);
    addTearDown(guard.dispose);
    guard.start();
    await pumpEventQueue();
    expect(timers, isEmpty);
    expect(notifications.warnings, isEmpty);
  });

  test('pauses every running session at the local midnight', () async {
    final now = DateTime.utc(2026, 12, 9, 19);
    final session = await startSession('overnight', now);
    settings = const AppSettings(runawayWarnHours: 0, autoPauseAtMidnight: true);

    final guard = guardAt(now);
    addTearDown(guard.dispose);
    guard.start();
    await pumpEventQueue();
    expect(timers, hasLength(1));
    expect(timers.single.duration, const Duration(hours: 4));

    timers.single.fire();
    await pumpEventQueue();

    final stopped = await database.readTimeEntry(session.id);
    expect(stopped!.endedAt, DateTime.utc(2026, 12, 9, 23));
    expect(await database.readOpenTimeEntry('overnight'), isNull);
  });
}
