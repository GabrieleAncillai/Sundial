import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/i18n/l10n.dart';
import '../models/app_settings.dart';
import 'reminder_planner.dart';

/// Thin wrapper around `flutter_local_notifications`.
///
/// All schedule arithmetic lives in `reminder_planner.dart`; this class only
/// initialises the plugin, asks for permissions and signs the plan.
class NotificationService {
  NotificationService() : _plugin = FlutterLocalNotificationsPlugin();

  @visibleForTesting
  NotificationService.withPlugin(this._plugin, {this._deviceTimeZone = 'UTC'}) : _ready = true;

  /// Test-only constructor that leaves the service uninitialised so
  /// [initialize] can be exercised on Linux.
  @visibleForTesting
  NotificationService.withPluginForTest(this._plugin, {this._deviceTimeZone = 'UTC'});

  static const channelId = 'sundial_reminders';
  static const channelName = 'Sundial reminders';
  static const channelDescription = 'Entry and all-day reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  final Set<int> _scheduledIds = {};
  final Map<int, Timer> _linuxTimers = {};
  bool _ready = false;
  String _deviceTimeZone = 'UTC';
  SundialAlarmSound _alarmSound = SundialAlarmSound.chime;
  (String, LocalDate?)? _pendingEntry;
  (String, String, LocalDate?)? _pendingAction;

  /// Called when a notification is tapped while the app is running. The date is
  /// the occurrence the reminder belonged to, so a recurring series opens on
  /// the notified day rather than on its anchor.
  void Function(String entryId, LocalDate? date)? onOpenEntry;

  /// Called for the snooze/complete action buttons where the platform supports
  /// them. The callback runs on the app side, never in the notification helper.
  void Function(String actionId, String entryId, LocalDate? date)? onAction;

  /// Action identifiers used by the Android notification buttons.
  static const snoozeAction = 'snooze';
  static const completeAction = 'complete';

