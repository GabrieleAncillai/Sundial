import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/icons/sundial_icons.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../screens/entry_editor.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../entries/widgets/task_card.dart';
import '../../home_inventory/pages/home_inventory_page.dart';
import '../../home_inventory/pages/maintenance_page.dart';
import '../../home_inventory/pages/shopping_list_page.dart';
import '../../shifts/pages/shift_pattern_editor_page.dart';
import '../widgets/context_editor.dart';
import '../widgets/habit_widgets.dart';
import '../widgets/project_editor.dart';
import '../widgets/space_controls.dart';

class ContextDetailPage extends ConsumerStatefulWidget {
  const ContextDetailPage({super.key, required this.spaceId, required this.contextId});

  final String spaceId;
  final String contextId;

  @override
  ConsumerState<ContextDetailPage> createState() => _ContextDetailPageState();
}

class _ContextDetailPageState extends ConsumerState<ContextDetailPage> {
  String? _selectedProjectId;

  void _toggleProject(String id) {
    setState(() => _selectedProjectId = _selectedProjectId == id ? null : id);
  }

  @override
  Widget build(BuildContext context) {
    final spaceId = widget.spaceId;
    final contextId = widget.contextId;
    final l10n = context.l10n;
    final c = context.mc;
    final timeZone = ref.watch(deviceTimeZoneProvider);
    final today = localDateAt(ref.watch(nowProvider), timeZone);
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final space = spaces.where((item) => item.id == spaceId).firstOrNull ?? fallbackSpaces.first;
    final contexts = ref.watch(contextsProvider(spaceId)).value ?? const <PlannerContext>[];
    final item = contexts.where((candidate) => candidate.id == contextId).firstOrNull;
    if (item == null) {
      return SundialPage(title: l10n.context, child: const SizedBox.shrink());
    }

    final projects = ref.watch(contextProjectsProvider(contextId)).value ?? const <Project>[];
    final tasks = (ref.watch(openEntriesProvider(today)).value ?? const <Entry>[])
        .where((entry) => entry.spaceId == spaceId && entry.contextId == contextId)
        .toList();
    final activeProject = _selectedProjectId == null
        ? null
        : projects.where((project) => project.id == _selectedProjectId).firstOrNull;
    final visibleTasks = activeProject == null
        ? tasks
        : tasks.where((task) => task.projectId == activeProject.id).toList();
    final isWork = spaceId == 'work';
    final isPersonal = spaceId == 'personal';
    final recommended = isWork
        ? SundialIcons.workRecommended
        : isPersonal
        ? SundialIcons.personalRecommended
        : SundialIcons.homeRecommended;
    final accents = Color(item.colorValue);

    return SundialPage(
      title: item.name,
      subtitle: space.name,
      actions: [
        GlassIconButton(
          icon: Icons.edit_outlined,
          tooltip: isWork
              ? l10n.editJob
              : isPersonal
              ? l10n.editPerson
              : l10n.editHome,
          onTap: () => showContextEditor(
            context,
            spaceId: spaceId,
            existing: item,
            title: isWork
                ? l10n.editJob
                : isPersonal
                ? l10n.editPerson
                : l10n.editHome,
            recommendedIcons: recommended,
          ),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          Row(
            children: [
              ContextAvatar(
                icon: item.icon,
                colorValue: item.colorValue,
                imagePath: item.imagePath,
                size: 72,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.description.isNotEmpty)
                      Text(item.description, style: SundialType.body(13, color: c.textSecondary)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _Pill(text: l10n.taskCount(tasks.length), color: accents),
                        _Pill(text: l10n.projectCount(projects.length), color: accents),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: () => showEntryEditor(
              context,
              initialDate: today,
              initialSpaceId: spaceId,
              initialUnitId: contextId,
              spaces: spaces,
            ),
            icon: const Icon(Icons.add_task, size: 18),
            label: Text(l10n.addTaskFor(item.name)),
          ),
          if (isWork) ...[
            const SizedBox(height: 22),
            SectionLabel(l10n.shifts),
            const SizedBox(height: 8),
            _ShiftsSection(contextId: contextId),
            const SizedBox(height: 22),
            _ProjectsBlock(
              spaceId: spaceId,
              contexts: contexts,
              contextId: contextId,
              recommendedIcons: recommended,
              selectedProjectId: activeProject?.id,
              onToggleProject: _toggleProject,
            ),
          ],
          if (!isWork && !isPersonal) ...[
            const SizedBox(height: 22),
            SectionLabel(l10n.householdSection),
            const SizedBox(height: 8),
            _LinkRow(
              icon: Icons.inventory_2_outlined,
              title: l10n.homeInventory,
              subtitle: l10n.homeInventorySubtitle,
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => HomeInventoryPage(contextId: contextId))),
            ),
            const SizedBox(height: 8),
            _LinkRow(
              icon: Icons.shopping_cart_outlined,
              title: l10n.shoppingList,
              subtitle: l10n.shoppingListSubtitle,
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => ShoppingListPage(contextId: contextId))),
            ),
            const SizedBox(height: 8),
            _LinkRow(
              icon: Icons.build_outlined,
              title: l10n.gadgetsSection,
              subtitle: l10n.maintenanceSubtitle,
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => MaintenancePage(contextId: contextId))),
            ),
            const SizedBox(height: 22),
            _ProjectsBlock(
              spaceId: spaceId,
              contexts: contexts,
              contextId: contextId,
              recommendedIcons: recommended,
              selectedProjectId: activeProject?.id,
              onToggleProject: _toggleProject,
            ),
          ],
          if (isPersonal) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(child: SectionLabel(l10n.habitsSection)),
                TextButton.icon(
                  onPressed: () =>
                      showHabitEditor(context, contextId: contextId, recommendedIcons: recommended),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l10n.addHabit),
                ),
              ],
            ),
            _HabitsSection(contextId: contextId, recommendedIcons: recommended),
            const SizedBox(height: 22),
            _ProjectsBlock(
              spaceId: spaceId,
              contexts: contexts,
              contextId: contextId,
              recommendedIcons: recommended,
              selectedProjectId: activeProject?.id,
              onToggleProject: _toggleProject,
            ),
          ],
          if (tasks.isNotEmpty || activeProject != null) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(child: SectionLabel(activeProject?.name ?? l10n.openTasks)),
                if (activeProject != null)
                  TextButton(
                    onPressed: () => setState(() => _selectedProjectId = null),
                    child: Text(l10n.clearFilters),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (visibleTasks.isEmpty)
              Text(l10n.noTasks, style: SundialType.body(12, color: c.textTertiary))
            else
              for (final task in visibleTasks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TaskCard(entry: task),
                ),
          ],
        ],
      ),
    );
  }
}

