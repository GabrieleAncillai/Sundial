import 'dart:async';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:sundial_core/sundial_core.dart';

import '../core/i18n/l10n.dart';
import '../models/app_settings.dart';
import '../models/time_entry.dart';
import 'notification_service.dart';
import 'planner_repository.dart';

typedef GuardTimerFactory = Timer Function(Duration duration, void Function() callback);

/// Watches running time sessions and enforces the two guardrails:
///
/// - one "still working?" notification when a session crosses the configured
///   runaway threshold, and
/// - an optional pause of every running session at the local day boundary.
///
/// Timers are rebuilt from the session stream, so a pause, a finish or a new
/// session reschedules everything without keeping stale timers around.
class TimeSessionGuard {
  TimeSessionGuard({
    required this.repository,
    required this.notifications,
    required this.settings,
    required this.deviceTimeZone,
    required this.clock,
    GuardTimerFactory? timerFactory,
  }) : _timerFactory = timerFactory ?? Timer.new;

  final PlannerRepository repository;
  final NotificationService notifications;
  final AppSettings Function() settings;
  final String Function() deviceTimeZone;
  final DateTime Function() clock;
  final GuardTimerFactory _timerFactory;

  StreamSubscription<List<TimeEntry>>? _subscription;
  final Map<String, Timer> _warnTimers = <String, Timer>{};
  final Set<String> _warned = <String>{};
  Timer? _midnightTimer;
  bool _started = false;

  /// Begins watching. Safe to call more than once.
  void start() {
    if (_started) return;
    _started = true;
    _subscription = repository.watchOpenTimeEntries().listen(_apply);
  }

  /// Re-reads the current sessions, for example after a settings change.
  Future<void> rebuild() async {
    _apply(await repository.watchOpenTimeEntries().first);
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    for (final timer in _warnTimers.values) {
      timer.cancel();
    }
    _warnTimers.clear();
    _midnightTimer?.cancel();
    _midnightTimer = null;
    _started = false;
  }

  void _apply(List<TimeEntry> sessions) {
    final now = clock().toUtc();
    final config = settings();
    final active = {for (final session in sessions) session.id};
    _warned.removeWhere((id) => !active.contains(id));
    for (final id in _warnTimers.keys.toList()) {
      if (!active.contains(id)) _warnTimers.remove(id)!.cancel();
    }
    if (config.runawayWarnHours > 0) {
      for (final session in sessions) {
        if (_warned.contains(session.id)) continue;
        final due = session.startedAt.add(Duration(hours: config.runawayWarnHours));
        final delay = due.isAfter(now) ? due.difference(now) : Duration.zero;
        _warnTimers[session.id]?.cancel();
        _warnTimers[session.id] = _timerFactory(delay, () => _warn(session));
      }
    }
    _scheduleMidnight(sessions, config, now);
  }

  Future<void> _warn(TimeEntry session) async {
    _warnTimers.remove(session.id)?.cancel();
    if (_warned.contains(session.id)) return;
    _warned.add(session.id);
    final entry = await repository.readEntry(session.entryId);
    if (entry == null) return;
    final localizations = lookupAppLocalizations(_locale());
    await notifications.showRunawayWarning(
      notificationId: 0x5F000000 | (_stableNotificationId(session.id) & 0xFFFFFF),
      title: localizations.runawayTimerTitle(entry.title),
      body: localizations.runawayTimerBody(settings().runawayWarnHours),
    );
  }

  /// Deterministic FNV-1a hash so the same session keeps the same notification
  /// id across process restarts and platforms (String.hashCode is not stable).
  static int _stableNotificationId(String value) {
    var hash = 0x811c9dc5;
    for (final code in value.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }

  void _scheduleMidnight(List<TimeEntry> sessions, AppSettings config, DateTime now) {
    _midnightTimer?.cancel();
    _midnightTimer = null;
    if (!config.autoPauseAtMidnight || sessions.isEmpty) return;
    final zone = deviceTimeZone();
    final day = localDateAt(now, zone);
    var boundary = instantAt(day.addDays(1), 0, zone).toUtc();
    if (!boundary.isAfter(now)) {
      boundary = instantAt(day.addDays(2), 0, zone).toUtc();
    }
    _midnightTimer = _timerFactory(boundary.difference(now), () => _pauseAt(boundary));
  }

  Future<void> _pauseAt(DateTime boundary) async {
    final open = await repository.watchOpenTimeEntries().first;
    for (final session in open) {
      await repository.stopSession(session, at: boundary);
    }
  }

  Locale _locale() {
    final explicit = settings().locale;
    if (explicit != null) return explicit;
    final system = PlatformDispatcher.instance.locale;
    return system.languageCode.isEmpty ? const Locale('en') : system;
  }
}
