import '../../services/finance_repository.dart';

/// RFC 4180 CSV export for the Finance module.
///
/// Columns, in order:
///
/// * `id` — transaction id.
/// * `date` — transaction date, `YYYY-MM-DD`.
/// * `account` — human-readable account name (falls back to the account id).
/// * `accountKind` — `bank`, `cash`, `savings`, `card` or `other`.
/// * `accountCurrency` — the account's ISO-4217 currency.
/// * `direction` — `in` or `out`.
/// * `amountMinor` — positive integer amount in minor units; no float loss.
/// * `currency` — the transaction's ISO-4217 currency.
/// * `category` — human-readable category name, empty when uncategorised.
/// * `payee` — free-text payee or merchant.
/// * `notes` — free-text note.
/// * `transferGroup` — transfer group id, empty for ordinary rows.
/// * `recurring` — recurring template id, empty when not linked.
/// * `occurrenceDate` — linked occurrence date, `YYYY-MM-DD` or empty.
/// * `receipt` — content-addressed receipt id, empty when there is none.
/// * `fxRate` — rate snapshot decimal text, empty when saved without FX.
/// * `fxRateDate` — date the snapshot rate belongs to, or empty.
/// * `fxSource` — `frankfurter` or `manual`, empty when no snapshot exists.
/// * `fxConvertedMinor` — converted integer amount in minor units, or empty.
/// * `fxDisplayCurrency` — currency of `fxConvertedMinor`, or empty.
/// * `createdAt` — UTC ISO-8601 timestamp.
/// * `updatedAt` — UTC ISO-8601 timestamp.
///
/// Minor units are kept as plain integers (rather than decimal major units) so
/// a spreadsheet import or another script cannot introduce a rounding error.
/// The export walks the repository's non-deleted ledger rows, transfers
/// included with their `transferGroup` so both legs can be recognised.
class FinanceCsvService {
  FinanceCsvService(this._repository, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final FinanceRepository _repository;
  final DateTime Function() _clock;

  static const columns = [
    'id',
    'date',
    'account',
    'accountKind',
    'accountCurrency',
    'direction',
    'amountMinor',
    'currency',
    'category',
    'payee',
    'notes',
    'transferGroup',
    'recurring',
    'occurrenceDate',
    'receipt',
    'fxRate',
    'fxRateDate',
    'fxSource',
    'fxConvertedMinor',
    'fxDisplayCurrency',
    'createdAt',
    'updatedAt',
  ];

  /// Builds the full CSV. A ledger with no movements still emits the header.
  Future<String> exportCsv() async {
    final accounts = await _repository.readAccounts(includeArchived: true);
    final categories = await _repository.readCategories(includeArchived: true);
    final transactions = await _repository.readTransactions();
    final accountById = {for (final account in accounts) account.id: account};
    final categoryById = {for (final category in categories) category.id: category.name};
    final rows = <List<String>>[];
    for (final transaction in transactions) {
      final account = accountById[transaction.accountId];
      final categoryId = transaction.categoryId;
      final fx = transaction.fx;
      rows.add([
        transaction.id,
        transaction.date.iso,
        account?.name ?? transaction.accountId,
        account?.kind.name ?? '',
        account?.currency ?? transaction.currency,
        transaction.direction.storage,
        '${transaction.amountMinor}',
        transaction.currency,
        categoryId == null ? '' : (categoryById[categoryId] ?? categoryId),
        transaction.payee,
        transaction.notes,
        transaction.transferGroupId ?? '',
        transaction.recurringId ?? '',
        transaction.occurrenceDate?.iso ?? '',
        transaction.attachmentMediaId ?? '',
        fx?.rateText ?? '',
        fx?.rateDate?.iso ?? '',
        fx?.source ?? '',
        fx == null ? '' : '${fx.convertedMinor}',
        fx?.displayCurrency ?? '',
        transaction.createdAt.toUtc().toIso8601String(),
        transaction.updatedAt.toUtc().toIso8601String(),
      ]);
    }
    return encodeCsv(columns, rows);
  }

  /// `sundial-finance-YYYY-MM-DD.csv`, dated by the optional clock or today.
  String fileName({DateTime? now}) {
    final date = now ?? _clock();
    return 'sundial-finance-'
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}.csv';
  }

  static String encodeCsv(List<String> columns, List<List<String>> rows) {
    final buffer = StringBuffer()..writeln(columns.map(_escape).join(','));
    for (final row in rows) {
      buffer.writeln(row.map(_escape).join(','));
    }
    return buffer.toString();
  }

  static String _escape(String value) {
    if (!value.contains(',') && !value.contains('"') && !value.contains('\n') && !value.contains('\r')) {
      return value;
    }
    return '"${value.replaceAll('"', '""')}"';
  }
}