class _ShiftsSection extends ConsumerWidget {
  const _ShiftsSection({required this.contextId});

  final String contextId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final patterns = (ref.watch(shiftPatternsProvider).value ?? const <ShiftPattern>[])
        .where((pattern) => pattern.contextId == contextId)
        .toList();
    final c = context.mc;
    if (patterns.isEmpty) {
      return _LinkRow(
        icon: Icons.schedule,
        title: l10n.newShiftPattern,
        subtitle: l10n.shiftPatternsSubtitle,
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => ShiftPatternEditorPage(contextId: contextId))),
      );
    }
    return Column(
      children: [
        for (final pattern in patterns)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _LinkRow(
              icon: Icons.schedule,
              title: pattern.name,
              subtitle: '${l10n.cycleLengthValue(pattern.cycleDays)} · ${pattern.timeZone}',
              color: c.work,
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => ShiftPatternEditorPage(pattern: pattern))),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => ShiftPatternEditorPage(contextId: contextId))),
            icon: const Icon(Icons.add, size: 18),
            label: Text(l10n.newShiftPattern),
          ),
        ),
      ],
    );
  }
}

class _ProjectsBlock extends StatelessWidget {
  const _ProjectsBlock({
    required this.spaceId,
    required this.contexts,
    required this.contextId,
    required this.recommendedIcons,
    required this.selectedProjectId,
    required this.onToggleProject,
  });

