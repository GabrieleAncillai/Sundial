import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../data/shopping_appearance.dart';
import '../../models/home_item.dart';
import '../../models/home_purchase.dart';
import '../../models/home_reference.dart';
import '../../models/maintenance_log.dart';
import '../../models/shopping_item.dart';
import 'mcp_errors.dart';
import 'mcp_tool_context.dart';
import 'mcp_tool_schema.dart';
import 'mcp_validation.dart';

/// Household inventory, shopping and maintenance tools.
///
/// The module validates intent and delegates every write to the same
/// repository the Home screens use. No tool talks to Drift directly.
class McpHomeTools implements McpToolModule {
  const McpHomeTools();

  static const _idDescription = 'Existing row id.';
  static const _purchaseReadLimit = 10000;

  static const _homeContextProperty = <String, Object?>{
    'type': 'string',
    'minLength': 1,
    'maxLength': 128,
    'description': 'Home context id. Required when more than one Home context exists.',
  };

  static const _queryProperty = <String, Object?>{
    'type': 'string',
    'maxLength': 200,
    'description': 'Case-insensitive text filter.',
  };

  static const _nameProperty = <String, Object?>{'type': 'string', 'minLength': 1, 'maxLength': 200};

  static const _packSizeProperty = <String, Object?>{'type': 'string', 'maxLength': 200};
  static const _noteProperty = <String, Object?>{'type': 'string', 'maxLength': 5000};

  static const _nullableIdProperty = <String, Object?>{
    'type': ['string', 'null'],
    'maxLength': 128,
    'description': 'Existing reference id, or null to clear it.',
  };

  static const _nullableColorProperty = <String, Object?>{
    'type': ['integer', 'null'],
    'minimum': 0,
    'maximum': 0xFFFFFFFF,
    'description': 'ARGB color integer, or null to clear it.',
  };

  static const _dateProperty = <String, Object?>{'type': 'string', 'description': 'YYYY-MM-DD'};
  static const _nullableDateProperty = <String, Object?>{
    'type': ['string', 'null'],
    'description': 'YYYY-MM-DD, or null to clear it.',
  };

  static const _calendarEventProperty = <String, Object?>{
    'type': 'object',
    'additionalProperties': false,
    'description': 'Optional done event recorded on the service date.',
    'properties': {
      'title': {'type': 'string', 'minLength': 1, 'maxLength': 500},
      'notes': {'type': 'string', 'maxLength': 5000},
      'allDay': {'type': 'boolean', 'default': false},
      'startMinute': {'type': 'integer', 'minimum': 0, 'maximum': 1439},
      'durationMinutes': {'type': 'integer', 'minimum': 1, 'maximum': 1440},
    },
  };

