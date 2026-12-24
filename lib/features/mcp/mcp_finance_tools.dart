import 'dart:convert';

import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../models/finance.dart';
import '../../models/finance_recurring.dart';
import 'mcp_errors.dart';
import 'mcp_tool_context.dart';
import 'mcp_tool_schema.dart';
import 'mcp_validation.dart';

/// Finance accounts, ledger, recurring obligations and the local FX cache.
///
/// Every data access goes through [PlannerRepository]; no tool touches Drift or
/// the network. Reads return JSON-able maps and writes are gated by
/// [McpToolContext.write].
class McpFinanceTools implements McpToolModule {
  const McpFinanceTools();

  static const _idProperty = <String, Object?>{'type': 'string', 'minLength': 1, 'maxLength': 128};
  static const _dateProperty = <String, Object?>{'type': 'string', 'description': 'YYYY-MM-DD.'};
  static const _directionProperty = <String, Object?>{
    'type': 'string',
    'enum': ['expense', 'income'],
  };
  static const _currencyProperty = <String, Object?>{
    'type': 'string',
    'minLength': 3,
    'maxLength': 5,
    'description': 'Currency or asset code: ISO-4217 (USD, COP) or a crypto/metal asset (BTC, ETH, XAU).',
  };
  static const _statusValues = ['upcoming', 'paid', 'skipped', 'auto_posted'];

