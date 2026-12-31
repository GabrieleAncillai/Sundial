import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/icons/aero_glyph.dart';
import '../../../core/icons/sundial_icons.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../screens/entry_editor.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../../theme/sundial_style.dart';
import '../../entries/widgets/task_card.dart';
import '../../home_inventory/pages/home_inventory_page.dart';
import '../../home_inventory/pages/maintenance_page.dart';
import '../../home_inventory/pages/shopping_list_page.dart';
import '../widgets/context_editor.dart';
import '../widgets/habit_widgets.dart';
import '../widgets/project_editor.dart';
import '../widgets/space_controls.dart';
import 'context_detail_page.dart';

class SpaceOverviewPage extends ConsumerStatefulWidget {
  const SpaceOverviewPage({super.key, required this.spaceId});

  final String spaceId;

  @override
  ConsumerState<SpaceOverviewPage> createState() => _SpaceOverviewPageState();
}

class _SpaceOverviewPageState extends ConsumerState<SpaceOverviewPage> {
  String? _selectedProjectId;

  @override
  Widget build(BuildContext context) {
    final spaceId = widget.spaceId;
    final l10n = context.l10n;
    final c = context.mc;
    final style = context.style;
    final timeZone = ref.watch(deviceTimeZoneProvider);
    final today = localDateAt(ref.watch(nowProvider), timeZone);
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final space = spaces.where((item) => item.id == spaceId).firstOrNull ?? fallbackSpaces.first;
    final contexts = ref.watch(contextsProvider(spaceId)).value ?? const <PlannerContext>[];
    final projects = ref.watch(projectsProvider(spaceId)).value ?? const <Project>[];
    final habits = ref.watch(habitsProvider(spaceId)).value ?? const <Habit>[];
    final tasks = (ref.watch(openEntriesProvider(today)).value ?? const <Entry>[])
        .where((entry) => entry.spaceId == spaceId)
        .toList();
    final activeProject = _selectedProjectId == null
        ? null
        : projects.where((project) => project.id == _selectedProjectId).firstOrNull;
    final visibleTasks = activeProject == null
        ? tasks
        : tasks.where((task) => task.projectId == activeProject.id).toList();
    final isPersonal = spaceId == 'personal';
    final isWork = spaceId == 'work';
    final title = isWork
        ? l10n.jobs
        : isPersonal
        ? l10n.peopleAndGroups
        : l10n.homes;
    final subtitle = isWork
        ? l10n.jobSummary
        : isPersonal
        ? l10n.personalSummary
        : l10n.homeSummary;
    final addTitle = isWork
        ? l10n.newJob
        : isPersonal
        ? l10n.newPerson
        : l10n.newHome;
    final recommended = isWork
        ? SundialIcons.workRecommended
        : isPersonal
        ? SundialIcons.personalRecommended
        : SundialIcons.homeRecommended;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        14 + MediaQuery.paddingOf(context).top,
        20,
        28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: style.hasSurfaceGradient ? null : Color(space.colorValue).withValues(alpha: 0.14),
                gradient: style.hasSurfaceGradient
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(space.colorValue).withValues(alpha: 0.30),
                          Color(space.colorValue).withValues(alpha: 0.08),
                        ],
                      )
                    : null,
                borderRadius: BorderRadius.circular(SundialRadii.md),
                border: style.hasSurfaceGradient
                    ? Border.all(color: Color(space.colorValue).withValues(alpha: 0.34))
                    : null,
                boxShadow: style.hasSurfaceGradient ? style.cardShadows : null,
              ),
              child: AeroGlyph(
                icon: isWork
                    ? Icons.work_outline
                    : isPersonal
                    ? Icons.people_outline
                    : Icons.home_outlined,
                size: 24,
                color: Color(space.colorValue),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: SundialType.headline(26, color: c.text)),
                  Text(subtitle, style: SundialType.body(12.5, color: c.textSecondary)),
                ],
              ),
            ),
            GlassIconButton(
              icon: Icons.add,
              tooltip: addTitle,
              onTap: () => showContextEditor(
                context,
                spaceId: spaceId,
                title: addTitle,
                recommendedIcons: recommended,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _CountPill(icon: Icons.widgets_outlined, label: l10n.taskCount(tasks.length)),
            _CountPill(icon: Icons.folder_outlined, label: l10n.projectCount(projects.length)),
            if (isPersonal) _CountPill(icon: Icons.repeat, label: l10n.habitCount(habits.length)),
          ],
        ),
        const SizedBox(height: 18),
        if (contexts.isEmpty)
          SoftCard(
            padding: EdgeInsets.zero,
            child: AppEmptyState(
              icon: isWork
                  ? Icons.work_outline
                  : isPersonal
                  ? Icons.people_outline
                  : Icons.home_outlined,
              title: isWork
                  ? l10n.noJobs
                  : isPersonal
                  ? l10n.noPeople
                  : l10n.noHomes,
              message: isWork
                  ? l10n.noJobsHint
                  : isPersonal
                  ? l10n.noPeopleHint
                  : l10n.noHomesHint,
              action: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        showEntryEditor(context, initialDate: today, initialSpaceId: spaceId, spaces: spaces),
                    icon: const Icon(Icons.add_task, size: 18),
                    label: Text(l10n.addTask),
                  ),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: () => showContextEditor(
                      context,
                      spaceId: spaceId,
                      title: addTitle,
                      recommendedIcons: recommended,
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(l10n.addFirstContext),
                  ),
                ],
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 980
                  ? 3
                  : constraints.maxWidth >= 620
                  ? 2
                  : 1;
              final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final item in contexts)
                    SizedBox(
                      width: width,
                      child: _ContextCard(
                        item: item,
                        taskCount: tasks.where((task) => task.contextId == item.id).length,
                        projectCount: projects.where((project) => project.contextId == item.id).length,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ContextDetailPage(spaceId: spaceId, contextId: item.id),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(child: SectionLabel(l10n.projectsSection)),
            TextButton.icon(
              onPressed: () => showProjectEditor(
                context,
                spaceId: spaceId,
                title: l10n.newProject,
                contexts: contexts,
                recommendedIcons: recommended,
              ),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.addProject),
            ),
          ],
        ),
        if (projects.isEmpty)
          Text(l10n.noProjectsHint, style: SundialType.body(12, color: c.textTertiary))
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final project in projects)
                _ProjectChip(
                  project: project,
                  selected: activeProject?.id == project.id,
                  onTap: () => setState(() {
                    _selectedProjectId = _selectedProjectId == project.id ? null : project.id;
                  }),
                  onLongPress: () => showProjectEditor(
                    context,
                    spaceId: spaceId,
                    title: l10n.editProject,
                    project: project,
                    contexts: contexts,
                    recommendedIcons: recommended,
                  ),
                ),
            ],
          ),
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
            for (final task in activeProject == null ? visibleTasks.take(6) : visibleTasks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TaskCard(entry: task, compact: true),
              ),
        ],
        if (isPersonal) ...[
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: SectionLabel(l10n.habitsSection)),
              TextButton.icon(
                onPressed: () => showHabitEditor(context, recommendedIcons: recommended),
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.addHabit),
              ),
            ],
          ),
          if (habits.isEmpty)
            Text(l10n.noHabitsHint, style: SundialType.body(12, color: c.textTertiary))
          else
            for (final habit in habits)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HabitCard(
                  habit: habit,
                  recommendedIcons: recommended,
                  onEdit: () => showHabitEditor(
                    context,
                    habit: habit,
                    contextId: habit.contextId,
                    recommendedIcons: recommended,
                  ),
                ),
              ),
        ],
        if (!isWork && !isPersonal) ...[
          const SizedBox(height: 22),
          SectionLabel(l10n.householdSection),
          const SizedBox(height: 8),
          _QuickLink(
            icon: Icons.inventory_2_outlined,
            title: l10n.homeInventory,
            subtitle: l10n.homeInventorySubtitle,
            onTap: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => const HomeInventoryPage())),
          ),
          const SizedBox(height: 8),
          _QuickLink(
            icon: Icons.shopping_cart_outlined,
            title: l10n.shoppingList,
            subtitle: l10n.shoppingListSubtitle,
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ShoppingListPage())),
          ),
          const SizedBox(height: 8),
          _QuickLink(
            icon: Icons.build_outlined,
            title: l10n.gadgetsSection,
            subtitle: l10n.maintenanceSubtitle,
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MaintenancePage())),
          ),
        ],
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: style.hasSurfaceGradient ? null : c.surface,
        gradient: style.hasSurfaceGradient ? style.fieldGradient : null,
        borderRadius: BorderRadius.circular(SundialRadii.pill),
        border: Border.all(color: style.hasSurfaceGradient ? style.rim : c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c.textSecondary),
          const SizedBox(width: 6),
          Text(label, style: SundialType.label(10.5, color: c.textSecondary)),
        ],
      ),
    );
  }
}

