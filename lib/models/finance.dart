import 'package:sundial_core/sundial_core.dart';

/// What kind of money holder an account is.
///
/// Stored as the enum name. [card] changes copy ("owed") and the default sign of
/// the balance, never the arithmetic.
enum FinanceAccountKind {
  bank,
  cash,
  savings,
  card,
  other;

  static FinanceAccountKind parse(String value) {
    for (final kind in values) {
      if (kind.name == value) return kind;
    }
    throw FormatException('Unknown finance account kind', value);
  }
}

/// Money entering or leaving an account.
enum FinanceDirection {
  income('in'),
  expense('out');

  const FinanceDirection(this.storage);

  /// The string persisted in SQL, kept short so queries stay readable.
  final String storage;

  static FinanceDirection parse(String value) {
    for (final direction in values) {
      if (direction.storage == value) return direction;
    }
    throw FormatException('Unknown finance direction', value);
  }

  FinanceDirection get opposite => this == income ? expense : income;
}

/// The immutable exchange-rate record saved with a transaction.
///
/// A rate written after the fact is not "what the user saw", so this object is
/// only ever created at save time. A null snapshot on a row means the entry was
/// made offline or with rates off.
class FxSnapshot {
  const FxSnapshot({
    required this.rateText,
    required this.rateDate,
    required this.source,
    required this.convertedMinor,
    required this.displayCurrency,
  });

  /// The decimal exactly as the provider published it, e.g. `4414.16`.
  final String rateText;

  /// The date the rate belongs to, which is not always the transaction date on
  /// a weekend or holiday.
  final LocalDate? rateDate;

  /// `frankfurter` or `manual`.
  final String source;

  /// The converted amount in [displayCurrency], in minor units.
  final int convertedMinor;

  final String displayCurrency;

  ExchangeRate get rate => ExchangeRate.parse(rateText);

  Money get converted => Money(convertedMinor, displayCurrency);
}

/// A bank account, card, cash pot or savings jar.
///
/// [openingBalanceMinor] is a dated anchor; every current figure is derived from
/// it plus the transactions. There is deliberately no balance field to drift.
class FinanceAccount {
  const FinanceAccount({
    required this.id,
    required this.name,
    required this.kind,
    required this.currency,
    required this.openingBalanceMinor,
    required this.openingDate,
    this.institution = '',
    this.icon = 'bank',
    this.colorValue,
    this.position = 0,
    this.notes = '',
    this.archivedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final FinanceAccountKind kind;
  final String currency;
  final int openingBalanceMinor;
  final LocalDate openingDate;
  final String institution;
  final String icon;
  final int? colorValue;
  final int position;
  final String notes;
  final DateTime? archivedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isCard => kind == FinanceAccountKind.card;

  bool get isArchived => archivedAt != null;

  Money get openingBalance => Money(openingBalanceMinor, currency);

  FinanceAccount copyWith({
    String? name,
    FinanceAccountKind? kind,
    String? currency,
    int? openingBalanceMinor,
    LocalDate? openingDate,
    String? institution,
    String? icon,
    int? colorValue,
    int? position,
    String? notes,
    Object? archivedAt = _unset,
    DateTime? updatedAt,
  }) => FinanceAccount(
    id: id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    currency: currency ?? this.currency,
    openingBalanceMinor: openingBalanceMinor ?? this.openingBalanceMinor,
    openingDate: openingDate ?? this.openingDate,
    institution: institution ?? this.institution,
    icon: icon ?? this.icon,
    colorValue: colorValue ?? this.colorValue,
    position: position ?? this.position,
    notes: notes ?? this.notes,
    archivedAt: identical(archivedAt, _unset) ? this.archivedAt : archivedAt as DateTime?,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt,
  );
}

/// A spending or income category. Not a budget.
class FinanceCategory {
  const FinanceCategory({
    required this.id,
    required this.name,
    required this.direction,
    this.icon = 'category',
    this.colorValue,
    this.position = 0,
    this.archivedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final FinanceDirection direction;
  final String icon;
  final int? colorValue;
  final int position;
  final DateTime? archivedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isArchived => archivedAt != null;
}

/// One posted movement of money on one account.
///
/// [amountMinor] is always positive; [direction] carries the sign so a query
/// cannot accidentally sum an expense as income.
class FinanceTransaction {
  const FinanceTransaction({
    required this.id,
    required this.accountId,
    required this.date,
    required this.direction,
    required this.amountMinor,
    required this.currency,
    this.categoryId,
    this.payee = '',
    this.notes = '',
    this.recurringId,
    this.occurrenceDate,
    this.transferGroupId,
    this.attachmentMediaId,
    this.fx,
    this.postedLate = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String accountId;
  final LocalDate date;
  final FinanceDirection direction;
  final int amountMinor;
  final String currency;
  final String? categoryId;
  final String payee;
  final String notes;

  /// Links a transaction to the template that produced it.
  final String? recurringId;

  /// The occurrence this transaction settles, for idempotent auto-posting.
  final LocalDate? occurrenceDate;

  /// Both rows of a transfer share this id.
  final String? transferGroupId;

  final String? attachmentMediaId;

  /// Null when the entry was saved offline or with rates off.
  final FxSnapshot? fx;

  final bool postedLate;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Money get amount => Money(amountMinor, currency);

  /// The amount with its direction applied, for balance arithmetic.
  int get signedMinor => direction == FinanceDirection.income ? amountMinor : -amountMinor;

  bool get isTransfer => transferGroupId != null;

  FinanceTransaction copyWith({
    String? accountId,
    LocalDate? date,
    FinanceDirection? direction,
    int? amountMinor,
    String? currency,
    Object? categoryId = _unset,
    String? payee,
    String? notes,
    Object? recurringId = _unset,
    Object? occurrenceDate = _unset,
    Object? transferGroupId = _unset,
    Object? attachmentMediaId = _unset,
    Object? fx = _unset,
    bool? postedLate,
    DateTime? updatedAt,
  }) => FinanceTransaction(
    id: id,
    accountId: accountId ?? this.accountId,
    date: date ?? this.date,
    direction: direction ?? this.direction,
    amountMinor: amountMinor ?? this.amountMinor,
    currency: currency ?? this.currency,
    categoryId: identical(categoryId, _unset) ? this.categoryId : categoryId as String?,
    payee: payee ?? this.payee,
    notes: notes ?? this.notes,
    recurringId: identical(recurringId, _unset) ? this.recurringId : recurringId as String?,
    occurrenceDate: identical(occurrenceDate, _unset) ? this.occurrenceDate : occurrenceDate as LocalDate?,
    transferGroupId: identical(transferGroupId, _unset) ? this.transferGroupId : transferGroupId as String?,
    attachmentMediaId: identical(attachmentMediaId, _unset)
        ? this.attachmentMediaId
        : attachmentMediaId as String?,
    fx: identical(fx, _unset) ? this.fx : fx as FxSnapshot?,
    postedLate: postedLate ?? this.postedLate,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt,
  );
}

const Object _unset = Object();