  @override
  List<Map<String, Object?>> tools() => [
    mcpToolDefinition(
      'home.shopping',
      'Shopping lines for one Home or every Home, with optional checked lines and text search.',
      _withPagination({
        'contextId': _homeContextProperty,
        'includeChecked': {'type': 'boolean', 'default': false},
        'query': _queryProperty,
      }),
      idempotent: true,
    ),
    mcpToolDefinition(
      'home.shopping_add',
      'Add a shopping line. With exactly one Home it is chosen automatically; '
          'with several Homes, contextId is required.',
      {
        'contextId': _homeContextProperty,
        'name': _nameProperty,
        'quantity': {'type': 'number', 'exclusiveMinimum': 0, 'default': 1},
        'unitId': _nullableIdProperty,
        'packSize': _packSizeProperty,
        'note': _noteProperty,
        'homeItemId': _nullableIdProperty,
        'categoryId': _nullableIdProperty,
        'icon': {'type': 'string', 'minLength': 1, 'maxLength': 100, 'description': 'SundialIcons key.'},
        'color': _nullableColorProperty,
        'position': {'type': 'integer', 'minimum': 0},
      },
      required: const ['name'],
      write: true,
    ),
    mcpToolDefinition(
      'home.shopping_update',
      'Patch a shopping line. A linked inventory variant must belong to the same Home.',
      {
        'shoppingItemId': {'type': 'string', 'minLength': 1, 'maxLength': 128, 'description': _idDescription},
        'name': _nameProperty,
        'quantity': {'type': 'number', 'exclusiveMinimum': 0},
        'unitId': _nullableIdProperty,
        'packSize': _packSizeProperty,
        'note': _noteProperty,
        'homeItemId': _nullableIdProperty,
        'categoryId': _nullableIdProperty,
        'icon': {'type': 'string', 'minLength': 1, 'maxLength': 100, 'description': 'SundialIcons key.'},
        'color': _nullableColorProperty,
      },
      required: const ['shoppingItemId'],
      write: true,
    ),
    mcpToolDefinition(
      'home.shopping_check',
      'Check or uncheck a shopping line. A linked line adjusts that exact inventory variant and its purchase history.',
      {
        'shoppingItemId': {'type': 'string', 'minLength': 1, 'maxLength': 128, 'description': _idDescription},
        'checked': {'type': 'boolean'},
      },
      required: const ['shoppingItemId', 'checked'],
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'home.shopping_delete',
      'Soft-delete a shopping line after confirming it exists.',
      {
        'shoppingItemId': {'type': 'string', 'minLength': 1, 'maxLength': 128, 'description': _idDescription},
      },
      required: const ['shoppingItemId'],
      write: true,
      destructive: true,
    ),
    mcpToolDefinition(
      'home.shopping_move',
      'Move a line by a signed number of positions inside the shopping list.',
      {
        'shoppingItemId': {'type': 'string', 'minLength': 1, 'maxLength': 128, 'description': _idDescription},
        'delta': {
          'type': 'integer',
          'minimum': -100,
          'maximum': 100,
          'description': 'Negative moves up, positive moves down.',
        },
      },
      required: const ['shoppingItemId', 'delta'],
      write: true,
    ),
    mcpToolDefinition(
      'home.shopping_clear',
      'Delete every checked shopping line, optionally limited to one Home.',
      {'contextId': _homeContextProperty},
      write: true,
      destructive: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'home.inventory',
      'Inventory variants for one Home or every Home, with optional low-stock and text filters.',
      _withPagination({
        'contextId': _homeContextProperty,
        'lowStock': {'type': 'boolean', 'default': false},
        'query': _queryProperty,
      }),
      idempotent: true,
    ),
    mcpToolDefinition(
      'home.inventory_adjust',
      'Apply a signed stock adjustment. Positive deltas also add a purchase row.',
      {
        'homeItemId': {'type': 'string', 'minLength': 1, 'maxLength': 128, 'description': _idDescription},
        'delta': {'type': 'number', 'description': 'Signed quantity, non-zero.'},
        'note': _noteProperty,
      },
      required: const ['homeItemId', 'delta'],
      write: true,
    ),
    mcpToolDefinition(
      'home.inventory_save',
      'Create an inventory variant or patch an existing one. Omit homeItemId to create a UUID row. '
          'Product-level fields are never propagated to sibling variants.',
      {
        'homeItemId': {
          'type': 'string',
          'maxLength': 128,
          'description': 'Existing row id. Omit to create a row with a new UUID.',
        },
        'contextId': _homeContextProperty,
        'name': _nameProperty,
        'description': {'type': 'string', 'maxLength': 5000},
        'icon': {'type': 'string', 'minLength': 1, 'maxLength': 100},
        'color': _nullableColorProperty,
        'catalogId': _nullableIdProperty,
        'categoryId': _nullableIdProperty,
        'unitId': _nullableIdProperty,
        'locationIds': {
          'type': ['array', 'null'],
          'uniqueItems': true,
          'items': {'type': 'string', 'minLength': 1, 'maxLength': 128},
        },
        'quantity': {'type': 'number', 'minimum': 0},
        'packSize': _packSizeProperty,
        'minQuantity': {
          'type': ['number', 'null'],
          'minimum': 0,
        },
        'expiresAt': _nullableDateProperty,
        'notes': _noteProperty,
      },
      write: true,
    ),
    mcpToolDefinition(
      'home.inventory_archive',
      'Archive one inventory variant. Its shopping links are detached by the repository.',
      {
        'homeItemId': {'type': 'string', 'minLength': 1, 'maxLength': 128, 'description': _idDescription},
      },
      required: const ['homeItemId'],
      write: true,
      destructive: true,
    ),
    mcpToolDefinition(
      'home.purchases',
      'Purchase history for one inventory variant, newest first.',
      {
        'homeItemId': {
          'type': 'string',
          'minLength': 1,
          'maxLength': 128,
          'description': 'Inventory variant id.',
        },
        ...mcpPaginationProperties,
      },
      required: const ['homeItemId'],
      idempotent: true,
    ),
    mcpToolDefinition(
      'home.references',
      'Household categories, locations and units with their ids, paged as one collection.',
      _withPagination(),
      idempotent: true,
    ),
    mcpToolDefinition(
      'maintenance.log',
      'Record a service on a Home maintenance entry. Backdating is allowed; future service dates are not.',
      {
        'entryId': {
          'type': 'string',
          'minLength': 1,
          'maxLength': 128,
          'description': 'Maintenance entry id.',
        },
        'performedOn': {
          'type': 'string',
          'description': 'Service date, YYYY-MM-DD. Defaults to today in the device timezone.',
        },
        'note': _noteProperty,
        'durationMinutes': {'type': 'integer', 'minimum': 1, 'maximum': 1440},
        'calendarEvent': _calendarEventProperty,
      },
      required: const ['entryId'],
      write: true,
    ),
    mcpToolDefinition(
      'maintenance.reschedule',
      'Move the next due date of a Home maintenance entry without recording a service.',
      {
        'entryId': {
          'type': 'string',
          'minLength': 1,
          'maxLength': 128,
          'description': 'Maintenance entry id.',
        },
        'nextDue': _dateProperty,
      },
      required: const ['entryId', 'nextDue'],
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'maintenance.history',
      'Recorded services for one Home maintenance entry, newest performed date first.',
      {
        'entryId': {
          'type': 'string',
          'minLength': 1,
          'maxLength': 128,
          'description': 'Maintenance entry id.',
        },
        ...mcpPaginationProperties,
      },
      required: const ['entryId'],
      idempotent: true,
    ),
  ];

  static Map<String, Object?> _withPagination([Map<String, Object?> properties = const {}]) => {
    ...properties,
    ...mcpPaginationProperties,
  };

