import 'package:sundial_core/sundial_core.dart';

/// One dated memory: a short thing that happened, optionally tagged, placed
/// and associated with an amount.
///
/// Journal dates are [LocalDate] values, not instants. “Today I shaved” is a
/// day-level fact; it must not move when the device travels. [createdAt] keeps
/// the capture instant for ordering entries within a day.
class JournalEntry {
  const JournalEntry({
    required this.id,
    this.spaceId,
    required this.date,
    required this.title,
    this.body = '',
    this.place = '',
    this.amount,
    this.currency = '',
    this.tagIds = const <String>{},
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  static const _unset = Object();

  final String id;

  /// Optional space classification. Null keeps a memory outside the three
  /// planner spaces, which is the default for a quick capture.
  final String? spaceId;

  /// The day the memory belongs to.
  final LocalDate date;

  /// The one-line memory, for example “Shaved my beard”.
  final String title;

  /// Longer details, for example where the money was left.
  final String body;

  /// Optional place, for example “under the pillow”.
  final String place;

  /// Optional money amount. Null means this memory has no amount.
  final double? amount;

  /// The symbol or code used for [amount], for example “€” or “USD”.
  final String currency;

  /// Tags let the same memory participate in topic counts and filters.
  final Set<String> tagIds;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get hasAmount => amount != null;

  JournalEntry copyWith({
    String? id,
    Object? spaceId = _unset,
    LocalDate? date,
    String? title,
    String? body,
    String? place,
    Object? amount = _unset,
    String? currency,
    Set<String>? tagIds,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = _unset,
  }) => JournalEntry(
    id: id ?? this.id,
    spaceId: identical(spaceId, _unset) ? this.spaceId : spaceId as String?,
    date: date ?? this.date,
    title: title ?? this.title,
    body: body ?? this.body,
    place: place ?? this.place,
    amount: identical(amount, _unset) ? this.amount : amount as double?,
    currency: currency ?? this.currency,
    tagIds: tagIds ?? this.tagIds,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: identical(deletedAt, _unset) ? this.deletedAt : deletedAt as DateTime?,
  );
}