class _ContextCard extends StatelessWidget {
  const _ContextCard({
    required this.item,
    required this.taskCount,
    required this.projectCount,
    required this.onTap,
  });

  final PlannerContext item;
  final int taskCount;
  final int projectCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final accent = Color(item.colorValue);
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: style.hasSurfaceGradient ? 0.20 : 0.13),
              style.hasSurfaceGradient ? style.colors.surface : c.surface,
            ],
          ),
          borderRadius: BorderRadius.circular(SundialRadii.lg),
          border: Border.all(color: accent.withValues(alpha: style.hasSurfaceGradient ? 0.36 : 0.28)),
          boxShadow: style.hasSurfaceGradient ? style.cardShadows : null,
        ),
        foregroundDecoration: style.hasSurfaceGradient && style.gloss
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(SundialRadii.lg),
                gradient: style.glossGradient,
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ContextAvatar(
                  icon: item.icon,
                  colorValue: item.colorValue,
                  imagePath: item.imagePath,
                  size: 48,
                ),
                const Spacer(),
                Icon(Icons.chevron_right, size: 20, color: accent),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SundialType.title(16, color: c.text),
            ),
            if (item.description.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                item.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: SundialType.body(11.5, color: c.textSecondary),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              '${context.l10n.taskCount(taskCount)} · ${context.l10n.projectCount(projectCount)}',
              style: SundialType.label(9.5, color: c.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectChip extends StatelessWidget {
  const _ProjectChip({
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
        child: SoftCard(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          radius: SundialRadii.md,
          color: selected ? accent.withValues(alpha: 0.16) : null,
          borderColor: selected ? accent.withValues(alpha: 0.55) : null,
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
              Text(
                project.name,
                style: SundialType.body(12.5, weight: FontWeight.w700, color: c.text),
              ),
              if (selected) ...[
                const SizedBox(width: 6),
                Icon(Icons.check_circle_rounded, size: 16, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickLink extends StatelessWidget {
  const _QuickLink({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    return Pressable(
      onTap: onTap,
      child: SoftCard(
        padding: const EdgeInsets.all(12),
        radius: SundialRadii.md,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: style.hasSurfaceGradient ? null : c.accentSoft,
                gradient: style.hasSurfaceGradient
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color.lerp(Colors.white, c.accentSoft, 0.22)!, c.accentSoft],
                      )
                    : null,
                borderRadius: BorderRadius.circular(SundialRadii.sm),
                border: style.hasSurfaceGradient ? Border.all(color: style.rim) : null,
              ),
              child: AeroGlyph(icon: icon, size: 19, color: c.accent),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: SundialType.body(13, weight: FontWeight.w700, color: c.text),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SundialType.body(10.5, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}
