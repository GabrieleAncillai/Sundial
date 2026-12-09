import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/time/duration_format.dart';
import '../../../core/time/time_field.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/sundial_select_field.dart';
import '../../../models/time_entry.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';

/// Opens the list of tracked sessions for [entry], including the actions that
/// correct or delete an already closed session.
Future<void> showTrackedSessionsSheet(BuildContext context, {required Entry entry}) {
  return showAppSheet<void>(
    context: context,
    builder: (_) => _TrackedSessionsSheet(entry: entry),
  );
}

class _TrackedSessionsSheet extends ConsumerWidget {
  const _TrackedSessionsSheet({required this.entry});

  final Entry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sessions = [...?ref.watch(entryTimeProvider(entry.id)).value]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final timeZone = ref.watch(deviceTimeZoneProvider);
    final now = ref.watch(clockProvider)().toUtc();
    final total = sessions.fold(Duration.zero, (sum, session) => sum + session.durationAt(now));
    return AppSheet(
      title: l10n.trackedSessions,
      subtitle: sessions.isEmpty ? null : l10n.trackedTimeValue(formatTrackedDuration(total)),
      children: [
        if (sessions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              l10n.noTrackedSessions,
              textAlign: TextAlign.center,
              style: SundialType.body(13, color: context.mc.textTertiary),
            ),
          )
        else
          for (final session in sessions) ...[
            _SessionRow(
              session: session,
              timeZone: timeZone,
              now: now,
              onEdit: () => _edit(context, ref, session),
              onDelete: () => _delete(context, ref, session),
            ),
            const SizedBox(height: 6),
          ],
      ],
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, TimeEntry session) async {
    await showAppSheet<void>(
      context: context,
      builder: (_) => _SessionEditor(entry: entry, session: session),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, TimeEntry session) async {
    final deleted = await ref.read(repositoryProvider).deleteTimeEntry(session.id);
    if (!context.mounted || !deleted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.sessionDeleted)));
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.session,
    required this.timeZone,
    required this.now,
    required this.onEdit,
    required this.onDelete,
  });

  final TimeEntry session;
  final String timeZone;
  final DateTime now;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final start = localDateTimeAt(session.startedAt, timeZone);
    final end = session.endedAt == null ? null : localDateTimeAt(session.endedAt!, timeZone);
    final clock = MaterialLocalizations.of(context);
    final startLabel = clock.formatTimeOfDay(TimeOfDay.fromDateTime(start));
    final endLabel = end == null ? null : clock.formatTimeOfDay(TimeOfDay.fromDateTime(end));
    final duration = formatTrackedDuration(session.durationAt(now));
    final sameDay = end != null && start.year == end.year && start.month == end.month && start.day == end.day;
    final timeLabel = end == null
        ? '$startLabel – ${l10n.sessionRunning}'
        : sameDay
        ? '$startLabel – $endLabel'
        : '${formatShortDate(context, start)} $startLabel – '
              '${formatShortDate(context, end)} $endLabel';
    return Pressable(
      onTap: onEdit,
      semanticLabel: l10n.editSession,
      semanticButton: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(SundialRadii.lg),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            Icon(
              session.isRunning ? Icons.timer : Icons.timer_outlined,
              size: 19,
              color: session.isRunning ? c.success : c.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    timeLabel,
                    style: SundialType.body(13.5, weight: FontWeight.w700, color: c.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      formatShortDate(context, start),
                      if (session.isEdited) l10n.sessionEdited,
                      if (session.note.trim().isNotEmpty) session.note.trim(),
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: SundialType.body(11.5, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              duration,
              style: SundialType.label(
                11.5,
                color: c.textSecondary,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
            IconButton(
              tooltip: l10n.deleteSession,
              onPressed: onDelete,
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.delete_outline, size: 19, color: c.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionEditor extends ConsumerStatefulWidget {
  const _SessionEditor({required this.entry, required this.session});

  final Entry entry;
  final TimeEntry session;

  @override
  ConsumerState<_SessionEditor> createState() => _SessionEditorState();
}

class _SessionEditorState extends ConsumerState<_SessionEditor> {
  late final String _timeZone = ref.read(deviceTimeZoneProvider);
  late LocalDate _startDate;
  late int _startMinute;
  LocalDate? _endDate;
  int? _endMinute;
  late final TextEditingController _note = TextEditingController(text: widget.session.note);
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final start = localDateTimeAt(widget.session.startedAt, _timeZone);
    _startDate = LocalDate(start.year, start.month, start.day);
    _startMinute = start.hour * 60 + start.minute;
    final endedAt = widget.session.endedAt;
    if (endedAt != null) {
      final end = localDateTimeAt(endedAt, _timeZone);
      _endDate = LocalDate(end.year, end.month, end.day);
      _endMinute = end.hour * 60 + end.minute;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String _label(BuildContext context, LocalDate date, int minute) {
    final clock = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay(hour: (minute ~/ 60) % 24, minute: minute % 60));
    return '${formatShortDate(context, date.toDateTime())} · $clock';
  }

  Future<void> _pickStart() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _startDate.toDateTime(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final minute = await showSundialTimePicker(
      context,
      initialMinute: _startMinute,
      title: context.l10n.starts,
    );
    if (minute == null || !mounted) return;
    setState(() {
      _startDate = LocalDate.fromDateTime(date);
      _startMinute = minute;
      _error = null;
    });
  }

  Future<void> _pickEnd() async {
    final endDate = _endDate ?? _startDate;
    final date = await showDatePicker(
      context: context,
      initialDate: endDate.toDateTime(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final minute = await showSundialTimePicker(
      context,
      initialMinute: _endMinute ?? _startMinute,
      title: context.l10n.ends,
    );
    if (minute == null || !mounted) return;
    setState(() {
      _endDate = LocalDate.fromDateTime(date);
      _endMinute = minute;
      _error = null;
    });
  }

  String _message(BuildContext context, TimeSessionProblem problem) => switch (problem) {
    TimeSessionProblem.range => context.l10n.sessionEndBeforeStart,
    TimeSessionProblem.startedInFuture => context.l10n.sessionStartInFuture,
    TimeSessionProblem.endedInFuture => context.l10n.sessionEndInFuture,
  };

  Future<void> _save() async {
    final now = ref.read(clockProvider)().toUtc();
    final startedAt = instantAt(_startDate, _startMinute, _timeZone).toUtc();
    final endedAt = _endDate == null || _endMinute == null
        ? null
        : instantAt(_endDate!, _endMinute!, _timeZone).toUtc();
    final problem = validateTimeSession(startedAt: startedAt, endedAt: endedAt, now: now);
    if (problem != null) {
      setState(() => _error = _message(context, problem));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(repositoryProvider)
          .updateTimeEntry(
            widget.session.id,
            startedAt: startedAt,
            endedAt: endedAt,
            note: _note.text.trim(),
          );
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = context.l10n.sessionSaveFailed;
        });
      }
    }
  }

  Future<void> _delete() async {
    setState(() => _saving = true);
    try {
      await ref.read(repositoryProvider).deleteTimeEntry(widget.session.id);
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = context.l10n.sessionSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    return AppSheet(
      title: l10n.editSession,
      subtitle: widget.entry.title,
      children: [
        SundialSelectField(
          label: l10n.starts,
          valueLabel: _label(context, _startDate, _startMinute),
          leading: const Icon(Icons.event_outlined),
          enabled: !_saving,
          onTap: _pickStart,
        ),
        const SizedBox(height: 12),
        if (_endDate != null && _endMinute != null)
          SundialSelectField(
            label: l10n.ends,
            valueLabel: _label(context, _endDate!, _endMinute!),
            leading: const Icon(Icons.event_available_outlined),
            enabled: !_saving,
            onTap: _pickEnd,
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: BorderRadius.circular(SundialRadii.md),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(Icons.timer_outlined, size: 19, color: c.success),
                const SizedBox(width: 10),
                Text(l10n.sessionRunning, style: SundialType.body(13.5, color: c.textSecondary)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          enabled: !_saving,
          maxLength: 10000,
          maxLines: 3,
          decoration: InputDecoration(labelText: l10n.note),
        ),
        if (_error != null) ...[
          const SizedBox(height: 4),
          Text(_error!, style: SundialType.body(12.5, color: c.danger)),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            TextButton.icon(
              onPressed: _saving ? null : _delete,
              icon: const Icon(Icons.delete_outline, size: 19),
              label: Text(l10n.deleteSession),
            ),
            const Spacer(),
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: Text(l10n.cancel),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
          ],
        ),
      ],
    );
  }
}
