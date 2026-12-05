import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/services/reminder_planner.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _FakeLinuxPlugin extends LinuxFlutterLocalNotificationsPlugin {
  final cancelled = <int>[];
  final shown = <int>[];
  final zonedScheduled = <int>[];
  int cancelAllCalls = 0;
  int initializeCalls = 0;
  int launchDetailsCalls = 0;

  @override
  Future<bool?> initialize({
    required LinuxInitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
  }) async {
    initializeCalls++;
    return true;
  }

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    LinuxNotificationDetails? notificationDetails,
    String? payload,
  }) async {
    shown.add(id);
  }

  @override
  Future<void> cancel({required int id}) async {
    cancelled.add(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
  }

  @override
  Future<void> zonedSchedule({
    required int id,
    String? title,
    String? body,
    required tz.TZDateTime scheduledDate,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    zonedScheduled.add(id);
  }

  @override
  Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails() async {
    launchDetailsCalls++;
    throw UnimplementedError('Linux has no launch details');
  }
}

void main() {
  tzdata.initializeTimeZones();

  test('reminder actions use the foreground callback path', () {
    final android = NotificationService.reminderDetails.android;
    expect(android, isNotNull);
    final actions = android!.actions;
    expect(actions, isNotNull);
    expect(
      actions!.map((action) => action.id),
      containsAll([NotificationService.snoozeAction, NotificationService.completeAction]),
    );
    expect(actions.every((action) => action.showsUserInterface), isTrue);
  });

  test('each alarm sound maps to its own Android channel and raw resource', () {
    for (final sound in SundialAlarmSound.values) {
      final android = NotificationService.detailsFor(sound).android;
      expect(android, isNotNull);
      expect(android!.channelId, NotificationService.channelIdFor(sound));
      expect(android.sound, isA<RawResourceAndroidNotificationSound>());
      expect(android.sound!.sound, 'sundial_alarm_${sound.name}');
    }
  });

  test('Linux initialization skips the unsupported launch-details call', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final plugin = _FakeLinuxPlugin();
    FlutterLocalNotificationsPlatform.instance = plugin;
    final service = NotificationService.withPluginForTest(FlutterLocalNotificationsPlugin());
    expect(service.isReady, isFalse);

    await service.initialize(deviceTimeZone: 'UTC');

    expect(service.isReady, isTrue);
    expect(plugin.initializeCalls, 1);
    expect(plugin.launchDetailsCalls, 0);
  });

  testWidgets('Linux reminders use show() and keep a snooze across a rebuild', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final plugin = _FakeLinuxPlugin();
    FlutterLocalNotificationsPlatform.instance = plugin;
    final service = NotificationService.withPlugin(FlutterLocalNotificationsPlugin());
    final now = DateTime.now();
    const date = LocalDate(2026, 11, 9);
    final first = PlannedReminder(
      notificationId: 1,
      entryId: 'entry',
      date: date,
      fireAt: now.add(const Duration(seconds: 10)),
      title: 'test',
      body: '',
    );
    final second = PlannedReminder(
      notificationId: 2,
      entryId: 'entry',
      date: date,
      fireAt: now.add(const Duration(seconds: 30)),
      title: 'test',
      body: '',
    );

    await service.reschedule([first]);
    await service.scheduleSnooze(
      notificationId: 99,
      entryId: 'entry',
      date: date,
      title: 'test',
      body: '',
      fireAt: now.add(const Duration(seconds: 20)),
    );
    await service.reschedule([second]);

    expect(plugin.zonedScheduled, isEmpty);
    expect(plugin.cancelled, contains(1));

    await tester.pump(const Duration(seconds: 20));
    expect(plugin.shown, [99]);

    await tester.pump(const Duration(seconds: 10));
    expect(plugin.shown, [99, 2]);

    await service.cancelAll();
    expect(plugin.cancelAllCalls, 1);
    await tester.pump(const Duration(seconds: 5));
    expect(plugin.shown, [99, 2]);
  });
}