  /// Actions must open the app: the plugin's silent action path needs a
  /// declared background receiver, whereas the foreground path delivers the
  /// action to [onAction] and cancels the notification for us.
  static const reminderDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      actions: [
        AndroidNotificationAction(snoozeAction, 'Snooze 10 minutes', showsUserInterface: true),
        AndroidNotificationAction(completeAction, 'Mark complete', showsUserInterface: true),
      ],
    ),
    linux: LinuxNotificationDetails(),
  );

  bool get isReady => _ready;

  static String channelIdFor(SundialAlarmSound sound) => 'sundial_reminders_${sound.name}';

  /// A warning is informational: it carries no snooze/complete actions because
  /// the decision belongs in the app, not in the shade.
  static const runawayDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    ),
    linux: LinuxNotificationDetails(),
  );

  /// Android keeps one channel per alarm sound because a channel's sound cannot
  /// be changed after creation. Linux uses the desktop notification sound.
  static NotificationDetails detailsFor(SundialAlarmSound sound) => NotificationDetails(
    android: AndroidNotificationDetails(
      channelIdFor(sound),
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      sound: RawResourceAndroidNotificationSound('sundial_alarm_${sound.name}'),
      actions: const [
        AndroidNotificationAction(snoozeAction, 'Snooze 10 minutes', showsUserInterface: true),
        AndroidNotificationAction(completeAction, 'Mark complete', showsUserInterface: true),
      ],
    ),
    linux: const LinuxNotificationDetails(),
  );

  void setAlarmSound(SundialAlarmSound sound) => _alarmSound = sound;

  AppLocalizations _localizations() {
    final locale = PlatformDispatcher.instance.locale;
    return lookupAppLocalizations(Locale(locale.languageCode == 'es' ? 'es' : 'en'));
  }

  NotificationDetails _localizedRunawayDetails() {
    final l10n = _localizations();
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        l10n.notificationChannelName,
        channelDescription: l10n.notificationChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      linux: const LinuxNotificationDetails(),
    );
  }

  NotificationDetails _localizedDetailsFor(SundialAlarmSound sound) {
    final l10n = _localizations();
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelIdFor(sound),
        l10n.notificationChannelName,
        channelDescription: l10n.notificationChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        sound: RawResourceAndroidNotificationSound('sundial_alarm_${sound.name}'),
        actions: [
          AndroidNotificationAction(snoozeAction, l10n.notificationSnoozeAction, showsUserInterface: true),
          AndroidNotificationAction(
            completeAction,
            l10n.notificationCompleteAction,
            showsUserInterface: true,
          ),
        ],
      ),
      linux: const LinuxNotificationDetails(),
    );
  }

  (String, LocalDate?)? takePendingEntry() {
    final pending = _pendingEntry;
    _pendingEntry = null;
    return pending;
  }

  (String, String, LocalDate?)? takePendingAction() {
    final action = _pendingAction;
    _pendingAction = null;
    return action;
  }

  Future<void> initialize({
    required String deviceTimeZone,
    SundialAlarmSound alarmSound = SundialAlarmSound.chime,
  }) async {
    if (_ready) return;
    _deviceTimeZone = deviceTimeZone;
    _alarmSound = alarmSound;
    try {
      const android = AndroidInitializationSettings('ic_stat_sundial');
      const linux = LinuxInitializationSettings(defaultActionName: 'Sundial');
      await _plugin.initialize(
        settings: const InitializationSettings(android: android, linux: linux),
        onDidReceiveNotificationResponse: _onResponse,
      );

      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        final l10n = _localizations();
        for (final sound in SundialAlarmSound.values) {
          final channel = AndroidNotificationChannel(
            channelIdFor(sound),
            l10n.notificationChannelName,
            description: l10n.notificationChannelDescription,
            importance: Importance.high,
            sound: RawResourceAndroidNotificationSound('sundial_alarm_${sound.name}'),
          );
          await android?.createNotificationChannel(channel);
        }
      }

      // Linux has no notification-launch details; the plugin throws
      // UnimplementedError for them. A tap on a running Linux session is
      // delivered through the response callback instead.
      if (defaultTargetPlatform != TargetPlatform.linux) {
        final launch = await _plugin.getNotificationAppLaunchDetails();
        if (launch?.didNotificationLaunchApp == true) {
          final response = launch?.notificationResponse;
          final payload = _decodePayload(response?.payload);
          if (payload != null) {
            final actionId = response?.actionId;
            if (actionId == snoozeAction || actionId == completeAction) {
              _pendingAction = (actionId!, payload.$1, payload.$2);
            } else {
              _pendingEntry = (payload.$1, payload.$2);
            }
          }
        }
      }
      _ready = true;
    } catch (_) {
      // A desktop session without a notification daemon must not break the
      // planner. The app keeps working; reminders are simply unavailable.
      _ready = false;
    }
  }

  /// Requests the Android notification and exact-alarm permissions.
  ///
  /// Returns false only when notification permission is denied. An exact-alarm
  /// denial degrades to inexact scheduling instead of dropping the reminder.
  Future<bool> ensurePermissions() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;

    try {
      final notifications = await android.requestNotificationsPermission() ?? true;
      if (!notifications) return false;
      final exact = await android.canScheduleExactNotifications() ?? true;
      if (!exact) {
        await android.requestExactAlarmsPermission();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Replaces the planner-owned pending queue with [plans].
  ///
  /// Only IDs this service scheduled are cancelled, so a one-off snooze is not
  /// wiped by the resume rebuild that follows a notification action.
  Future<void> reschedule(List<PlannedReminder> plans) async {
    if (!_ready) return;
    try {
      for (final id in _scheduledIds.toList()) {
        _linuxTimers.remove(id)?.cancel();
        await _plugin.cancel(id: id);
        _scheduledIds.remove(id);
      }
      if (plans.isEmpty) return;

      if (defaultTargetPlatform == TargetPlatform.linux) {
        for (final plan in plans) {
          _scheduleLinux(
            notificationId: plan.notificationId,
            entryId: plan.entryId,
            date: plan.date,
            title: plan.title,
            body: plan.body,
            fireAt: plan.fireAt,
            plannerOwned: true,
          );
        }
        return;
      }

      var exact = true;
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        exact = await android?.canScheduleExactNotifications() ?? true;
      }
      final mode = exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      for (final plan in plans) {
        try {
          final scheduled = tz.TZDateTime.from(plan.fireAt, timeZoneLocation(_deviceTimeZone));
          await _plugin.zonedSchedule(
            id: plan.notificationId,
            title: plan.title,
            body: plan.body.isEmpty ? null : plan.body,
            scheduledDate: scheduled,
            notificationDetails: _localizedDetailsFor(_alarmSound),
            androidScheduleMode: mode,
            payload: _encodePayload(plan.entryId, plan.date),
          );
          _scheduledIds.add(plan.notificationId);
        } catch (error) {
          debugPrint('Reminder schedule failed: $error');
        }
      }
    } catch (error) {
      debugPrint('Reminder reschedule failed: $error');
    }
  }

  /// Linux has no scheduling support in flutter_local_notifications. Keep a
  /// timer per pending reminder and call the implemented [show] path when it
  /// fires. This runs while the desktop app is running; the coordinator
  /// rebuilds the timers on start, resume and plan changes.
  void _scheduleLinux({
    required int notificationId,
    required String entryId,
    required LocalDate date,
    required String title,
    required String body,
    required DateTime fireAt,
    required bool plannerOwned,
  }) {
    _linuxTimers.remove(notificationId)?.cancel();
    final delay = fireAt.difference(DateTime.now());
    final timer = Timer(delay.isNegative ? Duration.zero : delay, () async {
      _linuxTimers.remove(notificationId);
      if (plannerOwned) _scheduledIds.remove(notificationId);
      try {
        await _plugin.show(
          id: notificationId,
          title: title,
          body: body.isEmpty ? null : body,
          notificationDetails: _localizedDetailsFor(_alarmSound),
          payload: _encodePayload(entryId, date),
        );
      } catch (error) {
        debugPrint('Reminder show failed: $error');
      }
    });
    _linuxTimers[notificationId] = timer;
    if (plannerOwned) _scheduledIds.add(notificationId);
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    for (final timer in _linuxTimers.values) {
      timer.cancel();
    }
    _linuxTimers.clear();
    _scheduledIds.clear();
    try {
      if (defaultTargetPlatform == TargetPlatform.linux) {
        await _plugin
            .resolvePlatformSpecificImplementation<LinuxFlutterLocalNotificationsPlugin>()
            ?.cancelAll();
      } else {
        await _plugin.cancelAllPendingNotifications();
      }
    } catch (_) {
      // Keep the planner usable when the platform channel is unavailable.
    }
  }

  /// Schedules a one-off reminder. Used by the snooze action; the original
  /// reminder keeps its own id, so this replaces the notification cleanly.
  Future<void> scheduleSnooze({
    required int notificationId,
    required String entryId,
    required LocalDate date,
    required String title,
    required String body,
    required DateTime fireAt,
  }) async {
    if (!_ready) return;
    if (defaultTargetPlatform == TargetPlatform.linux) {
      _scheduleLinux(
        notificationId: notificationId,
        entryId: entryId,
        date: date,
        title: title,
        body: body,
        fireAt: fireAt,
        plannerOwned: false,
      );
      return;
    }
    try {
      final scheduled = tz.TZDateTime.from(fireAt, timeZoneLocation(_deviceTimeZone));
      await _plugin.zonedSchedule(
        id: notificationId,
        title: title,
        body: body.isEmpty ? null : body,
        scheduledDate: scheduled,
        notificationDetails: _localizedDetailsFor(_alarmSound),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: _encodePayload(entryId, date),
      );
    } catch (_) {
      // A missed snooze is a missed notification, not a broken planner.
    }
  }

  Future<void> cancel(int notificationId) async {
    if (!_ready) return;
    _linuxTimers.remove(notificationId)?.cancel();
    _scheduledIds.remove(notificationId);
    try {
      await _plugin.cancel(id: notificationId);
    } catch (_) {
      // Best effort.
    }
  }

  /// A single "still working?" warning for a runaway session.
  Future<void> showRunawayWarning({
    required int notificationId,
    required String title,
    required String body,
  }) async {
    try {
      await _plugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: _localizedRunawayDetails(),
      );
    } catch (error) {
      debugPrint('Runaway warning failed: $error');
    }
  }

  void _onResponse(NotificationResponse response) {
    final payload = _decodePayload(response.payload);
    if (payload == null) return;
    final actionId = response.actionId;
    if (actionId != null && (actionId == snoozeAction || actionId == completeAction)) {
      final callback = onAction;
      if (callback != null) {
        callback(actionId, payload.$1, payload.$2);
        return;
      }
    }
    final callback = onOpenEntry;
    if (callback != null) {
      callback(payload.$1, payload.$2);
    } else {
      _pendingEntry = (payload.$1, payload.$2);
    }
  }

  static String _encodePayload(String entryId, LocalDate date) =>
      jsonEncode({'entryId': entryId, 'date': date.iso});

  static (String, LocalDate?)? _decodePayload(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (!raw.startsWith('{')) return (raw, null);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return (raw, null);
      final entryId = decoded['entryId'];
      if (entryId is! String || entryId.isEmpty) return null;
      LocalDate? date;
      final dateRaw = decoded['date'];
      if (dateRaw is String) {
        try {
          date = LocalDate.parse(dateRaw);
        } on FormatException {
          date = null;
        }
      }
      return (entryId, date);
    } on FormatException {
      return (raw, null);
    }
  }
}
