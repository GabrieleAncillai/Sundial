import 'package:sundial_core/sundial_core.dart';

import '../models/reminder.dart';

/// All-day items have no start time, so reminders count from 09:00 local.
const allDayReminderMinute = 9 * 60;

/// How far ahead reminders are scheduled. The coordinator rebuilds on every
/// app start/resume, so this only bounds the plugin queue.
const reminderHorizonDays = 90;

const maxScheduledReminders = 500;

class PlannedReminder {
  const PlannedReminder({
    required this.notificationId,
    required this.entryId,
    required this.date,
    required this.fireAt,
    required this.title,
    required this.body,
  });

  final int notificationId;
  final String entryId;
  final LocalDate date;
  final DateTime fireAt;
  final String title;
  final String body;
}

/// Builds the notification schedule from expanded occurrences and reminders.
///
/// Pure on purpose: the plugin wrapper only signs and sends this list, so the
/// arithmetic is testable without Android or Linux.
List<PlannedReminder> planReminders({
  required Iterable<EntryOccurrence> occurrences,
  required Map<String, List<Reminder>> remindersByEntry,
  required DateTime now,
  required String deviceTimeZone,
  ({int start, int end})? quietHours,
  ({int start, int end})? workHours,
}) {
  final plans = <PlannedReminder>[];
  for (final occurrence in occurrences) {
    if (occurrence.completed) continue;
    final entry = occurrence.entry;
    final reminders = remindersByEntry[entry.id];
    if (reminders == null || reminders.isEmpty) continue;

    // A timed multi-day entry is drawn on every day it covers, but its
    // reminders describe one start (or a chosen clock time on the start day).
    // Planning them for every display copy would fire identical notifications
    // at the same instant. All-day multi-day items intentionally remind daily.
    final timedStart = occurrence.startAt;
    if (!entry.allDay &&
        timedStart != null &&
        localDateAt(timedStart, deviceTimeZone) != occurrence.displayDate) {
      continue;
    }

    // A deadline has no start: its offsets count back from the due instant.
    // All-day items have neither instant and keep the 09:00 local anchor.
    final base =
        occurrence.startAt ??
        occurrence.endAt ??
        instantAt(occurrence.displayDate, allDayReminderMinute, deviceTimeZone);
    for (final reminder in reminders) {
      if (!reminder.enabled) continue;
      final fireAt = reminder.timeMinute != null
          ? instantAt(occurrence.displayDate, reminder.timeMinute!, deviceTimeZone)
          : base.subtract(Duration(minutes: reminder.offsetMinutes));
      if (!fireAt.isAfter(now)) continue;

      final minute = localMinuteAt(fireAt, deviceTimeZone);
      if (quietHours != null && isMinuteInWindow(minute, quietHours.start, quietHours.end)) continue;
      if (entry.spaceId == 'work' &&
          workHours != null &&
          !isMinuteInWindow(minute, workHours.start, workHours.end)) {
        continue;
      }

      plans.add(
        PlannedReminder(
          notificationId: notificationIdFor(
            entry.id,
            reminder.id,
            occurrence.date.key,
            displayDateKey: occurrence.displayDate.key,
          ),
          entryId: entry.id,
          date: occurrence.date,
          fireAt: fireAt,
          title: entry.title,
          body: entry.notes,
        ),
      );
    }
  }

  plans.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return plans.take(maxScheduledReminders).toList();
}

/// Stable 31-bit notification id. FNV-1a avoids `String.hashCode`, which is
/// not guaranteed to survive Dart SDK upgrades.
///
/// A recurring multi-day occurrence is drawn on several display days while it
/// shares one completion key. The display date keeps each day's reminder
/// distinct until the occurrence is completed; single-day occurrences keep the
/// same id as before.
int notificationIdFor(String entryId, String reminderId, int dateKey, {int? displayDateKey}) {
  final input = displayDateKey == null || displayDateKey == dateKey
      ? '$entryId|$reminderId|$dateKey'
      : '$entryId|$reminderId|$dateKey|$displayDateKey';
  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}
