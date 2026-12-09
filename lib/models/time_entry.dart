/// One clock-in/clock-out session. [endedAt] is null while the timer runs.
class TimeEntry {
  const TimeEntry({
    required this.id,
    required this.entryId,
    this.occurrenceDateKey,
    required this.startedAt,
    this.endedAt,
    this.note = '',
    required this.createdAt,
    this.editedAt,
  });

  final String id;
  final String entryId;
  final int? occurrenceDateKey;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String note;
  final DateTime createdAt;

  /// Set when the session was written back after the fact: an explicit
  /// timestamp on start/stop, or a full session edit. Live clock-outs leave it
  /// null so stats can separate measured time from corrected time.
  final DateTime? editedAt;

  bool get isRunning => endedAt == null;

  bool get isEdited => editedAt != null;

  Duration durationAt(DateTime now) => (endedAt ?? now).difference(startedAt);
}

/// Why a manual session change is not valid.
enum TimeSessionProblem { range, startedInFuture, endedInFuture }

/// The future tolerance applied to manual timestamps. The device clock and the
/// caller's clock can differ by a few seconds without the user lying.
const timeSessionClockSkew = Duration(minutes: 2);

/// A session that has been running longer than this is almost certainly a
/// forgotten timer. Closing it without an explicit end is refused so a whole
/// day of wall-clock time is never banked silently.
const maxLiveTimeSession = Duration(hours: 24);

/// Validates a session whose start or end came from a person or an agent.
///
/// A running session has no end yet, so only its start is checked. The caller
/// decides whether a correction is allowed; this only enforces the invariants
/// that must hold for every stored row.
TimeSessionProblem? validateTimeSession({
  required DateTime startedAt,
  required DateTime? endedAt,
  required DateTime now,
  Duration clockSkew = timeSessionClockSkew,
}) {
  final limit = now.toUtc().add(clockSkew);
  final start = startedAt.toUtc();
  if (start.isAfter(limit)) return TimeSessionProblem.startedInFuture;
  final end = endedAt?.toUtc();
  if (end == null) return null;
  if (!end.isAfter(start)) return TimeSessionProblem.range;
  if (end.isAfter(limit)) return TimeSessionProblem.endedInFuture;
  return null;
}
