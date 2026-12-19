import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_typography.dart';
import '../report_filter.dart';

/// Opens the report filter sheet. Returns null when the user dismisses it.
Future<ReportFilter?> showReportFilterSheet(
  BuildContext context, {
  required ReportFilter filter,
  required List<Space> spaces,
  required List<PlannerContext> contexts,
  required List<Project> projects,
}) {
  return showAppSheet<ReportFilter>(
    context: context,
    builder: (_) => AppSheet(
      title: context.l10n.reportFilters,
      subtitle: context.l10n.reportFiltersSubtitle,
      children: [_ReportFilterSheet(initial: filter, spaces: spaces, contexts: contexts, projects: projects)],
    ),
  );
}

class _ReportFilterSheet extends StatefulWidget {
  const _ReportFilterSheet({
    required this.initial,
    required this.spaces,
    required this.contexts,
    required this.projects,
  });

  final ReportFilter initial;
  final List<Space> spaces;
  final List<PlannerContext> contexts;
  final List<Project> projects;

  @override
  State<_ReportFilterSheet> createState() => _ReportFilterSheetState();
}

class _ReportFilterSheetState extends State<_ReportFilterSheet> {
  late ReportFilter _draft = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final jobs = widget.contexts.where((item) => item.spaceId == 'work').toList();
    final people = widget.contexts.where((item) => item.spaceId == 'personal').toList();
    final homes = widget.contexts.where((item) => item.spaceId == 'home').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.spaces.isNotEmpty) ...[
          SectionLabel(l10n.filterSpaces),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final space in widget.spaces)
                _FilterChoice(
                  label: space.name,
                  selected: _draft.spaceIds.contains(space.id),
                  color: Color(space.colorValue),
                  onToggle: () => setState(() => _draft = _draft.toggleSpace(space.id)),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        if (jobs.isNotEmpty) ...[
          SectionLabel(l10n.filterJobs),
          const SizedBox(height: 6),
          _ContextChoices(
            contexts: jobs,
            selectedIds: _draft.contextIds,
            onToggle: (id) => setState(() => _draft = _draft.toggleContext(id)),
          ),
          const SizedBox(height: 14),
        ],
        if (people.isNotEmpty) ...[
          SectionLabel(l10n.filterPeople),
          const SizedBox(height: 6),
          _ContextChoices(
            contexts: people,
            selectedIds: _draft.contextIds,
            onToggle: (id) => setState(() => _draft = _draft.toggleContext(id)),
          ),
          const SizedBox(height: 14),
        ],
        if (homes.isNotEmpty) ...[
          SectionLabel(l10n.filterHome),
          const SizedBox(height: 6),
          _ContextChoices(
            contexts: homes,
            selectedIds: _draft.contextIds,
            onToggle: (id) => setState(() => _draft = _draft.toggleContext(id)),
          ),
          const SizedBox(height: 14),
        ],
        if (widget.projects.isNotEmpty) ...[
          SectionLabel(l10n.filterProjects),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final project in widget.projects)
                _FilterChoice(
                  label: project.name,
                  selected: _draft.projectIds.contains(project.id),
                  color: Color(project.colorValue),
                  onToggle: () => setState(() => _draft = _draft.toggleProject(project.id)),
                ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        Row(
          children: [
            TextButton(
              onPressed: _draft.isEmpty ? null : () => setState(() => _draft = const ReportFilter()),
              child: Text(l10n.filterClearAll),
            ),
            const Spacer(),
            FilledButton(onPressed: () => Navigator.of(context).pop(_draft), child: Text(l10n.filterApply)),
          ],
        ),
      ],
    );
  }
}

class _ContextChoices extends StatelessWidget {
  const _ContextChoices({required this.contexts, required this.selectedIds, required this.onToggle});

  final List<PlannerContext> contexts;
  final Set<String> selectedIds;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final item in contexts)
          _FilterChoice(
            label: item.name,
            selected: selectedIds.contains(item.id),
            color: Color(item.colorValue),
            onToggle: () => onToggle(item.id),
          ),
      ],
    );
  }
}

class _FilterChoice extends StatelessWidget {
  const _FilterChoice({
    required this.label,
    required this.selected,
    required this.color,
    required this.onToggle,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      avatar: Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      onSelected: (_) => onToggle(),
      labelStyle: SundialType.body(12.5, color: selected ? c.text : c.textSecondary),
    );
  }
}
