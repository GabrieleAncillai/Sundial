import 'package:sundial_core/sundial_core.dart';

import '../../models/journal_entry.dart';

/// One tag's journal footprint.
class JournalTagStat {
  const JournalTagStat({required this.tagId, required this.count, required this.photoEntries});

  final String tagId;
  final int count;

  /// Memories with at least one photo, so the insights can show which topics
  /// are captured visually.
  final int photoEntries;
}

/// Aggregated journal patterns for a range.
///
/// This is deliberately independent of Flutter and of the database so the
/// screen and the MCP summary use exactly the same arithmetic.
class JournalStats {
  const JournalStats({
    required this.entryCount,
    required this.activeDays,
    required this.photoCount,
    required this.weekdayCounts,
    required this.monthCounts,
    required this.tags,
    this.firstDate,
    this.lastDate,
  });

  final int entryCount;
  final int activeDays;

  /// Total photos attached across the range, not the number of memories with
  /// photos.
  final int photoCount;

  /// Monday-first counts, index 0 = Monday … index 6 = Sunday.
  final List<int> weekdayCounts;

  /// January-first counts, index 0 = January.
  final List<int> monthCounts;

  /// Tags sorted by frequency, then by id for a stable result.
  final List<JournalTagStat> tags;

  final LocalDate? firstDate;
  final LocalDate? lastDate;
}

JournalStats computeJournalStats(Iterable<JournalEntry> source) {
  final entries = [
    for (final entry in source)
      if (entry.deletedAt == null) entry,
  ];
  final days = <int>{};
  final weekdays = List<int>.filled(7, 0);
  final months = List<int>.filled(12, 0);
  final tagCounts = <String, int>{};
  final tagPhotos = <String, int>{};
  var photoCount = 0;
  LocalDate? firstDate;
  LocalDate? lastDate;

  for (final entry in entries) {
    days.add(entry.date.key);
    weekdays[entry.date.weekday - 1]++;
    months[entry.date.month - 1]++;
    photoCount += entry.imagePaths.length;
    if (firstDate == null || entry.date.isBefore(firstDate)) firstDate = entry.date;
    if (lastDate == null || entry.date.isAfter(lastDate)) lastDate = entry.date;

    for (final tagId in entry.tagIds) {
      tagCounts[tagId] = (tagCounts[tagId] ?? 0) + 1;
      if (entry.imagePaths.isEmpty) continue;
      tagPhotos[tagId] = (tagPhotos[tagId] ?? 0) + 1;
    }
  }

  final tags =
      [
        for (final tagId in tagCounts.keys)
          JournalTagStat(tagId: tagId, count: tagCounts[tagId]!, photoEntries: tagPhotos[tagId] ?? 0),
      ]..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : a.tagId.compareTo(b.tagId);
      });

  return JournalStats(
    entryCount: entries.length,
    activeDays: days.length,
    photoCount: photoCount,
    weekdayCounts: weekdays,
    monthCounts: months,
    tags: tags,
    firstDate: firstDate,
    lastDate: lastDate,
  );
}