  @override
  List<Map<String, Object?>> tools() => [
    mcpToolDefinition(
      'finance.accounts',
      'List money accounts with their derived balance. Returns accounts (id, name, kind, '
          'currency, openingBalanceMinor, openingDate, institution, notes, archived, balanceMinor, '
          'timestamps) and total.',
      {
        'includeArchived': {'type': 'boolean', 'default': false},
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'finance.account.balance',
      'Derived balance in the account currency. Returns accountId, name, currency, balanceMinor, '
          'openingBalanceMinor and archived.',
      {'accountId': _idProperty},
      required: const ['accountId'],
      idempotent: true,
    ),
    mcpToolDefinition(
      'finance.transactions',
      'Ledger transactions, newest first, soft-deleted rows excluded. Returns transactions, total, '
          'limit, from and to. Supports accountId, categoryId, from, to, direction and limit.',
      {
        'accountId': _idProperty,
        'categoryId': _idProperty,
        'from': _dateProperty,
        'to': _dateProperty,
        'direction': _directionProperty,
        'limit': {'type': 'integer', 'minimum': 1, 'maximum': 200, 'default': 50},
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'finance.recurring',
      'List recurring templates, including inactive ones unless includeInactive is false. Returns '
          'templates with amount, schedule (recurrence JSON, anchor), window (mode/day/days), '
          'posting and active state, plus total.',
      {
        'includeInactive': {'type': 'boolean', 'default': true},
        'direction': _directionProperty,
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'finance.obligations',
      'List materialised recurring occurrences overlapping an inclusive range. Defaults to '
          'today-30..today+120 and all statuses. Returns from, to, obligations and total.',
      {
        'recurringId': _idProperty,
        'templateId': _idProperty,
        'from': _dateProperty,
        'to': _dateProperty,
        'status': {'type': 'string', 'enum': _statusValues},
        'statuses': {
          'type': 'array',
          'items': {'type': 'string', 'enum': _statusValues},
        },
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'finance.rates',
      'Cached FX rows read from the database only; never touches the network. Optional base, '
          'quote and date filters. Returns rates (base, quote, date, rateText, source, provider, '
          'fetchedAt) and total.',
      {'base': _currencyProperty, 'quote': _currencyProperty, 'date': _dateProperty},
      idempotent: true,
    ),
    mcpToolDefinition(
      'finance.account.save',
      'Create a money account or patch an existing one. openingBalance is a decimal string parsed '
          'for the account currency; openingDate defaults to today. Returns created, updated, id and account.',
      {
        'accountId': {
          'type': 'string',
          'maxLength': 128,
          'description': 'Existing account id. Omit to create a new account.',
        },
        'name': {'type': 'string', 'minLength': 1, 'maxLength': 200},
        'kind': {
          'type': 'string',
          'enum': ['bank', 'cash', 'savings', 'card', 'crypto', 'other'],
        },
        'currency': _currencyProperty,
        'openingBalance': {
          'type': 'string',
          'maxLength': 64,
          'description': 'Decimal amount such as 1.284.000,50 or 1284000.50.',
        },
        'openingDate': _dateProperty,
        'institution': {'type': 'string', 'maxLength': 200},
        'notes': {'type': 'string', 'maxLength': 4000},
        'creditLimit': {
          'type': ['string', 'null'],
          'maxLength': 64,
          'description': 'Credit cards only: credit limit in the account currency; null clears it.',
        },
        'statementDay': {
          'type': ['integer', 'null'],
          'minimum': 1,
          'maximum': 31,
          'description': 'Credit cards only: statement closing day of the month.',
        },
        'paymentDays': {
          'type': ['integer', 'null'],
          'minimum': 1,
          'maximum': 60,
          'description': 'Credit cards only: days after the cut to pay.',
        },
        'walletAddress': {
          'type': ['string', 'null'],
          'maxLength': 200,
          'description': 'Crypto wallets only: public watch-only address. Never a private key.',
        },
        'walletNetwork': {
          'type': ['string', 'null'],
          'maxLength': 80,
          'description': 'Crypto wallets only: network or chain name.',
        },
        'archived': {'type': 'boolean'},
      },
      write: true,
    ),
    mcpToolDefinition(
      'finance.transaction.create',
      'Post one expense or income transaction on an account in the account currency. amount is a '
          'positive decimal string. Transfers are not created here. Returns created, id, transaction, '
          'balanceMinor and currency.',
      {
        'accountId': _idProperty,
        'direction': _directionProperty,
        'amount': {
          'type': 'string',
          'minLength': 1,
          'maxLength': 64,
          'description': 'Positive decimal amount in the account currency.',
        },
        'date': _dateProperty,
        'categoryId': {
          'type': ['string', 'null'],
          'maxLength': 128,
        },
        'payee': {'type': 'string', 'maxLength': 200},
        'notes': {'type': 'string', 'maxLength': 4000},
      },
      required: const ['accountId', 'direction', 'amount'],
      write: true,
    ),
    mcpToolDefinition(
      'finance.transaction.delete',
      'Soft-delete one ledger transaction. Returns deleted, transactionId and the deleted row.',
      {'transactionId': _idProperty},
      required: const ['transactionId'],
      write: true,
      destructive: true,
    ),
    mcpToolDefinition(
      'finance.recurring.save',
      'Create a recurring template or patch an existing one. Use recurrence (RecurrenceRule JSON) '
          'or flat repeat/interval/anchorDay/weekday/weekdays/closeDate fields. windowMode is '
          'none, dayOfMonth (with day) or daysAfter (with days). postingMode auto requires a fixed '
          'amount. active false pauses the template. Returns created, updated, id and template.',
      {
        'recurringId': {
          'type': 'string',
          'maxLength': 128,
          'description': 'Existing template id. Omit to create a new template.',
        },
        'name': {'type': 'string', 'minLength': 1, 'maxLength': 200},
        'accountId': _idProperty,
        'direction': _directionProperty,
        'amountMode': {
          'type': 'string',
          'enum': ['fixed', 'variable'],
        },
        'amount': {
          'type': 'string',
          'maxLength': 64,
          'description': 'Positive decimal amount, required for a fixed template and rejected for variable.',
        },
        'categoryId': {
          'type': ['string', 'null'],
          'maxLength': 128,
        },
        'payee': {'type': 'string', 'maxLength': 200},
        'notes': {'type': 'string', 'maxLength': 4000},
        'startDate': {
          'type': 'string',
          'description': 'Schedule anchor, YYYY-MM-DD. Defaults to today on create.',
        },
        'recurrence': {
          'type': ['object', 'string'],
          'description': 'RecurrenceRule JSON exactly as stored, or its JSON-encoded string.',
          'properties': {
            'frequency': {
              'type': 'string',
              'enum': ['daily', 'weekly', 'monthly', 'yearly'],
            },
            'interval': {'type': 'integer', 'minimum': 1},
            'weekdays': {
              'type': 'array',
              'items': {'type': 'integer', 'minimum': 1, 'maximum': 7},
              'uniqueItems': true,
            },
            'monthDay': {'type': 'integer', 'minimum': -31, 'maximum': 31},
            'until': {'type': 'string', 'description': 'Inclusive YYYY-MM-DD.'},
            'count': {'type': 'integer', 'minimum': 1},
            'skipDates': {
              'type': 'array',
              'items': {'type': 'string'},
            },
            'overrides': {
              'type': 'array',
              'items': {'type': 'object'},
            },
            'ordinalWeekdays': {
              'type': 'array',
              'items': {'type': 'object'},
            },
            'setPositions': {
              'type': 'array',
              'items': {'type': 'integer'},
            },
          },
        },
        'repeat': {
          'type': 'string',
          'enum': ['daily', 'weekly', 'monthly', 'yearly'],
        },
        'interval': {'type': 'integer', 'minimum': 1, 'default': 1},
        'anchorDay': {
          'type': 'integer',
          'minimum': -31,
          'maximum': 31,
          'description': 'Month day for monthly or yearly recurrence; negative counts from month end.',
        },
        'weekday': {
          'type': 'integer',
          'minimum': 1,
          'maximum': 7,
          'description': 'ISO weekday, Monday=1 through Sunday=7, for weekly recurrence.',
        },
        'weekdays': {
          'type': 'array',
          'minItems': 1,
          'maxItems': 7,
          'uniqueItems': true,
          'items': {'type': 'integer', 'minimum': 1, 'maximum': 7},
        },
        'closeDate': {'type': 'string', 'description': 'Inclusive last date YYYY-MM-DD, or null for no end.'},
        'windowMode': {
          'type': 'string',
          'enum': ['none', 'dayOfMonth', 'daysAfter'],
        },
        'day': {
          'type': 'integer',
          'minimum': 1,
          'maximum': 31,
          'description': 'Pay-by day of month for windowMode dayOfMonth.',
        },
        'days': {
          'type': 'integer',
          'minimum': 1,
          'maximum': 365,
          'description': 'Window length counting the due date for windowMode daysAfter.',
        },
        'postingMode': {
          'type': 'string',
          'enum': ['auto', 'manual'],
        },
        'active': {'type': 'boolean'},
        'reminderOffsets': {
          'type': 'array',
          'items': {'type': 'integer', 'minimum': 0, 'maximum': 365},
        },
      },
      write: true,
    ),
    mcpToolDefinition(
      'finance.obligation.pay',
      'Pay one upcoming obligation, posting its ledger transaction and marking the occurrence paid. '
          'amount is required for a variable template and optional for fixed; date defaults to today. '
          'accountId, when sent, must match the template account. Returns paid, occurrenceId, '
          'transactionId, occurrence, transaction, balanceMinor and currency.',
      {
        'occurrenceId': _idProperty,
        'amount': {
          'type': 'string',
          'maxLength': 64,
          'description': 'Positive decimal amount in the template currency.',
        },
        'date': _dateProperty,
        'accountId': _idProperty,
        'note': {
          'type': ['string', 'null'],
          'maxLength': 2000,
        },
      },
      required: const ['occurrenceId'],
      write: true,
    ),
    mcpToolDefinition(
      'finance.obligation.skip',
      'Skip one upcoming obligation without touching the ledger. Returns skipped, occurrenceId and occurrence.',
      {'occurrenceId': _idProperty},
      required: const ['occurrenceId'],
      write: true,
    ),
  ];

  @override
  Map<String, McpToolHandler> handlers() => {
    'finance.accounts': _accounts,
    'finance.account.balance': _accountBalance,
    'finance.transactions': _transactions,
    'finance.recurring': _recurring,
    'finance.obligations': _obligations,
    'finance.rates': _rates,
    'finance.account.save': _saveAccount,
    'finance.transaction.create': _createTransaction,
    'finance.transaction.delete': _deleteTransaction,
    'finance.recurring.save': _saveRecurring,
    'finance.obligation.pay': _payObligation,
    'finance.obligation.skip': _skipObligation,
  };

  Future<Map<String, Object?>> _accounts(McpToolContext context, Map<String, Object?> arguments) async {
    final includeArchived = McpArguments.boolean(arguments, 'includeArchived', fallback: false);
    final accounts = await context.repository.readFinanceAccounts(includeArchived: includeArchived);
    final items = <Map<String, Object?>>[];
    for (final account in accounts) {
      final balance = await context.repository.financeAccountBalance(account.id);
      items.add(_accountJson(account, balanceMinor: balance));
    }
    return {'accounts': items, 'total': items.length};
  }

  Future<Map<String, Object?>> _accountBalance(McpToolContext context, Map<String, Object?> arguments) async {
    final accountId = McpArguments.string(arguments, 'accountId', maxLength: 128);
    final account = await _requireAccount(context, accountId);
    final balance = await context.repository.financeAccountBalance(account.id);
    return {
      'accountId': account.id,
      'name': account.name,
      'currency': account.currency,
      'balanceMinor': balance,
      'openingBalanceMinor': account.openingBalanceMinor,
      'archived': account.isArchived,
    };
  }

  Future<Map<String, Object?>> _transactions(McpToolContext context, Map<String, Object?> arguments) async {
    final accountId = arguments.containsKey('accountId') && arguments['accountId'] != null
        ? McpArguments.string(arguments, 'accountId', maxLength: 128)
        : null;
    final rawCategoryId = arguments.containsKey('categoryId') && arguments['categoryId'] != null
        ? McpArguments.nullableString(arguments, 'categoryId', maxLength: 128)
        : null;
    final categoryId = rawCategoryId == null || rawCategoryId.isEmpty ? null : rawCategoryId;
    final from = arguments.containsKey('from') && arguments['from'] != null
        ? McpArguments.date(arguments, 'from')
        : null;
    final to = arguments.containsKey('to') && arguments['to'] != null
        ? McpArguments.date(arguments, 'to')
        : null;
    if (from != null && to != null && to.isBefore(from)) {
      throw const McpException.invalidParams('Invalid from/to range');
    }
    final direction = arguments.containsKey('direction') && arguments['direction'] != null
        ? McpArguments.enumValue(arguments, 'direction', FinanceDirection.values)
        : null;
    final limit = McpArguments.integer(
      arguments,
      'limit',
      fallback: McpPagination.defaultLimit,
      min: 1,
      max: McpPagination.maxLimit,
    );
    final rows = await context.repository.readFinanceTransactions(
      accountId: accountId,
      categoryId: categoryId,
      from: from,
      to: to,
      direction: direction,
    );
    final items = [for (final row in rows.take(limit)) _transactionJson(row)];
    return {'transactions': items, 'total': rows.length, 'limit': limit, 'from': from?.iso, 'to': to?.iso};
  }

  Future<Map<String, Object?>> _recurring(McpToolContext context, Map<String, Object?> arguments) async {
    final includeInactive = McpArguments.boolean(arguments, 'includeInactive', fallback: true);
    final direction = arguments.containsKey('direction') && arguments['direction'] != null
        ? McpArguments.enumValue(arguments, 'direction', FinanceDirection.values)
        : null;
    var templates = await context.repository.readFinanceRecurring(includeInactive: includeInactive);
    if (direction != null) {
      templates = templates.where((template) => template.direction == direction).toList();
    }
    return {
      'templates': [for (final template in templates) _recurringJson(template)],
      'total': templates.length,
    };
  }

  Future<Map<String, Object?>> _obligations(McpToolContext context, Map<String, Object?> arguments) async {
    var recurringId = arguments.containsKey('recurringId') && arguments['recurringId'] != null
        ? McpArguments.string(arguments, 'recurringId', maxLength: 128)
        : null;
    if (arguments.containsKey('templateId') && arguments['templateId'] != null) {
      final templateId = McpArguments.string(arguments, 'templateId', maxLength: 128);
      if (recurringId != null && recurringId != templateId) {
        throw const McpException.invalidParams('Provide recurringId or templateId, not both');
      }
      recurringId = templateId;
    }
    final today = context.today;
    final from = arguments.containsKey('from') && arguments['from'] != null
        ? McpArguments.date(arguments, 'from')
        : today.addDays(-30);
    final to = arguments.containsKey('to') && arguments['to'] != null
        ? McpArguments.date(arguments, 'to')
        : today.addDays(120);
    if (to.isBefore(from)) throw const McpException.invalidParams('Invalid from/to range');
    final statuses = _parseStatusFilter(arguments);
    final templates = await context.repository.readFinanceRecurring(includeInactive: true);
    final templateNames = {for (final template in templates) template.id: template.name};
    final occurrences = await context.repository.readFinanceOccurrences(
      recurringId: recurringId,
      start: from,
      end: to,
      statuses: statuses,
    );
    return {
      'from': from.iso,
      'to': to.iso,
      'obligations': [
        for (final occurrence in occurrences)
          _occurrenceJson(occurrence, today: today, templateName: templateNames[occurrence.recurringId]),
      ],
      'total': occurrences.length,
    };
  }

  Future<Map<String, Object?>> _rates(McpToolContext context, Map<String, Object?> arguments) async {
    final base = _optionalCurrency(arguments, 'base');
    final quote = _optionalCurrency(arguments, 'quote');
    final date = arguments.containsKey('date') && arguments['date'] != null
        ? McpArguments.date(arguments, 'date')
        : null;
    final rows = await context.repository.readFxRates(base: base, quote: quote, date: date);
    return {
      'rates': [
        for (final row in rows)
          {
            'base': row.base,
            'quote': row.quote,
            'date': row.date.iso,
            'rateText': row.rateText,
            'source': row.source,
            'provider': row.provider,
            'fetchedAt': row.fetchedAt.toUtc().toIso8601String(),
          },
      ],
      'total': rows.length,
    };
  }

  Future<Map<String, Object?>> _saveAccount(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final accountId = arguments.containsKey('accountId') && arguments['accountId'] != null
          ? McpArguments.string(arguments, 'accountId', maxLength: 128)
          : null;
      final existing = accountId == null ? null : await _requireAccount(context, accountId);
      final name = arguments.containsKey('name') && arguments['name'] != null
          ? McpArguments.string(arguments, 'name', maxLength: 200)
          : existing?.name;
      if (name == null) throw const McpException.invalidParams('name is required');
      final kind = arguments.containsKey('kind') && arguments['kind'] != null
          ? McpArguments.enumValue(arguments, 'kind', FinanceAccountKind.values)
          : (existing?.kind ?? FinanceAccountKind.bank);
      final rawCurrency = arguments.containsKey('currency') && arguments['currency'] != null
          ? McpArguments.string(arguments, 'currency', maxLength: 5)
          : existing?.currency;
      if (rawCurrency == null) throw const McpException.invalidParams('currency is required');
      final currency = _parseCurrency(rawCurrency, 'currency');
      final openingBalanceMinor =
          arguments.containsKey('openingBalance') && arguments['openingBalance'] != null
          ? _parseMoney(
              McpArguments.string(arguments, 'openingBalance', maxLength: 64),
              currency,
              'openingBalance',
            )
          : (existing?.openingBalanceMinor ?? 0);
      final openingDate = arguments.containsKey('openingDate') && arguments['openingDate'] != null
          ? McpArguments.date(arguments, 'openingDate')
          : (existing?.openingDate ?? context.today);
      final institution = arguments.containsKey('institution')
          ? (McpArguments.nullableString(arguments, 'institution', maxLength: 200) ?? '')
          : (existing?.institution ?? '');
      final notes = arguments.containsKey('notes')
          ? (McpArguments.nullableString(arguments, 'notes', maxLength: 4000) ?? '')
          : (existing?.notes ?? '');
      int? creditLimitMinor = existing?.creditLimitMinor;
      if (arguments.containsKey('creditLimit')) {
        final raw = arguments['creditLimit'];
        creditLimitMinor = raw == null
            ? null
            : _parseMoney(
                McpArguments.string(arguments, 'creditLimit', maxLength: 64),
                currency,
                'creditLimit',
              );
        if (creditLimitMinor != null && creditLimitMinor < 0) {
          throw const McpException.invalidParams('creditLimit must not be negative');
        }
      }
      final statementDay = arguments.containsKey('statementDay')
          ? McpArguments.nullableInt(arguments, 'statementDay', min: 1, max: 31)
          : existing?.statementDay;
      final paymentDays = arguments.containsKey('paymentDays')
          ? McpArguments.nullableInt(arguments, 'paymentDays', min: 1, max: 60)
          : existing?.paymentDays;
      final walletAddress = arguments.containsKey('walletAddress')
          ? McpArguments.nullableString(arguments, 'walletAddress', maxLength: 200)
          : existing?.walletAddress;
      final walletNetwork = arguments.containsKey('walletNetwork')
          ? McpArguments.nullableString(arguments, 'walletNetwork', maxLength: 80)
          : existing?.walletNetwork;
      DateTime? archivedAt;
      if (arguments.containsKey('archived') && arguments['archived'] != null) {
        final archived = McpArguments.boolean(arguments, 'archived');
        archivedAt = archived ? (existing?.archivedAt ?? context.clock().toUtc()) : null;
      } else {
        archivedAt = existing?.archivedAt;
      }
      final now = context.clock().toUtc();
      final account = FinanceAccount(
        id: existing?.id ?? const Uuid().v4(),
        name: name,
        kind: kind,
        currency: currency,
        openingBalanceMinor: openingBalanceMinor,
        openingDate: openingDate,
        institution: institution,
        icon: existing?.icon ?? 'bank',
        colorValue: existing?.colorValue,
        position: existing?.position ?? 0,
        notes: notes,
        creditLimitMinor: creditLimitMinor,
        statementDay: statementDay,
        paymentDays: paymentDays,
        walletAddress: walletAddress,
        walletNetwork: walletNetwork,
        archivedAt: archivedAt,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      try {
        await context.repository.saveFinanceAccount(account);
      } on ArgumentError catch (error) {
        throw McpException.invalidParams(_argumentMessage(error));
      }
      final persisted = await _requireAccount(context, account.id);
      final balance = await context.repository.financeAccountBalance(account.id);
      final json = _accountJson(persisted, balanceMinor: balance);
      return {'created': existing == null, 'updated': existing != null, 'id': persisted.id, 'account': json};
    });
  }

  Future<Map<String, Object?>> _createTransaction(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final accountId = McpArguments.string(arguments, 'accountId', maxLength: 128);
      final account = await _requireAccount(context, accountId);
      final direction = McpArguments.enumValue(arguments, 'direction', FinanceDirection.values);
      final amountRaw = McpArguments.string(arguments, 'amount', maxLength: 64);
      final amountMinor = _parsePositiveMoney(amountRaw, account.currency, 'amount');
      final date = arguments.containsKey('date') && arguments['date'] != null
          ? McpArguments.date(arguments, 'date')
          : context.today;
      final categoryId = await _resolveCategoryId(context, arguments, direction);
      final payee = McpArguments.nullableString(arguments, 'payee', maxLength: 200) ?? '';
      final notes = McpArguments.nullableString(arguments, 'notes', maxLength: 4000) ?? '';
      final now = context.clock().toUtc();
      final transaction = FinanceTransaction(
        id: const Uuid().v4(),
        accountId: account.id,
        date: date,
        direction: direction,
        amountMinor: amountMinor,
        currency: account.currency,
        categoryId: categoryId,
        payee: payee,
        notes: notes,
        createdAt: now,
        updatedAt: now,
      );
      try {
        await context.repository.saveFinanceTransaction(transaction);
      } on ArgumentError catch (error) {
        throw McpException.invalidParams(_argumentMessage(error));
      }
      final persisted = await context.repository.readFinanceTransaction(transaction.id) ?? transaction;
      final balance = await context.repository.financeAccountBalance(account.id);
      return {
        'created': true,
        'id': persisted.id,
        'transaction': _transactionJson(persisted),
        'balanceMinor': balance,
        'currency': account.currency,
      };
    });
  }

  Future<Map<String, Object?>> _deleteTransaction(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final transactionId = McpArguments.string(arguments, 'transactionId', maxLength: 128);
      final existing = await context.repository.readFinanceTransaction(transactionId);
      if (existing == null) throw McpException.invalidParams('Unknown transactionId: $transactionId');
      await context.repository.deleteFinanceTransaction(transactionId);
      return {'deleted': true, 'transactionId': transactionId, 'transaction': _transactionJson(existing)};
    });
  }

  Future<Map<String, Object?>> _saveRecurring(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final recurringId = arguments.containsKey('recurringId') && arguments['recurringId'] != null
          ? McpArguments.string(arguments, 'recurringId', maxLength: 128)
          : null;
      final existing = recurringId == null ? null : await _requireRecurring(context, recurringId);
      final name = arguments.containsKey('name') && arguments['name'] != null
          ? McpArguments.string(arguments, 'name', maxLength: 200)
          : existing?.name;
      if (name == null) throw const McpException.invalidParams('name is required');
      final accountId = arguments.containsKey('accountId') && arguments['accountId'] != null
          ? McpArguments.string(arguments, 'accountId', maxLength: 128)
          : existing?.accountId;
      if (accountId == null) throw const McpException.invalidParams('accountId is required');
      final account = await _requireAccount(context, accountId);
      final direction = arguments.containsKey('direction') && arguments['direction'] != null
          ? McpArguments.enumValue(arguments, 'direction', FinanceDirection.values)
          : existing?.direction;
      if (direction == null) throw const McpException.invalidParams('direction is required');
      final amountMode = arguments.containsKey('amountMode') && arguments['amountMode'] != null
          ? McpArguments.enumValue(arguments, 'amountMode', FinanceAmountMode.values)
          : existing?.amountMode;
      if (amountMode == null) throw const McpException.invalidParams('amountMode is required');
      final posting = arguments.containsKey('postingMode') && arguments['postingMode'] != null
          ? McpArguments.enumValue(arguments, 'postingMode', FinancePosting.values)
          : (existing?.posting ?? FinancePosting.manual);
      if (amountMode == FinanceAmountMode.variable && posting == FinancePosting.auto) {
        throw const McpException.invalidParams('Automatic posting requires a fixed amount');
      }
      int? fixedAmountMinor;
      if (amountMode == FinanceAmountMode.fixed) {
        if (arguments.containsKey('amount') && arguments['amount'] != null) {
          final raw = McpArguments.string(arguments, 'amount', maxLength: 64);
          fixedAmountMinor = _parsePositiveMoney(raw, account.currency, 'amount');
        } else if (existing != null &&
            existing.amountMode == FinanceAmountMode.fixed &&
            existing.fixedAmountMinor != null) {
          fixedAmountMinor = existing.fixedAmountMinor;
        } else {
          throw const McpException.invalidParams('amount is required for a fixed template');
        }
      } else {
        if (arguments.containsKey('amount') && arguments['amount'] != null) {
          throw const McpException.invalidParams('A variable template carries no amount');
        }
        fixedAmountMinor = null;
      }
      final categoryId = await _resolveCategoryId(
        context,
        arguments,
        direction,
        existing: existing?.categoryId,
      );
      final startDate = arguments.containsKey('startDate') && arguments['startDate'] != null
          ? McpArguments.date(arguments, 'startDate')
          : (existing?.startDate ?? context.today);
      final rule = _resolveRule(arguments, startDate, existing?.schedule.recurrence);
      final window = _resolveWindow(arguments, existing?.schedule.window);
      final schedule = FinanceSchedule(recurrence: rule, anchor: startDate, window: window);
      final payee = arguments.containsKey('payee')
          ? (McpArguments.nullableString(arguments, 'payee', maxLength: 200) ?? '')
          : (existing?.payee ?? '');
      final notes = arguments.containsKey('notes')
          ? (McpArguments.nullableString(arguments, 'notes', maxLength: 4000) ?? '')
          : (existing?.notes ?? '');
      final active = arguments.containsKey('active') && arguments['active'] != null
          ? McpArguments.boolean(arguments, 'active')
          : (existing?.active ?? true);
      final reminderOffsets = arguments.containsKey('reminderOffsets') && arguments['reminderOffsets'] != null
          ? _parseReminderOffsets(arguments)
          : (existing?.reminderOffsets ?? const <int>[]);
      final now = context.clock().toUtc();
      final recurring = FinanceRecurring(
        id: existing?.id ?? const Uuid().v4(),
        name: name,
        direction: direction,
        accountId: account.id,
        currency: account.currency,
        amountMode: amountMode,
        fixedAmountMinor: fixedAmountMinor,
        categoryId: categoryId,
        payee: payee,
        schedule: schedule,
        posting: posting,
        reminderOffsets: reminderOffsets,
        startDate: startDate,
        active: active,
        notes: notes,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      try {
        await context.repository.saveFinanceRecurring(recurring, today: context.today);
      } on ArgumentError catch (error) {
        throw McpException.invalidParams(_argumentMessage(error));
      }
      await _runRecurringMaintenance(context, now);
      final persisted = await _requireRecurring(context, recurring.id);
      final json = _recurringJson(persisted);
      return {'created': existing == null, 'updated': existing != null, 'id': persisted.id, 'template': json};
    });
  }

  /// Mirrors the app-open maintenance for an MCP write: materialise the rolling
  /// horizon (including any backdated catch-up occurrence) and post automatic
  /// dues with the same statuses/flags as the app.
  Future<void> _runRecurringMaintenance(McpToolContext context, DateTime now) async {
    try {
      await context.repository.generateFinanceOccurrencesForMaintenance(today: context.today, now: now);
      await context.repository.autoPostDueFinanceOccurrences(today: context.today, now: now);
    } on Object {
      // Best effort: the next app open retries the same maintenance.
    }
  }

  Future<Map<String, Object?>> _payObligation(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final occurrenceId = McpArguments.string(arguments, 'occurrenceId', maxLength: 128);
      final occurrence = await context.repository.readFinanceOccurrence(occurrenceId);
      if (occurrence == null) throw McpException.invalidParams('Unknown occurrenceId: $occurrenceId');
      if (occurrence.status != FinanceOccurrenceStatus.upcoming) {
        throw McpException.invalidParams(
          'Only upcoming obligations can be paid (status: ${occurrence.status.storage})',
        );
      }
      final template = await context.repository.readFinanceRecurringById(occurrence.recurringId);
      if (template == null) throw const McpException.invalidParams('Obligation template not found');
      if (arguments.containsKey('accountId') && arguments['accountId'] != null) {
        final accountId = McpArguments.string(arguments, 'accountId', maxLength: 128);
        if (accountId != template.accountId) {
          throw const McpException.invalidParams('accountId must match the template account');
        }
        await _requireAccount(context, accountId);
      }
      int amountMinor;
      if (arguments.containsKey('amount') && arguments['amount'] != null) {
        final raw = McpArguments.string(arguments, 'amount', maxLength: 64);
        amountMinor = _parsePositiveMoney(raw, template.currency, 'amount');
      } else if (occurrence.amountMinor != null) {
        amountMinor = occurrence.amountMinor!;
      } else {
        throw const McpException.invalidParams('amount is required for a variable obligation');
      }
      final date = arguments.containsKey('date') && arguments['date'] != null
          ? McpArguments.date(arguments, 'date')
          : context.today;
      final note = arguments.containsKey('note')
          ? McpArguments.nullableString(arguments, 'note', maxLength: 2000)
          : null;
      String transactionId;
      try {
        transactionId = await context.repository.payFinanceOccurrence(
          occurrenceId: occurrenceId,
          amountMinor: amountMinor,
          paidOn: date,
          note: note,
        );
      } on StateError catch (error) {
        throw McpException.invalidParams(error.message);
      } on ArgumentError catch (error) {
        throw McpException.invalidParams(_argumentMessage(error));
      }
      final updated = await context.repository.readFinanceOccurrence(occurrenceId);
      final transaction = await context.repository.readFinanceTransaction(transactionId);
      final balance = await context.repository.financeAccountBalance(template.accountId);
      return {
        'paid': true,
        'occurrenceId': occurrenceId,
        'transactionId': transactionId,
        'occurrence': updated == null
            ? null
            : _occurrenceJson(updated, today: context.today, templateName: template.name),
        'transaction': transaction == null ? null : _transactionJson(transaction),
        'balanceMinor': balance,
        'currency': template.currency,
      };
    });
  }

  Future<Map<String, Object?>> _skipObligation(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final occurrenceId = McpArguments.string(arguments, 'occurrenceId', maxLength: 128);
      final occurrence = await context.repository.readFinanceOccurrence(occurrenceId);
      if (occurrence == null) throw McpException.invalidParams('Unknown occurrenceId: $occurrenceId');
      if (occurrence.status != FinanceOccurrenceStatus.upcoming) {
        throw McpException.invalidParams(
          'Only upcoming obligations can be skipped (status: ${occurrence.status.storage})',
        );
      }
      try {
        await context.repository.skipFinanceOccurrence(occurrenceId);
      } on StateError catch (error) {
        throw McpException.invalidParams(error.message);
      }
      final updated = await context.repository.readFinanceOccurrence(occurrenceId);
      return {
        'skipped': true,
        'occurrenceId': occurrenceId,
        'occurrence': updated == null
            ? null
            : _occurrenceJson(updated, today: context.today, templateName: null),
      };
    });
  }

  Future<FinanceAccount> _requireAccount(McpToolContext context, String id) async {
    final account = await context.repository.readFinanceAccount(id);
    if (account == null || account.deletedAt != null) {
      throw McpException.invalidParams('Unknown accountId: $id');
    }
    return account;
  }

  Future<FinanceRecurring> _requireRecurring(McpToolContext context, String id) async {
    final recurring = await context.repository.readFinanceRecurringById(id);
    if (recurring == null || recurring.deletedAt != null) {
      throw McpException.invalidParams('Unknown recurringId: $id');
    }
    return recurring;
  }

  Future<String?> _resolveCategoryId(
    McpToolContext context,
    Map<String, Object?> arguments,
    FinanceDirection direction, {
    String? existing,
  }) async {
    if (!arguments.containsKey('categoryId')) return existing;
    final raw = McpArguments.nullableString(arguments, 'categoryId', maxLength: 128);
    if (raw == null || raw.isEmpty) return null;
    final categories = await context.repository.readFinanceCategories(includeArchived: true);
    FinanceCategory? found;
    for (final category in categories) {
      if (category.id == raw) {
        found = category;
        break;
      }
    }
    if (found == null || found.deletedAt != null) {
      throw McpException.invalidParams('Unknown categoryId: $raw');
    }
    if (found.archivedAt != null) {
      throw McpException.invalidParams('Category is archived: $raw');
    }
    if (found.direction != direction) {
      throw const McpException.invalidParams('categoryId does not match direction');
    }
    return found.id;
  }

  RecurrenceRule _resolveRule(Map<String, Object?> arguments, LocalDate anchor, RecurrenceRule? existing) {
    final hasNested = arguments.containsKey('recurrence') && arguments['recurrence'] != null;
    const flatKeys = ['repeat', 'interval', 'anchorDay', 'weekday', 'weekdays', 'closeDate'];
    final hasFlat = flatKeys.any((key) => arguments.containsKey(key) && arguments[key] != null);
    if (hasNested && hasFlat) {
      throw const McpException.invalidParams('Provide either recurrence or repeat fields, not both');
    }
    if (hasNested) {
      var raw = arguments['recurrence'];
      if (raw is String) {
        try {
          raw = jsonDecode(raw);
        } on FormatException {
          throw const McpException.invalidParams('recurrence must be a JSON object');
        }
      }
      if (raw is! Map) throw const McpException.invalidParams('recurrence must be an object');
      try {
        final rule = RecurrenceRule.fromJson(Map<String, Object?>.from(raw));
        _validateRule(rule, anchor);
        return rule;
      } on FormatException catch (error) {
        throw McpException.invalidParams(error.message.isEmpty ? 'Invalid recurrence' : error.message);
      } on TypeError {
        throw const McpException.invalidParams('Invalid recurrence');
      }
    }
    if (!hasFlat && existing != null) {
      _validateRule(existing, anchor);
      return existing;
    }
    final frequency = McpArguments.enumValue(
      arguments,
      'repeat',
      RecurrenceFrequency.values,
      fallback: existing?.frequency,
      optional: existing == null,
    );
    final interval = arguments.containsKey('interval') && arguments['interval'] != null
        ? McpArguments.integer(arguments, 'interval', min: 1)
        : (existing?.interval ?? 1);
    final hasWeekday = arguments.containsKey('weekday') && arguments['weekday'] != null;
    final hasWeekdays = arguments.containsKey('weekdays') && arguments['weekdays'] != null;
    if (hasWeekday && hasWeekdays) {
      throw const McpException.invalidParams('Provide either weekday or weekdays, not both');
    }
    Set<int> weekdays;
    if (frequency == RecurrenceFrequency.weekly) {
      if (hasWeekdays) {
        weekdays = _parseWeekdays(arguments);
      } else if (hasWeekday) {
        weekdays = {McpArguments.integer(arguments, 'weekday', min: 1, max: 7)};
      } else if (existing != null &&
          existing.frequency == RecurrenceFrequency.weekly &&
          existing.weekdays.isNotEmpty) {
        weekdays = {...existing.weekdays};
      } else {
        weekdays = {anchor.weekday};
      }
    } else {
      if (hasWeekday || hasWeekdays) {
        throw const McpException.invalidParams('weekday only applies to a weekly recurrence');
      }
      weekdays = const <int>{};
    }
    int? monthDay;
    if (arguments.containsKey('anchorDay')) {
      final day = McpArguments.nullableInt(arguments, 'anchorDay', min: -31, max: 31);
      if (day == 0) throw const McpException.invalidParams('anchorDay must not be zero');
      if (day != null &&
          frequency != RecurrenceFrequency.monthly &&
          frequency != RecurrenceFrequency.yearly) {
        throw const McpException.invalidParams('anchorDay only applies to a monthly or yearly recurrence');
      }
      monthDay = day;
    } else if (frequency == RecurrenceFrequency.monthly || frequency == RecurrenceFrequency.yearly) {
      monthDay = existing != null && existing.frequency == frequency ? existing.monthDay : null;
    }
    final LocalDate? until;
    if (arguments.containsKey('closeDate')) {
      until = McpArguments.nullableDate(arguments, 'closeDate');
    } else {
      until = existing?.until;
    }
    final preserve = existing != null && existing.frequency == frequency;
    final rule = RecurrenceRule(
      frequency: frequency,
      interval: interval,
      weekdays: weekdays,
      monthDay: monthDay,
      until: until,
      count: preserve ? existing.count : null,
      skipDates: preserve ? existing.skipDates : const <LocalDate>{},
      overrides: preserve ? existing.overrides : const <RecurrenceOverride>[],
      ordinalWeekdays: preserve ? existing.ordinalWeekdays : const <WeekdayOrdinal>[],
      setPositions: preserve ? existing.setPositions : const <int>[],
    );
    _validateRule(rule, anchor);
    return rule;
  }

  void _validateRule(RecurrenceRule rule, LocalDate anchor) {
    if (rule.monthDay != null && (rule.monthDay == 0 || rule.monthDay! < -31 || rule.monthDay! > 31)) {
      throw const McpException.invalidParams('anchorDay must be between -31 and 31 and not zero');
    }
    if (rule.interval < 1) throw const McpException.invalidParams('interval must be at least 1');
    final until = rule.until;
    if (until != null && until.isBefore(anchor)) {
      throw const McpException.invalidParams('closeDate must not be before startDate');
    }
  }

  Set<int> _parseWeekdays(Map<String, Object?> arguments) {
    final values = McpArguments.list(arguments, 'weekdays');
    if (values.isEmpty) {
      throw const McpException.invalidParams('weekdays must contain at least one ISO weekday');
    }
    final weekdays = <int>{};
    for (final value in values) {
      if (value is! int || value < 1 || value > 7) {
        throw const McpException.invalidParams('weekdays must contain ISO weekdays 1..7');
      }
      weekdays.add(value);
    }
    return weekdays;
  }

  FinanceWindow _resolveWindow(Map<String, Object?> arguments, FinanceWindow? existing) {
    final hasWindowMode = arguments.containsKey('windowMode') && arguments['windowMode'] != null;
    final hasDay = arguments.containsKey('day') && arguments['day'] != null;
    final hasDays = arguments.containsKey('days') && arguments['days'] != null;
    if (!hasWindowMode && !hasDay && !hasDays) {
      return existing ?? const FinanceWindow.none();
    }
    FinanceWindowMode mode;
    if (hasWindowMode) {
      final raw = McpArguments.string(arguments, 'windowMode');
      FinanceWindowMode? matched;
      for (final candidate in FinanceWindowMode.values) {
        if (candidate.name == raw) matched = candidate;
      }
      if (matched == null) throw McpException.invalidParams('Unknown windowMode: $raw');
      mode = matched;
    } else if (hasDay) {
      mode = FinanceWindowMode.dayOfMonth;
    } else {
      mode = FinanceWindowMode.daysAfter;
    }
    switch (mode) {
      case FinanceWindowMode.none:
        if (hasDay || hasDays) {
          throw const McpException.invalidParams('A none window carries no day or days');
        }
        return const FinanceWindow.none();
      case FinanceWindowMode.dayOfMonth:
        if (hasDays) throw const McpException.invalidParams('A dayOfMonth window carries no days');
        if (!hasDay) {
          if (existing?.mode == FinanceWindowMode.dayOfMonth && existing?.payByDay != null) {
            return existing!;
          }
          throw const McpException.invalidParams('day is required for a dayOfMonth window');
        }
        return FinanceWindow.dayOfMonth(McpArguments.integer(arguments, 'day', min: 1, max: 31));
      case FinanceWindowMode.daysAfter:
        if (hasDay) throw const McpException.invalidParams('A daysAfter window carries no day');
        if (!hasDays) {
          if (existing?.mode == FinanceWindowMode.daysAfter && existing?.windowDays != null) {
            return existing!;
          }
          throw const McpException.invalidParams('days is required for a daysAfter window');
        }
        return FinanceWindow.daysAfter(McpArguments.integer(arguments, 'days', min: 1, max: 365));
    }
  }

  List<int> _parseReminderOffsets(Map<String, Object?> arguments) {
    final values = McpArguments.list(arguments, 'reminderOffsets');
    final offsets = <int>{};
    for (final value in values) {
      if (value is! int || value < 0 || value > 365) {
        throw const McpException.invalidParams('reminderOffsets must contain days between 0 and 365');
      }
      offsets.add(value);
    }
    final sorted = offsets.toList()..sort();
    return sorted;
  }

  Set<FinanceOccurrenceStatus>? _parseStatusFilter(Map<String, Object?> arguments) {
    final hasStatus = arguments.containsKey('status') && arguments['status'] != null;
    final hasStatuses = arguments.containsKey('statuses') && arguments['statuses'] != null;
    if (hasStatus && hasStatuses) {
      throw const McpException.invalidParams('Provide either status or statuses, not both');
    }
    if (hasStatus) {
      return {_parseStatus(McpArguments.string(arguments, 'status'))};
    }
    if (!hasStatuses) return null;
    final values = McpArguments.list(arguments, 'statuses');
    if (values.isEmpty) return null;
    final statuses = <FinanceOccurrenceStatus>{};
    for (final value in values) {
      if (value is! String || value.trim().isEmpty) {
        throw const McpException.invalidParams('statuses must contain non-empty strings');
      }
      statuses.add(_parseStatus(value.trim()));
    }
    return statuses;
  }

  FinanceOccurrenceStatus _parseStatus(String value) {
    for (final status in FinanceOccurrenceStatus.values) {
      if (status.storage == value || status.name == value) return status;
    }
    throw McpException.invalidParams('Unknown status: $value');
  }

  String? _optionalCurrency(Map<String, Object?> arguments, String name) {
    if (!arguments.containsKey(name) || arguments[name] == null) return null;
    final raw = McpArguments.string(arguments, name, maxLength: 5);
    return _parseCurrency(raw, name);
  }

  String _parseCurrency(String raw, String name) {
    final value = raw.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3,5}$').hasMatch(value)) {
      throw McpException.invalidParams('$name must be a currency or asset code');
    }
    return value;
  }

  int _parseMoney(String raw, String currency, String field) {
    try {
      return Money.parse(raw, currency: currency).minor;
    } on FormatException {
      throw McpException.invalidParams('$field is not a valid amount');
    }
  }

  int _parsePositiveMoney(String raw, String currency, String field) {
    final minor = _parseMoney(raw, currency, field);
    if (minor <= 0) throw McpException.invalidParams('$field must be greater than zero');
    return minor;
  }

  String _argumentMessage(ArgumentError error) {
    final message = error.message;
    return message == null || '$message'.isEmpty ? '$error' : '$message';
  }

  Map<String, Object?> _accountJson(FinanceAccount account, {required int balanceMinor}) => {
    'id': account.id,
    'name': account.name,
    'kind': account.kind.name,
    'currency': account.currency,
    'openingBalanceMinor': account.openingBalanceMinor,
    'openingDate': account.openingDate.iso,
    'institution': account.institution,
    'icon': account.icon,
    'colorValue': account.colorValue,
    'position': account.position,
    'notes': account.notes,
    'creditLimitMinor': account.creditLimitMinor,
    'statementDay': account.statementDay,
    'paymentDays': account.paymentDays,
    'walletAddress': account.walletAddress,
    'walletNetwork': account.walletNetwork,
    'archived': account.isArchived,
    'archivedAt': account.archivedAt?.toUtc().toIso8601String(),
    'balanceMinor': balanceMinor,
    'createdAt': account.createdAt.toUtc().toIso8601String(),
    'updatedAt': account.updatedAt.toUtc().toIso8601String(),
  };

  Map<String, Object?> _transactionJson(FinanceTransaction transaction) => {
    'id': transaction.id,
    'accountId': transaction.accountId,
    'date': transaction.date.iso,
    'direction': transaction.direction.name,
    'amountMinor': transaction.amountMinor,
    'currency': transaction.currency,
    'categoryId': transaction.categoryId,
    'payee': transaction.payee,
    'notes': transaction.notes,
    'recurringId': transaction.recurringId,
    'occurrenceDate': transaction.occurrenceDate?.iso,
    'transferGroupId': transaction.transferGroupId,
    'postedLate': transaction.postedLate,
    'fx': transaction.fx == null
        ? null
        : {
            'rateText': transaction.fx!.rateText,
            'rateDate': transaction.fx!.rateDate?.iso,
            'source': transaction.fx!.source,
            'convertedMinor': transaction.fx!.convertedMinor,
            'displayCurrency': transaction.fx!.displayCurrency,
          },
    'createdAt': transaction.createdAt.toUtc().toIso8601String(),
    'updatedAt': transaction.updatedAt.toUtc().toIso8601String(),
  };

  Map<String, Object?> _recurringJson(FinanceRecurring template) {
    final rule = template.schedule.recurrence;
    final window = template.schedule.window;
    final windowJson = <String, Object?>{
      'mode': window.mode.name,
      'day': window.payByDay,
      'days': window.windowDays,
    };
    return {
      'id': template.id,
      'name': template.name,
      'direction': template.direction.name,
      'accountId': template.accountId,
      'currency': template.currency,
      'amountMode': template.amountMode.storage,
      'amountMinor': template.fixedAmountMinor,
      'categoryId': template.categoryId,
      'payee': template.payee,
      'notes': template.notes,
      'active': template.active,
      'startDate': template.startDate.iso,
      'postingMode': template.posting.storage,
      'posting': template.posting.storage,
      'windowMode': window.mode.name,
      'windowDay': window.payByDay,
      'windowDays': window.windowDays,
      'recurrence': rule.toJson(),
      'window': windowJson,
      'schedule': {
        'anchor': template.schedule.anchor.iso,
        'startDate': template.startDate.iso,
        'recurrence': rule.toJson(),
        'window': windowJson,
      },
      'reminderOffsets': template.reminderOffsets,
      'createdAt': template.createdAt.toUtc().toIso8601String(),
      'updatedAt': template.updatedAt.toUtc().toIso8601String(),
    };
  }

  Map<String, Object?> _occurrenceJson(
    FinanceOccurrence occurrence, {
    required LocalDate today,
    String? templateName,
  }) => {
    'id': occurrence.id,
    'recurringId': occurrence.recurringId,
    'templateName': templateName,
    'occurrenceDate': occurrence.occurrenceDate.iso,
    'dueDate': occurrence.dueDate.iso,
    'windowEnd': occurrence.windowEnd.iso,
    'status': occurrence.status.storage,
    'amountMinor': occurrence.amountMinor,
    'paidAt': occurrence.paidAt?.toUtc().toIso8601String(),
    'transactionId': occurrence.transactionId,
    'note': occurrence.note,
    'overdue': occurrence.status == FinanceOccurrenceStatus.upcoming && today.isAfter(occurrence.windowEnd),
    'createdAt': occurrence.createdAt.toUtc().toIso8601String(),
    'updatedAt': occurrence.updatedAt.toUtc().toIso8601String(),
  };
}