  final String spaceId;
  final List<PlannerContext> contexts;
  final String contextId;
  final List<String> recommendedIcons;
  final String? selectedProjectId;
  final ValueChanged<String> onToggleProject;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: SectionLabel(l10n.projectsSection)),
            TextButton.icon(
              onPressed: () => showProjectEditor(
                context,
                spaceId: spaceId,
                title: l10n.newProject,
                contextId: contextId,
                contexts: contexts,
                recommendedIcons: recommendedIcons,
              ),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.addProject),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _ProjectsSection(
          spaceId: spaceId,
          contextIds: contexts,
          projectContextId: contextId,
          selectedProjectId: selectedProjectId,
          onToggleProject: onToggleProject,
        ),
      ],
    );
  }
}

class _ProjectsSection extends ConsumerWidget {
  const _ProjectsSection({
    required this.spaceId,
    required this.contextIds,
    required this.projectContextId,
    required this.selectedProjectId,
    required this.onToggleProject,
  });

  final String spaceId;
  final List<PlannerContext> contextIds;
  final String projectContextId;
  final String? selectedProjectId;
  final ValueChanged<String> onToggleProject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final projects = ref.watch(contextProjectsProvider(projectContextId)).value ?? const <Project>[];
    if (projects.isEmpty) {
      return Text(l10n.noProjectsHint, style: SundialType.body(12, color: context.mc.textTertiary));
    }
    final isWork = spaceId == 'work';
    final isPersonal = spaceId == 'personal';
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final project in projects)
          _ProjectFilterChip(
            project: project,
            selected: selectedProjectId == project.id,
            onTap: () => onToggleProject(project.id),
            onLongPress: () => showProjectEditor(
              context,
              spaceId: spaceId,
              title: l10n.editProject,
              project: project,
              contexts: contextIds,
              recommendedIcons: isWork
                  ? SundialIcons.workRecommended
                  : isPersonal
                  ? SundialIcons.personalRecommended
                  : SundialIcons.homeRecommended,
            ),
          ),
      ],
    );
  }
}

class _ProjectFilterChip extends StatelessWidget {
  const _ProjectFilterChip({
    required this.project,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final Project project;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final accent = Color(project.colorValue);
    return Tooltip(
      message: context.l10n.projectChipHint,
      child: Pressable(
        key: ValueKey('project-chip-${project.id}'),
        onTap: onTap,
        onLongPress: onLongPress,
        semanticButton: true,
        semanticSelected: selected,
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 8, 13, 8),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.16) : c.surface,
            borderRadius: BorderRadius.circular(SundialRadii.md),
            border: Border.all(color: selected ? accent.withValues(alpha: 0.55) : c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ContextAvatar(
                icon: project.icon,
                colorValue: project.colorValue,
                imagePath: project.imagePath,
                size: 30,
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.name,
                    style: SundialType.body(12.5, weight: FontWeight.w700, color: c.text),
                  ),
                  if (project.description.isNotEmpty)
                    Text(
                      project.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SundialType.body(10.5, color: c.textTertiary),
                    ),
                ],
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_circle_rounded, size: 16, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HabitsSection extends ConsumerWidget {
  const _HabitsSection({required this.contextId, required this.recommendedIcons});

  final String contextId;
  final List<String> recommendedIcons;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habits = (ref.watch(habitsProvider('personal')).value ?? const <Habit>[])
        .where((habit) => habit.contextId == contextId)
        .toList();
    if (habits.isEmpty) {
      return Text(context.l10n.noTasksHint, style: SundialType.body(12, color: context.mc.textTertiary));
    }
    return Column(
      children: [
        for (final habit in habits)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: HabitCard(
              habit: habit,
              recommendedIcons: recommendedIcons,
              onEdit: () => showHabitEditor(
                context,
                habit: habit,
                contextId: habit.contextId,
                recommendedIcons: recommendedIcons,
              ),
            ),
          ),
      ],
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(SundialRadii.md),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: (color ?? c.accent).withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(SundialRadii.sm),
              ),
              child: Icon(icon, size: 20, color: color ?? c.accent),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: SundialType.body(13.5, weight: FontWeight.w700, color: c.text),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SundialType.body(11, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 19, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(SundialRadii.pill),
      ),
      child: Text(text, style: SundialType.label(10.5, color: color)),
    );
  }
}
