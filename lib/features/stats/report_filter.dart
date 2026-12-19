import 'package:sundial_core/sundial_core.dart';

/// The immutable scope of a statistics view or exported report.
///
/// An empty set means "no restriction" for that dimension. Selections inside
/// one dimension are OR-ed together; dimensions combine with AND, so picking
/// Work + Sofka + BDA reports only entries that satisfy all three.
class ReportFilter {
  const ReportFilter({
    this.spaceIds = const <String>{},
    this.contextIds = const <String>{},
    this.projectIds = const <String>{},
  });

  final Set<String> spaceIds;
  final Set<String> contextIds;
  final Set<String> projectIds;

  bool get isEmpty => spaceIds.isEmpty && contextIds.isEmpty && projectIds.isEmpty;

  int get activeCount => spaceIds.length + contextIds.length + projectIds.length;

  bool matchesEntry(Entry entry, Map<String, Project> projectsById) {
    if (spaceIds.isNotEmpty && !spaceIds.contains(entry.spaceId)) return false;
    if (contextIds.isNotEmpty) {
      final projectContextId = entry.projectId == null ? null : projectsById[entry.projectId]?.contextId;
      final matchesContext =
          (entry.contextId != null && contextIds.contains(entry.contextId)) ||
          (projectContextId != null && contextIds.contains(projectContextId));
      if (!matchesContext) return false;
    }
    if (projectIds.isNotEmpty && (entry.projectId == null || !projectIds.contains(entry.projectId))) {
      return false;
    }
    return true;
  }

  bool matchesShift(ShiftPattern pattern) {
    if (spaceIds.isNotEmpty && !spaceIds.contains(pattern.spaceId)) return false;
    if (contextIds.isNotEmpty && (pattern.contextId == null || !contextIds.contains(pattern.contextId))) {
      return false;
    }
    if (projectIds.isNotEmpty) return false;
    return true;
  }

  bool matchesHabit(Habit habit) {
    if (spaceIds.isNotEmpty && !spaceIds.contains(habit.spaceId)) return false;
    if (contextIds.isNotEmpty && (habit.contextId == null || !contextIds.contains(habit.contextId))) {
      return false;
    }
    if (projectIds.isNotEmpty) return false;
    return true;
  }

  ReportFilter toggleSpace(String id) => _copyWith(spaceIds: _toggled(spaceIds, id));

  ReportFilter toggleContext(String id) => _copyWith(contextIds: _toggled(contextIds, id));

  ReportFilter toggleProject(String id) => _copyWith(projectIds: _toggled(projectIds, id));

  static Set<String> _toggled(Set<String> source, String id) {
    final next = source.toSet();
    if (!next.add(id)) next.remove(id);
    return Set.unmodifiable(next);
  }

  ReportFilter _copyWith({Set<String>? spaceIds, Set<String>? contextIds, Set<String>? projectIds}) {
    return ReportFilter(
      spaceIds: spaceIds ?? this.spaceIds,
      contextIds: contextIds ?? this.contextIds,
      projectIds: projectIds ?? this.projectIds,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ReportFilter &&
        _sameSet(spaceIds, other.spaceIds) &&
        _sameSet(contextIds, other.contextIds) &&
        _sameSet(projectIds, other.projectIds);
  }

  @override
  int get hashCode => Object.hash(_setHash(spaceIds), _setHash(contextIds), _setHash(projectIds));

  static bool _sameSet(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

  static int _setHash(Set<String> values) {
    final sorted = values.toList()..sort();
    return Object.hashAll(sorted);
  }

  @override
  String toString() => 'ReportFilter(spaces: $spaceIds, contexts: $contextIds, projects: $projectIds)';
}
