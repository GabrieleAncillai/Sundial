import 'package:sundial_core/sundial_core.dart';

/// One dated memory: a free-form note, optionally tagged and with photos.
///
/// Journal dates are [LocalDate] values, not instants. “Today I shaved” is a
/// day-level fact; it must not move when the device travels. [createdAt] keeps
/// the capture instant for ordering entries within a day.
class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.date,
    required this.text,
    this.tagIds = const <String>{},
    this.imagePaths = const <String>[],
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  static const _unset = Object();

  final String id;

  /// The day the memory belongs to.
  final LocalDate date;

  /// The memory itself. One field with as many lines as the thought needs.
  final String text;

  /// Tags let the same memory participate in topic counts and filters.
  final Set<String> tagIds;

  /// Photos attached to the memory, in display order.
  ///
  /// Paths are device-local copies inside the app's media folder. They stay
  /// out of the sync protocol on purpose: the media endpoint only carries
  /// small PNG stickers, while a memory photo is a full-size camera image.
  final List<String> imagePaths;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  JournalEntry copyWith({
    String? id,
    LocalDate? date,
    String? text,
    Set<String>? tagIds,
    List<String>? imagePaths,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = _unset,
  }) => JournalEntry(
    id: id ?? this.id,
    date: date ?? this.date,
    text: text ?? this.text,
    tagIds: tagIds ?? this.tagIds,
    imagePaths: imagePaths ?? this.imagePaths,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: identical(deletedAt, _unset) ? this.deletedAt : deletedAt as DateTime?,
  );
}
