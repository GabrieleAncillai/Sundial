import 'package:sundial_core/sundial_core.dart';

import 'finance.dart';

/// How much a recurring payment is for.
///
/// A variable template carries no amount at all: the figure is only known when
/// a human records the payment, so storing a last-used amount on the template
/// would let it masquerade as the amount due.
enum FinanceAmountMode {
  fixed('fixed'),
  variable('variable');

  const FinanceAmountMode(this.storage);

  /// The string persisted in SQL.
  final String storage;

  static FinanceAmountMode parse(String value) {
    for (final mode in values) {
      if (mode.storage == value) return mode;
    }
    throw FormatException('Unknown finance amount mode', value);
  }
}

/// Who writes the ledger row for an occurrence.
enum FinancePosting {
  auto('auto'),
  manual('manual');

  const FinancePosting(this.storage);

  final String storage;

  static FinancePosting parse(String value) {
    for (final posting in values) {
      if (posting.storage == value) return posting;
    }
    throw FormatException('Unknown finance posting', value);
  }
}

/// Where a materialised occurrence stands.
///
/// `auto_posted` is a terminal paid state with a distinct label so Today can
/// show it as information rather than a task. Skipping is not paying: no
/// transaction exists for a skipped row, and a user can still pay it later.
enum FinanceOccurrenceStatus {
  upcoming('upcoming'),
  paid('paid'),
  skipped('skipped'),
  autoPosted('auto_posted');

  const FinanceOccurrenceStatus(this.storage);

  final String storage;

  static FinanceOccurrenceStatus parse(String value) {
    for (final status in values) {
      if (status.storage == value) return status;
    }
    throw FormatException('Unknown finance occurrence status', value);
  }
}

/// A recurring payment or income template.
///
/// The cadence and the payment window live together in [FinanceSchedule]: the
/// recurrence decides the due date and the window decides how long after it the
/// money can still arrive. [startDate] mirrors [FinanceSchedule.anchor] and is
/// kept as its own column so the schema can answer date-range queries without
/// decoding the recurrence JSON.
class FinanceRecurring {
  const FinanceRecurring({
    required this.id,
    required this.name,
    required this.direction,
    required this.accountId,
    required this.currency,
    required this.amountMode,
    this.fixedAmountMinor,
    this.categoryId,
    this.payee = '',
    required this.schedule,
    this.posting = FinancePosting.manual,
    this.reminderOffsets = const <int>[],
    required this.startDate,
    this.active = true,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final FinanceDirection direction;
  final String accountId;
  final String currency;
  final FinanceAmountMode amountMode;

  /// Positive minor units for [FinanceAmountMode.fixed], null otherwise.
  final int? fixedAmountMinor;

  final String? categoryId;
  final String payee;

  final FinanceSchedule schedule;

  final FinancePosting posting;

  /// Days before the window close to remind the user. Empty means no reminders.
  final List<int> reminderOffsets;

  final LocalDate startDate;
  final bool active;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isFixed => amountMode == FinanceAmountMode.fixed;

  bool get isAutoPosted => posting == FinancePosting.auto;

  FinanceRecurring copyWith({
    String? name,
    FinanceDirection? direction,
    String? accountId,
    String? currency,
    FinanceAmountMode? amountMode,
    Object? fixedAmountMinor = _unset,
    Object? categoryId = _unset,
    String? payee,
    FinanceSchedule? schedule,
    FinancePosting? posting,
    List<int>? reminderOffsets,
    LocalDate? startDate,
    bool? active,
    String? notes,
    DateTime? updatedAt,
    Object? deletedAt = _unset,
  }) => FinanceRecurring(
    id: id,
    name: name ?? this.name,
    direction: direction ?? this.direction,
    accountId: accountId ?? this.accountId,
    currency: currency ?? this.currency,
    amountMode: amountMode ?? this.amountMode,
    fixedAmountMinor: identical(fixedAmountMinor, _unset) ? this.fixedAmountMinor : fixedAmountMinor as int?,
    categoryId: identical(categoryId, _unset) ? this.categoryId : categoryId as String?,
    payee: payee ?? this.payee,
    schedule: schedule ?? this.schedule,
    posting: posting ?? this.posting,
    reminderOffsets: reminderOffsets ?? this.reminderOffsets,
    startDate: startDate ?? this.startDate,
    active: active ?? this.active,
    notes: notes ?? this.notes,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: identical(deletedAt, _unset) ? this.deletedAt : deletedAt as DateTime?,
  );
}

/// One materialised occurrence of a [FinanceRecurring] template.
///
/// [occurrenceDate] is the recurrence's own date and [dueDate] is the day the
/// money is expected; v1 keeps them equal, but the two columns exist so a moved
/// occurrence never loses its identity. [windowEnd] is the last day it can be
/// paid, computed once by [FinanceWindow.closeDateFor] so a later template edit
/// cannot rewrite history.
class FinanceOccurrence {
  const FinanceOccurrence({
    required this.id,
    required this.recurringId,
    required this.occurrenceDate,
    required this.dueDate,
    required this.windowEnd,
    this.status = FinanceOccurrenceStatus.upcoming,
    this.amountMinor,
    this.paidAt,
    this.transactionId,
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String recurringId;
  final LocalDate occurrenceDate;
  final LocalDate dueDate;
  final LocalDate windowEnd;
  final FinanceOccurrenceStatus status;

  /// The amount actually paid, or the fixed amount while still upcoming.
  /// Null for a variable template that has not been paid yet.
  final int? amountMinor;

  final DateTime? paidAt;
  final String? transactionId;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isPaid => status == FinanceOccurrenceStatus.paid || status == FinanceOccurrenceStatus.autoPosted;

  FinanceOccurrence copyWith({
    FinanceOccurrenceStatus? status,
    Object? amountMinor = _unset,
    Object? paidAt = _unset,
    Object? transactionId = _unset,
    String? note,
    DateTime? updatedAt,
  }) => FinanceOccurrence(
    id: id,
    recurringId: recurringId,
    occurrenceDate: occurrenceDate,
    dueDate: dueDate,
    windowEnd: windowEnd,
    status: status ?? this.status,
    amountMinor: identical(amountMinor, _unset) ? this.amountMinor : amountMinor as int?,
    paidAt: identical(paidAt, _unset) ? this.paidAt : paidAt as DateTime?,
    transactionId: identical(transactionId, _unset) ? this.transactionId : transactionId as String?,
    note: note ?? this.note,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

const Object _unset = Object();