  @override
  Map<String, McpToolHandler> handlers() => {
    'home.shopping': _listShopping,
    'home.shopping_add': _addShopping,
    'home.shopping_update': _updateShopping,
    'home.shopping_check': _checkShopping,
    'home.shopping_delete': _deleteShopping,
    'home.shopping_move': _moveShopping,
    'home.shopping_clear': _clearShopping,
    'home.inventory': _listInventory,
    'home.inventory_adjust': _adjustInventory,
    'home.inventory_save': _saveInventory,
    'home.inventory_archive': _archiveInventory,
    'home.purchases': _listPurchases,
    'home.references': _listReferences,
    'maintenance.log': _logMaintenance,
    'maintenance.reschedule': _rescheduleMaintenance,
    'maintenance.history': _maintenanceHistory,
  };

  Future<Map<String, Object?>> _listShopping(McpToolContext context, Map<String, Object?> arguments) async {
    final contextId = _optionalId(arguments, 'contextId');
    if (contextId != null) await _requireHomeContext(context, contextId);
    final includeChecked = McpArguments.boolean(arguments, 'includeChecked', optional: true);
    final query = _query(arguments);
    final items = (await context.repository.watchShoppingItems().first)
        .where((item) => contextId == null || item.contextId == contextId)
        .where((item) => includeChecked || !item.checked)
        .where((item) => _matches(query, [item.name, item.note, item.category, item.unit]))
        .toList();
    final page = McpPagination.page(
      items,
      arguments,
      fingerprint: McpPagination.fingerprint('home.shopping', arguments),
    );
    return {
      'items': [for (final item in page.items) _shoppingJson(item)],
      'total': items.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _addShopping(McpToolContext context, Map<String, Object?> arguments) async {
    final homeId = await _newLineHome(context, _optionalId(arguments, 'contextId'));
    final name = McpArguments.string(arguments, 'name', maxLength: 200);
    final quantity = arguments.containsKey('quantity') ? _positiveQuantity(arguments, 'quantity') : 1.0;
    final linkedId = _optionalId(arguments, 'homeItemId');
    final linked = linkedId == null ? null : await _requireHomeItem(context, linkedId);
    if (linked != null) _requireSameHome(linked, homeId);
    final categoryId = _optionalId(arguments, 'categoryId');
    if (categoryId != null) await _requireCategory(context, categoryId);
    final unitId = _optionalId(arguments, 'unitId');
    final unit = unitId == null ? null : await _requireUnit(context, unitId);
    final position = McpArguments.integer(arguments, 'position', fallback: 0, min: 0);
    final id = const Uuid().v4();
    final item = ShoppingItem(
      id: id,
      contextId: homeId,
      name: name,
      quantity: quantity,
      unit: unit?.name ?? linked?.unit ?? '',
      packSize: _text(arguments, 'packSize', fallback: linked?.packSize ?? '', maxLength: 200),
      note: _text(arguments, 'note', fallback: '', maxLength: 5000),
      homeItemId: linked?.id,
      categoryId: categoryId,
      icon: arguments.containsKey('icon')
          ? McpArguments.string(arguments, 'icon', maxLength: 100)
          : linked?.icon ?? defaultShoppingIcon,
      colorValue: _optionalColor(arguments, 'color', linked?.colorValue),
      position: position,
    );
    return context.write(() async {
      await context.repository.saveShoppingItem(item);
      return _shoppingJson(await _readPersistedShopping(context, id));
    });
  }

  Future<Map<String, Object?>> _updateShopping(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'shoppingItemId', maxLength: 128);
    final existing = await _requireShoppingItem(context, id);
    final linkedId = _patchedId(arguments, 'homeItemId', existing.homeItemId);
    final linked = linkedId == null ? null : await _requireHomeItem(context, linkedId);
    if (linked != null) _requireSameHome(linked, existing.contextId);
    final categoryId = _patchedId(arguments, 'categoryId', existing.categoryId);
    if (categoryId != null) await _requireCategory(context, categoryId);
    final unitId = _patchedId(arguments, 'unitId', null);
    final unitName = !arguments.containsKey('unitId')
        ? existing.unit
        : unitId == null
        ? ''
        : (await _requireUnit(context, unitId)).name;
    final name = arguments.containsKey('name')
        ? McpArguments.string(arguments, 'name', maxLength: 200)
        : existing.name;
    final quantity = arguments.containsKey('quantity')
        ? _positiveQuantity(arguments, 'quantity')
        : existing.quantity;
    final item = ShoppingItem(
      id: existing.id,
      contextId: existing.contextId,
      name: name,
      quantity: quantity,
      unit: unitName,
      packSize: _text(arguments, 'packSize', fallback: existing.packSize, maxLength: 200),
      checked: existing.checked,
      note: _text(arguments, 'note', fallback: existing.note, maxLength: 5000),
      homeItemId: linkedId,
      catalogId: existing.catalogId,
      category: categoryId == null
          ? (arguments.containsKey('categoryId') ? '' : existing.category)
          : existing.category,
      categoryId: categoryId,
      icon: arguments.containsKey('icon')
          ? McpArguments.string(arguments, 'icon', maxLength: 100)
          : existing.icon,
      colorValue: _optionalColor(arguments, 'color', existing.colorValue),
      position: existing.position,
    );
    return context.write(() async {
      await context.repository.saveShoppingItem(item);
      return _shoppingJson(await _readPersistedShopping(context, id));
    });
  }

  Future<Map<String, Object?>> _checkShopping(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'shoppingItemId', maxLength: 128);
    await _requireShoppingItem(context, id);
    final checked = McpArguments.boolean(arguments, 'checked');
    return context.write(() async {
      await context.repository.setShoppingChecked(id, checked);
      final persisted = await _readPersistedShopping(context, id);
      final linkedId = persisted.homeItemId;
      final linked = linkedId == null ? null : await _readHomeItem(context, linkedId);
      return {..._shoppingJson(persisted), if (linked != null) 'linkedHomeItem': _homeItemJson(linked)};
    });
  }

