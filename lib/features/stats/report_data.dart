import 'package:sundial_core/sundial_core.dart';

/// One row of a summary report, grouped by space, context or project.
class ReportRow {
  const ReportRow({
    required this.label,
    required this.tracked,
    required this.completed,
    this.spaceId,
    this.contextId,
    this.projectId,
  });

  final String label;
  final Duration tracked;
  final int completed;
  final String? spaceId;
  final String? contextId;
  final String? projectId;
}

enum ReportActivityStatus { completed, open }

/// One task, event, obligation or deadline occurrence in the report's scope.
///
/// The detailed report lists these alongside tracked sessions so completed
/// work never disappears just because no timer was running.
class ReportActivity {
  const ReportActivity({
    required this.date,
    this.start,
    this.end,
    required this.tracked,
    required this.title,
    required this.space,
    this.context,
    this.project,
    required this.status,
    required this.kind,
  });

  /// Local calendar date of the occurrence or completion.
  final DateTime date;

  /// Scheduled local start and end for timed entries; null for all-day,
  /// anytime or undated completed tasks.
  final DateTime? start;
  final DateTime? end;

  /// Total timed sessions attached to this activity within the report range.
  final Duration tracked;

  final String title;
  final String space;
  final String? context;
  final String? project;
  final ReportActivityStatus status;
  final EntryKind kind;

  bool get completed => status == ReportActivityStatus.completed;

  Duration? get scheduledDuration =>
      start != null && end != null && end!.isAfter(start!) ? end!.difference(start!) : null;
}

/// One tracked session in the detailed report.
class ReportDetail {
  const ReportDetail({
    required this.date,
    required this.start,
    required this.end,
    required this.duration,
    required this.title,
    required this.space,
    this.context,
    this.project,
  });

  final DateTime date;
  final DateTime start;
  final DateTime end;
  final Duration duration;
  final String title;
  final String space;
  final String? context;
  final String? project;
}

/// Everything a summary or detailed report needs. The PDF and CSV writers
/// depend only on this shape, not on Drift or Riverpod.
class ReportData {
  const ReportData({
    required this.title,
    required this.rangeLabel,
    required this.generatedAt,
    required this.totalTracked,
    required this.completedTasks,
    required this.openTasks,
    required this.rows,
    required this.details,
    this.activities = const <ReportActivity>[],
    this.scopeLabel = '',
    this.profileLabel = 'Sundial',
    this.languageCode = 'en',
    this.datePattern = 'yyyy-MM-dd',
  });

  final String title;
  final String rangeLabel;
  final String scopeLabel;
  final DateTime generatedAt;
  final Duration totalTracked;
  final int completedTasks;
  final int openTasks;
  final List<ReportRow> rows;
  final List<ReportDetail> details;
  final List<ReportActivity> activities;
  final String profileLabel;
  final String languageCode;

  /// Intl pattern for report dates, derived from the app date preference.
  final String datePattern;
}