  Future<Map<String, Object?>> _deleteShopping(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'shoppingItemId', maxLength: 128);
    await _requireShoppingItem(context, id);
    return context.write(() async {
      await context.repository.deleteShoppingItem(id);
      if (await _readShoppingItem(context, id) != null) {
        throw StateError('Shopping item remained after deletion: $id');
      }
      return {'deleted': true, 'shoppingItemId': id};
    });
  }

  Future<Map<String, Object?>> _moveShopping(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'shoppingItemId', maxLength: 128);
    final existing = await _requireShoppingItem(context, id);
    final delta = McpArguments.integer(arguments, 'delta', min: -100, max: 100);
    if (delta == 0) throw const McpException.invalidParams('delta must not be zero');
    return context.write(() async {
      await context.repository.moveShoppingItem(id, delta);
      final persisted = await _readPersistedShopping(context, id);
      if (persisted.position == existing.position) {
        throw const McpException.invalidParams('The shopping line cannot move further in that direction');
      }
      return _shoppingJson(persisted);
    });
  }

  Future<Map<String, Object?>> _clearShopping(McpToolContext context, Map<String, Object?> arguments) async {
    final contextId = _optionalId(arguments, 'contextId');
    if (contextId != null) await _requireHomeContext(context, contextId);
    return context.write(() async {
      final before = (await context.repository.watchShoppingItems().first)
          .where((item) => item.checked && (contextId == null || item.contextId == contextId))
          .length;
      await context.repository.clearCheckedShopping(contextId: contextId);
      final after = (await context.repository.watchShoppingItems().first)
          .where((item) => item.checked && (contextId == null || item.contextId == contextId))
          .length;
      if (after != 0) throw StateError('Checked shopping lines remain after clearing');
      return {'cleared': before, 'contextId': contextId};
    });
  }

  Future<Map<String, Object?>> _listInventory(McpToolContext context, Map<String, Object?> arguments) async {
    final contextId = _optionalId(arguments, 'contextId');
    if (contextId != null) await _requireHomeContext(context, contextId);
    final lowStock = McpArguments.boolean(arguments, 'lowStock', optional: true);
    final query = _query(arguments);
    final items = (await context.repository.watchHomeItems().first)
        .where((item) => contextId == null || item.contextId == contextId)
        .where((item) => !lowStock || item.isLowStock)
        .where((item) => _matches(query, _searchableHomeItem(item)))
        .toList();
    final page = McpPagination.page(
      items,
      arguments,
      fingerprint: McpPagination.fingerprint('home.inventory', arguments),
    );
    return {
      'items': [for (final item in page.items) _homeItemJson(item)],
      'total': items.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _adjustInventory(
    McpToolContext context,
    Map<String, Object?> arguments,
  ) async {
    final id = McpArguments.string(arguments, 'homeItemId', maxLength: 128);
    await _requireHomeItem(context, id);
    final delta = McpArguments.number(arguments, 'delta');
    if (delta == 0) throw const McpException.invalidParams('delta must not be zero');
    final note = _text(arguments, 'note', fallback: '', maxLength: 5000);
    return context.write(() async {
      await context.repository.adjustHomeQuantity(id, delta, note: note);
      return _homeItemJson(await _readPersistedHomeItem(context, id));
    });
  }

  Future<Map<String, Object?>> _saveInventory(McpToolContext context, Map<String, Object?> arguments) async {
    final requestedId = _optionalId(arguments, 'homeItemId');
    final existing = requestedId == null ? null : await _readHomeItem(context, requestedId);
    if (requestedId != null && existing == null) {
      throw McpException.invalidParams('Unknown homeItemId: $requestedId');
    }
    final requestedContext = _optionalId(arguments, 'contextId');
    String? contextId;
    if (existing == null) {
      if (requestedContext == null) {
        throw const McpException.invalidParams('contextId is required for a new home item');
      }
      await _requireHomeContext(context, requestedContext);
      contextId = requestedContext;
    } else {
      contextId = existing.contextId;
      if (requestedContext != null) {
        await _requireHomeContext(context, requestedContext);
        if (contextId != null && contextId != requestedContext) {
          throw const McpException.invalidParams('A home item cannot move between Home contexts');
        }
        contextId = requestedContext;
      }
    }
    final name = arguments.containsKey('name')
        ? McpArguments.string(arguments, 'name', maxLength: 200)
        : existing?.name;
    if (name == null) throw const McpException.invalidParams('name is required for a new home item');
    final categoryId = _patchedId(arguments, 'categoryId', existing?.categoryId);
    if (categoryId != null) await _requireCategory(context, categoryId);
    final unitId = _patchedId(arguments, 'unitId', existing?.unitId);
    final unit = unitId == null ? null : await _requireUnit(context, unitId);
    final locations = _patchedLocations(arguments, existing);
    for (final locationId in locations.ids) {
      await _requireLocation(context, locationId);
    }
    final quantity = arguments.containsKey('quantity')
        ? _nonNegativeQuantity(arguments, 'quantity')
        : existing?.quantity ?? 0;
    final minQuantity = arguments.containsKey('minQuantity')
        ? _nullableNonNegativeQuantity(arguments, 'minQuantity')
        : existing?.minimumStock;
    final expiresAt = arguments.containsKey('expiresAt')
        ? McpArguments.nullableDate(arguments, 'expiresAt')
        : existing?.expiresAt;
    final item = HomeItem(
      id: existing?.id ?? const Uuid().v4(),
      contextId: contextId,
      groupId: existing?.groupId,
      name: name,
      description: _text(arguments, 'description', fallback: existing?.description ?? '', maxLength: 5000),
      icon: arguments.containsKey('icon')
          ? McpArguments.string(arguments, 'icon', maxLength: 100)
          : existing?.icon ?? 'inventory',
      colorValue: _optionalColor(arguments, 'color', existing?.colorValue),
      catalogId: _patchedId(arguments, 'catalogId', existing?.catalogId),
      category: categoryId == null
          ? (arguments.containsKey('categoryId') ? '' : existing?.category ?? '')
          : existing?.category ?? '',
      categoryId: categoryId,
      location: locations.text,
      locationIds: locations.ids,
      quantity: quantity,
      unit: unit?.name ?? (unitId == null && arguments.containsKey('unitId') ? '' : existing?.unit ?? ''),
      unitId: unitId,
      packSize: _text(arguments, 'packSize', fallback: existing?.packSize ?? '', maxLength: 200),
      minQuantity: minQuantity,
      expiresAt: expiresAt,
      notes: _text(arguments, 'notes', fallback: existing?.notes ?? '', maxLength: 5000),
      lastPurchasedAt: existing?.lastPurchasedAt,
    );
    return context.write(() async {
      await context.repository.saveHomeItem(item, updateGroup: false);
      return _homeItemJson(await _readPersistedHomeItem(context, item.id));
    });
  }

  Future<Map<String, Object?>> _archiveInventory(
    McpToolContext context,
    Map<String, Object?> arguments,
  ) async {
    final id = McpArguments.string(arguments, 'homeItemId', maxLength: 128);
    await _requireHomeItem(context, id);
    return context.write(() async {
      await context.repository.archiveHomeItem(id);
      if (await _readHomeItem(context, id) != null) {
        throw StateError('Home item remained after archiving: $id');
      }
      return {'archived': true, 'homeItemId': id};
    });
  }

  Future<Map<String, Object?>> _listPurchases(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'homeItemId', maxLength: 128);
    await _requireHomeItem(context, id);
    final purchases = await context.repository.readPurchaseHistory(id, limit: _purchaseReadLimit);
    final page = McpPagination.page(
      purchases,
      arguments,
      fingerprint: McpPagination.fingerprint('home.purchases', arguments),
    );
    return {
      'homeItemId': id,
      'purchases': [for (final purchase in page.items) _purchaseJson(purchase)],
      'total': purchases.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _listReferences(McpToolContext context, Map<String, Object?> arguments) async {
    final categories = await context.repository.watchHomeCategories().first;
    final locations = await context.repository.watchHomeLocations().first;
    final units = await context.repository.watchHomeUnits().first;
    final entries = <Map<String, Object?>>[
      for (final category in categories) {..._categoryJson(category), 'kind': 'category'},
      for (final location in locations) {..._locationJson(location), 'kind': 'location'},
      for (final unit in units) {..._unitJson(unit), 'kind': 'unit'},
    ];
    final page = McpPagination.page(
      entries,
      arguments,
      fingerprint: McpPagination.fingerprint('home.references', arguments),
    );
    final pageCategories = <Map<String, Object?>>[];
    final pageLocations = <Map<String, Object?>>[];
    final pageUnits = <Map<String, Object?>>[];
    for (final entry in page.items) {
      final kind = entry['kind'];
      final value = Map<String, Object?>.from(entry)..remove('kind');
      if (kind == 'category') {
        pageCategories.add(value);
      } else if (kind == 'location') {
        pageLocations.add(value);
      } else {
        pageUnits.add(value);
      }
    }
    return {
      'categories': pageCategories,
      'locations': pageLocations,
      'units': pageUnits,
      'total': entries.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _logMaintenance(McpToolContext context, Map<String, Object?> arguments) async {
    final entry = await _requireMaintenanceEntry(
      context,
      McpArguments.string(arguments, 'entryId', maxLength: 128),
    );
    final performedOn = arguments.containsKey('performedOn')
        ? McpArguments.date(arguments, 'performedOn')
        : context.today;
    if (performedOn.isAfter(context.today)) {
      throw const McpException.invalidParams('performedOn cannot be in the future');
    }
    final note = _text(arguments, 'note', fallback: '', maxLength: 5000);
    final durationMinutes = _optionalInt(arguments, 'durationMinutes', min: 1, max: 1440);
    final event = _calendarEvent(context, entry, arguments, performedOn, durationMinutes);
    return context.write(() async {
      final next = await context.repository.logMaintenanceService(
        entryId: entry.id,
        performedOn: performedOn,
        note: note,
        durationMinutes: durationMinutes ?? event?.durationMinutes,
        calendarEvent: event?.entry,
      );
      if (next == null) {
        throw const McpException.invalidParams('The maintenance service could not be logged');
      }
      final persisted = await context.repository.readEntry(entry.id);
      if (persisted == null) throw StateError('Maintenance entry disappeared after logging: ${entry.id}');
      final logs = await context.repository.watchMaintenanceLogs(entry.id).first;
      final newest = logs.isEmpty
          ? null
          : ([...logs]..sort((a, b) => b.createdAt.compareTo(a.createdAt))).first;
      final eventRow = event == null ? null : await context.repository.readEntry(event.entry.id);
      if (event != null && eventRow == null) {
        throw StateError('Calendar event disappeared after logging: ${event.entry.id}');
      }
      return {
        'entryId': entry.id,
        'performedOn': performedOn.iso,
        'nextDue': next.iso,
        'entry': _entryJson(persisted),
        'log': newest == null ? null : _logJson(newest),
        if (eventRow != null) 'calendarEvent': _entryJson(eventRow),
      };
    });
  }

  Future<Map<String, Object?>> _rescheduleMaintenance(
    McpToolContext context,
    Map<String, Object?> arguments,
  ) async {
    final entry = await _requireMaintenanceEntry(
      context,
      McpArguments.string(arguments, 'entryId', maxLength: 128),
    );
    final nextDue = McpArguments.date(arguments, 'nextDue');
    return context.write(() async {
      final next = await context.repository.rescheduleMaintenance(entry.id, nextDue);
      if (next == null) {
        throw const McpException.invalidParams('The maintenance entry could not be rescheduled');
      }
      final persisted = await context.repository.readEntry(entry.id);
      if (persisted == null) {
        throw StateError('Maintenance entry disappeared after rescheduling: ${entry.id}');
      }
      if (persisted.date != nextDue) {
        throw StateError('Maintenance reschedule did not persist for ${entry.id}');
      }
      return {'entryId': entry.id, 'nextDue': next.iso, 'entry': _entryJson(persisted)};
    });
  }

  Future<Map<String, Object?>> _maintenanceHistory(
    McpToolContext context,
    Map<String, Object?> arguments,
  ) async {
    final entry = await _requireMaintenanceEntry(
      context,
      McpArguments.string(arguments, 'entryId', maxLength: 128),
    );
    final logs = await context.repository.watchMaintenanceLogs(entry.id).first;
    final page = McpPagination.page(
      logs,
      arguments,
      fingerprint: McpPagination.fingerprint('maintenance.history', arguments),
    );
    return {
      'entryId': entry.id,
      'nextDue': entry.date?.iso,
      'logs': [for (final log in page.items) _logJson(log)],
      'total': logs.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<void> _requireHomeContext(McpToolContext context, String id) async {
    final homes = await _homes(context);
    if (!homes.any((home) => home.id == id)) {
      throw McpException.invalidParams('Unknown Home contextId: $id');
    }
  }

  Future<String> _newLineHome(McpToolContext context, String? requested) async {
    if (requested != null) {
      await _requireHomeContext(context, requested);
      return requested;
    }
    final homes = await _homes(context);
    if (homes.isEmpty) throw const McpException.invalidParams('No Home context exists');
    if (homes.length > 1) {
      throw const McpException.invalidParams('contextId is required when multiple Home contexts exist');
    }
    return homes.single.id;
  }

  Future<List<PlannerContext>> _homes(McpToolContext context) =>
      context.repository.watchContexts(spaceId: 'home').first;

  Future<ShoppingItem?> _readShoppingItem(McpToolContext context, String id) async {
    for (final item in await context.repository.watchShoppingItems().first) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<ShoppingItem> _requireShoppingItem(McpToolContext context, String id) async {
    final item = await _readShoppingItem(context, id);
    if (item == null) throw McpException.invalidParams('Unknown shoppingItemId: $id');
    return item;
  }

  Future<ShoppingItem> _readPersistedShopping(McpToolContext context, String id) async {
    final item = await _readShoppingItem(context, id);
    if (item == null) throw StateError('Shopping item disappeared after saving: $id');
    return item;
  }

  Future<HomeItem?> _readHomeItem(McpToolContext context, String id) async {
    for (final item in await context.repository.watchHomeItems().first) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<HomeItem> _requireHomeItem(McpToolContext context, String id) async {
    final item = await _readHomeItem(context, id);
    if (item == null) throw McpException.invalidParams('Unknown homeItemId: $id');
    return item;
  }

  Future<HomeItem> _readPersistedHomeItem(McpToolContext context, String id) async {
    final item = await _readHomeItem(context, id);
    if (item == null) throw StateError('Home item disappeared after saving: $id');
    return item;
  }

  Future<HomeCategory> _requireCategory(McpToolContext context, String id) async {
    for (final category in await context.repository.watchHomeCategories().first) {
      if (category.id == id) return category;
    }
    throw McpException.invalidParams('Unknown categoryId: $id');
  }

  Future<HomeUnit> _requireUnit(McpToolContext context, String id) async {
    for (final unit in await context.repository.watchHomeUnits().first) {
      if (unit.id == id) return unit;
    }
    throw McpException.invalidParams('Unknown unitId: $id');
  }

  Future<HomeLocation> _requireLocation(McpToolContext context, String id) async {
    for (final location in await context.repository.watchHomeLocations().first) {
      if (location.id == id) return location;
    }
    throw McpException.invalidParams('Unknown locationId: $id');
  }

  Future<Entry> _requireMaintenanceEntry(McpToolContext context, String id) async {
    final entry = await context.repository.readEntry(id);
    if (entry == null || entry.deletedAt != null) {
      throw McpException.invalidParams('Unknown entryId: $id');
    }
    if (entry.spaceId != 'home' ||
        entry.repeatAfterCompletionDays == null ||
        entry.repeatAfterCompletionDays! <= 0) {
      throw const McpException.invalidParams('entryId is not a Home maintenance entry');
    }
    if (entry.readOnly) throw const McpException.invalidParams('This entry is read-only');
    return entry;
  }

  _CalendarEvent? _calendarEvent(
    McpToolContext context,
    Entry gadget,
    Map<String, Object?> arguments,
    LocalDate performedOn,
    int? durationMinutes,
  ) {
    final raw = arguments['calendarEvent'];
    if (raw == null) return null;
    if (raw is! Map) throw const McpException.invalidParams('calendarEvent must be an object');
    final eventArgs = Map<String, Object?>.from(raw);
    final allDay = McpArguments.boolean(eventArgs, 'allDay', optional: true);
    final hasStart = eventArgs.containsKey('startMinute') && eventArgs['startMinute'] != null;
    final hasDuration = eventArgs.containsKey('durationMinutes') && eventArgs['durationMinutes'] != null;
    if (allDay && (hasStart || hasDuration)) {
      throw const McpException.invalidParams('An all-day calendarEvent cannot carry times');
    }
    final title = eventArgs.containsKey('title')
        ? McpArguments.string(eventArgs, 'title', maxLength: 500)
        : '${gadget.title} service';
    final notes = _text(eventArgs, 'notes', fallback: '', maxLength: 5000);
    final duration = allDay
        ? null
        : hasDuration
        ? McpArguments.integer(eventArgs, 'durationMinutes', min: 1, max: 1440)
        : _defaultEventDuration(gadget, durationMinutes);
    final startMinute = allDay
        ? null
        : hasStart
        ? McpArguments.integer(eventArgs, 'startMinute', min: 0, max: 1439)
        : gadget.startMinute ?? 9 * 60;
    final now = context.clock().toUtc();
    final entry = Entry(
      id: const Uuid().v4(),
      spaceId: 'home',
      contextId: gadget.contextId,
      title: title,
      notes: notes,
      icon: gadget.icon,
      kind: EntryKind.event,
      date: performedOn,
      allDay: allDay,
      startMinute: startMinute,
      endMinute: allDay ? null : startMinute! + duration!,
      timeZone: allDay ? null : gadget.timeZone ?? context.deviceTimeZone(),
      status: EntryStatus.done,
      completedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    return _CalendarEvent(entry, duration);
  }

  static int _defaultEventDuration(Entry gadget, int? fallback) {
    if (fallback != null) return fallback;
    final start = gadget.startMinute;
    final end = gadget.endMinute;
    if (start != null && end != null) {
      final span = end - start;
      if (span > 0 && span <= 1440) return span;
    }
    return 60;
  }

  static void _requireSameHome(HomeItem item, String? homeId) {
    if (item.contextId != null && homeId != null && item.contextId != homeId) {
      throw const McpException.invalidParams('homeItemId belongs to another Home context');
    }
  }

  static ({List<String> ids, String text}) _patchedLocations(
    Map<String, Object?> arguments,
    HomeItem? existing,
  ) {
    if (!arguments.containsKey('locationIds')) {
      return (ids: existing?.locationIds ?? const <String>[], text: existing?.location ?? '');
    }
    if (arguments['locationIds'] == null) {
      return (ids: const <String>[], text: '');
    }
    final ids = McpArguments.stringSet(arguments, 'locationIds').toList();
    return (ids: ids, text: ids.isEmpty ? '' : existing?.location ?? '');
  }

  static String? _optionalId(Map<String, Object?> arguments, String name) {
    if (!arguments.containsKey(name) || arguments[name] == null) return null;
    return McpArguments.string(arguments, name, maxLength: 128);
  }

  static String? _patchedId(Map<String, Object?> arguments, String name, String? fallback) {
    if (!arguments.containsKey(name)) return fallback;
    return _optionalId(arguments, name);
  }

  static String _text(
    Map<String, Object?> arguments,
    String name, {
    required String fallback,
    required int maxLength,
  }) {
    if (!arguments.containsKey(name)) return fallback;
    return McpArguments.string(arguments, name, optional: true, maxLength: maxLength);
  }

  static String _query(Map<String, Object?> arguments) =>
      McpArguments.string(arguments, 'query', optional: true, maxLength: 200);

  static double _positiveQuantity(Map<String, Object?> arguments, String name) {
    final value = McpArguments.number(arguments, name);
    if (value <= 0) throw McpException.invalidParams('$name must be positive');
    return value;
  }

  static double _nonNegativeQuantity(Map<String, Object?> arguments, String name) {
    final value = McpArguments.number(arguments, name);
    if (value < 0) throw McpException.invalidParams('$name must not be negative');
    return value;
  }

  static double? _nullableNonNegativeQuantity(Map<String, Object?> arguments, String name) {
    if (!arguments.containsKey(name) || arguments[name] == null) return null;
    final value = arguments[name];
    if (value is! num || !value.toDouble().isFinite) {
      throw McpException.invalidParams('$name must be a finite number or null');
    }
    final result = value.toDouble();
    if (result < 0) throw McpException.invalidParams('$name must not be negative');
    return result;
  }

  static int? _optionalInt(Map<String, Object?> arguments, String name, {int? min, int? max}) {
    if (!arguments.containsKey(name) || arguments[name] == null) return null;
    return McpArguments.integer(arguments, name, min: min, max: max);
  }

  static int? _optionalColor(Map<String, Object?> arguments, String name, int? fallback) {
    if (!arguments.containsKey(name)) return fallback;
    return McpArguments.nullableInt(arguments, name, min: 0, max: 0xFFFFFFFF);
  }

  static bool _matches(String query, Iterable<String> values) {
    if (query.isEmpty) return true;
    final needle = query.toLowerCase();
    for (final value in values) {
      if (value.toLowerCase().contains(needle)) return true;
    }
    return false;
  }

  static Iterable<String> _searchableHomeItem(HomeItem item) => [
    item.name,
    item.description,
    item.category,
    item.location,
    item.unit,
    item.packSize,
    item.notes,
  ];

  static Map<String, Object?> _shoppingJson(ShoppingItem item) => {
    'id': item.id,
    'contextId': item.contextId,
    'name': item.name,
    'quantity': item.quantity,
    'unit': item.unit,
    'packSize': item.packSize,
    'checked': item.checked,
    'note': item.note,
    'homeItemId': item.homeItemId,
    'catalogId': item.catalogId,
    'category': item.category,
    'categoryId': item.categoryId,
    'icon': item.icon,
    'color': item.colorValue,
    'position': item.position,
  };

  static Map<String, Object?> _homeItemJson(HomeItem item) => {
    'id': item.id,
    'contextId': item.contextId,
    'groupId': item.productGroupId,
    'name': item.name,
    'description': item.description,
    'icon': item.icon,
    'color': item.colorValue,
    'catalogId': item.catalogId,
    'category': item.category,
    'categoryId': item.categoryId,
    'location': item.location,
    'locationIds': item.locationIds,
    'quantity': item.quantity,
    'unit': item.unit,
    'unitId': item.unitId,
    'packSize': item.packSize,
    'minQuantity': item.minimumStock,
    'expiresAt': item.expiresAt?.iso,
    'notes': item.notes,
    'lastPurchasedAt': item.lastPurchasedAt?.toUtc().toIso8601String(),
    'lowStock': item.isLowStock,
    'outOfStock': item.isOutOfStock,
  };

  static Map<String, Object?> _purchaseJson(HomePurchase purchase) => {
    'id': purchase.id,
    'homeItemId': purchase.homeItemId,
    'shoppingItemId': purchase.shoppingItemId,
    'quantity': purchase.quantity,
    'note': purchase.note,
    'purchasedAt': purchase.purchasedAt.toUtc().toIso8601String(),
  };

  static Map<String, Object?> _categoryJson(HomeCategory category) => {
    'id': category.id,
    'name': category.name,
    'icon': category.icon,
    'color': category.colorValue,
    'position': category.position,
  };

  static Map<String, Object?> _locationJson(HomeLocation location) => {
    'id': location.id,
    'name': location.name,
    'icon': location.icon,
    'color': location.colorValue,
    'position': location.position,
  };

  static Map<String, Object?> _unitJson(HomeUnit unit) => {
    'id': unit.id,
    'name': unit.name,
    'symbol': unit.symbol,
    'kind': unit.kind.name,
    'position': unit.position,
  };

  static Map<String, Object?> _logJson(MaintenanceLog log) => {
    'id': log.id,
    'entryId': log.entryId,
    'performedOn': log.performedOn.iso,
    'nextDue': log.nextDue.iso,
    'note': log.note,
    'durationMinutes': log.durationMinutes,
    'createdAt': log.createdAt.toUtc().toIso8601String(),
  };

  static Map<String, Object?> _entryJson(Entry entry) => {
    'id': entry.id,
    'spaceId': entry.spaceId,
    'contextId': entry.contextId,
    'title': entry.title,
    'notes': entry.notes,
    'kind': entry.kind.name,
    'status': entry.status.name,
    'date': entry.date?.iso,
    'allDay': entry.allDay,
    'startMinute': entry.startMinute,
    'endMinute': entry.endMinute,
    'timeZone': entry.timeZone,
    'repeatAfterCompletionDays': entry.repeatAfterCompletionDays,
    'lastCompletedAt': entry.lastCompletedAt?.toUtc().toIso8601String(),
    'completedAt': entry.completedAt?.toUtc().toIso8601String(),
    'startAt': entry.startAt?.toUtc().toIso8601String(),
    'endAt': entry.endAt?.toUtc().toIso8601String(),
    'readOnly': entry.readOnly,
  };
}

class _CalendarEvent {
  const _CalendarEvent(this.entry, this.durationMinutes);

  final Entry entry;
  final int? durationMinutes;
}
