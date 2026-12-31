import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_errors.dart';
import 'package:sundial/features/mcp/mcp_home_tools.dart';
import 'package:sundial/features/mcp/mcp_tool_context.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/home_item.dart';
import 'package:sundial/models/home_reference.dart';
import 'package:sundial/models/shopping_item.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
  });

  late AppDatabase database;
  late PlannerRepository repository;
  late McpHomeTools module;
  late McpToolContext toolContext;
  late List<String> afterWriteCalls;
  late bool writesEnabled;
  final now = DateTime.utc(2026, 11, 9, 12);
  final today = localDateAt(now, 'Europe/Madrid');

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    repository = PlannerRepository(database);
    module = const McpHomeTools();
    afterWriteCalls = [];
    writesEnabled = true;
    toolContext = McpToolContext(
      repository: repository,
      deviceTimeZone: () => 'Europe/Madrid',
      settings: () => const AppSettings(weekStart: DateTime.sunday),
      clock: () => now,
      writesEnabled: () => writesEnabled,
      afterWrite: () async => afterWriteCalls.add('write'),
    );
  });

  tearDown(() => database.close());

  Future<Map<String, Object?>> call(String name, [Map<String, Object?> arguments = const {}]) =>
      module.handlers()[name]!(toolContext, arguments);

  Matcher invalidParams(String message) => throwsA(
    isA<McpException>()
        .having((error) => error.code, 'code', -32602)
        .having((error) => error.message, 'message', message),
  );

  Future<PlannerContext> addHome(String id, [String name = 'Flat']) async {
    final home = PlannerContext(id: id, spaceId: 'home', name: name, colorValue: 0xFF112233);
    await database.saveContext(home);
    return home;
  }

  Future<ShoppingItem> shoppingRow(String id) async =>
      (await database.watchShoppingItems().first).singleWhere((item) => item.id == id);

  Future<HomeItem> homeRow(String id) async =>
      (await database.watchHomeItems().first).singleWhere((item) => item.id == id);

  test('advertises home and maintenance tools with annotations', () {
    final tools = module.tools();
    expect(tools.map((tool) => tool['name']), [
      'home.shopping',
      'home.shopping_add',
      'home.shopping_update',
      'home.shopping_check',
      'home.shopping_delete',
      'home.shopping_move',
      'home.shopping_clear',
      'home.inventory',
      'home.inventory_adjust',
      'home.inventory_save',
      'home.inventory_archive',
      'home.purchases',
      'home.references',
      'maintenance.log',
      'maintenance.reschedule',
      'maintenance.history',
    ]);
    for (final name in [
      'home.shopping',
      'home.inventory',
      'home.purchases',
      'home.references',
      'maintenance.history',
    ]) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      final properties = (tool['inputSchema'] as Map)['properties'] as Map;
      expect(properties, contains('limit'));
      expect(properties, contains('cursor'));
      expect((tool['annotations'] as Map)['readOnlyHint'], isTrue);
    }
    for (final name in [
      'home.shopping_add',
      'home.shopping_update',
      'home.shopping_check',
      'home.shopping_delete',
      'home.shopping_move',
      'home.shopping_clear',
      'home.inventory_adjust',
      'home.inventory_save',
      'home.inventory_archive',
      'maintenance.log',
      'maintenance.reschedule',
    ]) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      final annotations = tool['annotations'] as Map;
      expect(annotations['readOnlyHint'], isFalse);
      expect(annotations['openWorldHint'], isFalse);
      expect((tool['inputSchema'] as Map)['properties'], contains('idempotencyKey'));
    }
    for (final name in ['home.shopping_delete', 'home.shopping_clear', 'home.inventory_archive']) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      expect((tool['annotations'] as Map)['destructiveHint'], isTrue);
    }
  });

  test('shopping list filters by home, checked state, text and cursor', () async {
    await addHome('flat');
    await database.saveContext(
      const PlannerContext(id: 'office', spaceId: 'work', name: 'Office', colorValue: 0xFF223344),
    );
    for (final name in ['Milk', 'Bread', 'Soap']) {
      await call('home.shopping_add', {'contextId': 'flat', 'name': name, 'quantity': 1});
    }
    final soap = (await database.watchShoppingItems().first).singleWhere((item) => item.name == 'Soap');
    await call('home.shopping_check', {'shoppingItemId': soap.id, 'checked': true});

    final open = await call('home.shopping', {'contextId': 'flat'});
    expect((open['items'] as List).map((item) => (item as Map)['name']), ['Milk', 'Bread']);
    expect(open['total'], 2);

    final all = await call('home.shopping', {'contextId': 'flat', 'includeChecked': true});
    expect((all['items'] as List).map((item) => (item as Map)['name']), ['Milk', 'Bread', 'Soap']);

    final filtered = await call('home.shopping', {'query': 'mil'});
    expect((filtered['items'] as List).map((item) => (item as Map)['name']), ['Milk']);

    final first = await call('home.shopping', {'contextId': 'flat', 'includeChecked': true, 'limit': 2});
    expect((first['items'] as List), hasLength(2));
    expect(first['nextCursor'], isNotNull);
    final second = await call('home.shopping', {
      'contextId': 'flat',
      'includeChecked': true,
      'limit': 2,
      'cursor': first['nextCursor'],
    });
    expect((second['items'] as List), hasLength(1));
    expect(second['nextCursor'], isNull);

    await expectLater(
      call('home.shopping', {'contextId': 'office'}),
      invalidParams('Unknown Home contextId: office'),
    );
    await expectLater(
      call('home.shopping', {'contextId': 'missing'}),
      invalidParams('Unknown Home contextId: missing'),
    );
  });

  test('shopping_add chooses the only Home and requires context with several', () async {
    await expectLater(call('home.shopping_add', {'name': 'Milk'}), invalidParams('No Home context exists'));

    await addHome('flat');
    final created = await call('home.shopping_add', {'name': 'Milk'});
    expect(created['contextId'], 'flat');
    expect(created['quantity'], 1);

    await addHome('beach', 'Beach');
    await expectLater(
      call('home.shopping_add', {'name': 'Towel'}),
      invalidParams('contextId is required when multiple Home contexts exist'),
    );
    final beach = await call('home.shopping_add', {'contextId': 'beach', 'name': 'Towel'});
    expect(beach['contextId'], 'beach');
    final beachList = await call('home.shopping', {'contextId': 'beach'});
    expect((beachList['items'] as List).single, containsPair('name', 'Towel'));
  });

  test('shopping lines infer and accept icon and colour', () async {
    await addHome('flat');
    final tools = module.tools();
    for (final name in ['home.shopping_add', 'home.shopping_update']) {
      final properties =
          ((tools.singleWhere((tool) => tool['name'] == name)['inputSchema'] as Map)['properties'] as Map);
      expect(properties, contains('icon'));
      expect(properties, contains('color'));
    }

    final bananas = await call('home.shopping_add', {'contextId': 'flat', 'name': 'Bananas'});
    expect(bananas['icon'], 'fruit');
    expect(bananas['color'], 0xFFD39A2E);

    final eggs = await call('home.shopping_add', {'contextId': 'flat', 'name': 'Huevos'});
    expect(eggs['icon'], 'egg');

    final custom = await call('home.shopping_add', {
      'contextId': 'flat',
      'name': 'Mystery box',
      'icon': 'card_giftcard',
      'color': 0xFF123456,
    });
    expect(custom['icon'], 'card_giftcard');
    expect(custom['color'], 0xFF123456);

    final patched = await call('home.shopping_update', {
      'shoppingItemId': custom['id'],
      'icon': 'star',
      'color': null,
    });
    expect(patched['icon'], 'star');
    expect(patched['color'], isNull);

    final fallback = await call('home.shopping_add', {'contextId': 'flat', 'name': 'Zzz mystery'});
    expect(fallback['icon'], 'shopping_basket');
    expect(fallback['color'], isNull);

    final renamed = await call('home.shopping_update', {
      'shoppingItemId': fallback['id'],
      'name': 'Manzanas',
    });
    expect(renamed['icon'], 'fruit');
    expect(renamed['color'], 0xFFD14B4B);
  });

  test('linked check updates the exact variant and purchase history', () async {
    await addHome('flat');
    await database.saveHomeItem(
      const HomeItem(
        id: 'water-5gal',
        contextId: 'flat',
        groupId: 'water',
        name: 'Water',
        quantity: 1,
        unit: 'gal',
      ),
    );
    await database.saveHomeItem(
      const HomeItem(
        id: 'water-5l',
        contextId: 'flat',
        groupId: 'water',
        name: 'Water',
        quantity: 2,
        unit: 'L',
        minQuantity: 1,
      ),
    );
    final line = await call('home.shopping_add', {
      'contextId': 'flat',
      'name': 'Water 5 L',
      'quantity': 3,
      'homeItemId': 'water-5l',
    });
    final lineId = line['id'] as String;

    final checked = await call('home.shopping_check', {'shoppingItemId': lineId, 'checked': true});
    expect(checked['checked'], isTrue);
    expect(((checked['linkedHomeItem'] as Map)['id']), 'water-5l');
    expect(((checked['linkedHomeItem'] as Map)['quantity']), 5);
    expect((await homeRow('water-5l')).quantity, 5);
    expect((await homeRow('water-5gal')).quantity, 1);

    final purchases = await call('home.purchases', {'homeItemId': 'water-5l'});
    final purchase = (purchases['purchases'] as List).single as Map;
    expect(purchase['homeItemId'], 'water-5l');
    expect(purchase['quantity'], 3);
    expect(purchase['shoppingItemId'], lineId);

    await call('home.shopping_check', {'shoppingItemId': lineId, 'checked': false});
    expect((await homeRow('water-5l')).quantity, 2);
    expect((await homeRow('water-5gal')).quantity, 1);
    expect(((await call('home.purchases', {'homeItemId': 'water-5l'}))['purchases'] as List), isEmpty);

    await expectLater(
      call('home.shopping_add', {'contextId': 'flat', 'name': 'Ghost', 'homeItemId': 'missing'}),
      invalidParams('Unknown homeItemId: missing'),
    );
  });

  test('cross-home inventory links and unknown ids are rejected', () async {
    await addHome('flat');
    await addHome('beach', 'Beach');
    await database.saveHomeItem(
      const HomeItem(id: 'beach-water', contextId: 'beach', name: 'Water', quantity: 1),
    );
    await expectLater(
      call('home.shopping_add', {'contextId': 'flat', 'name': 'Water', 'homeItemId': 'beach-water'}),
      invalidParams('homeItemId belongs to another Home context'),
    );
    final line = await call('home.shopping_add', {'contextId': 'flat', 'name': 'Water'});
    await expectLater(
      call('home.shopping_update', {'shoppingItemId': line['id'], 'homeItemId': 'beach-water'}),
      invalidParams('homeItemId belongs to another Home context'),
    );
    await expectLater(
      call('home.shopping_update', {'shoppingItemId': 'missing', 'name': 'Nope'}),
      invalidParams('Unknown shoppingItemId: missing'),
    );
    await expectLater(
      call('home.shopping_check', {'shoppingItemId': 'missing', 'checked': true}),
      invalidParams('Unknown shoppingItemId: missing'),
    );
  });

  test('shopping update, move, clear and delete validate ids', () async {
    await addHome('flat');
    await database.saveHomeUnit(const HomeUnit(id: 'loaf', name: 'Loaf', symbol: 'lf'));
    await database.saveHomeCategory(const HomeCategory(id: 'bakery', name: 'Bakery', colorValue: 0xFF123456));
    final lines = <String, String>{};
    for (final name in ['Apples', 'Bread', 'Cheese']) {
      final line = await call('home.shopping_add', {'contextId': 'flat', 'name': name});
      lines[name] = line['id'] as String;
    }

    final updated = await call('home.shopping_update', {
      'shoppingItemId': lines['Bread'],
      'name': 'Bread rolls',
      'quantity': 2.5,
      'note': 'Seeded',
      'unitId': 'loaf',
      'categoryId': 'bakery',
    });
    expect(updated['name'], 'Bread rolls');
    expect(updated['quantity'], 2.5);
    expect(updated['note'], 'Seeded');
    expect(updated['unit'], 'Loaf');
    expect(updated['category'], 'Bakery');

    final moved = await call('home.shopping_move', {'shoppingItemId': lines['Bread'], 'delta': -1});
    expect(moved['position'], 0);
    final order = await call('home.shopping', {'contextId': 'flat'});
    expect((order['items'] as List).map((item) => (item as Map)['name']), [
      'Bread rolls',
      'Apples',
      'Cheese',
    ]);

    await call('home.shopping_check', {'shoppingItemId': lines['Cheese'], 'checked': true});
    final cleared = await call('home.shopping_clear', {'contextId': 'flat'});
    expect(cleared['cleared'], 1);
    final remaining = await call('home.shopping', {'contextId': 'flat', 'includeChecked': true});
    expect((remaining['items'] as List).map((item) => (item as Map)['name']), ['Bread rolls', 'Apples']);

    await expectLater(
      call('home.shopping_move', {'shoppingItemId': lines['Bread'], 'delta': -1}),
      invalidParams('The shopping line cannot move further in that direction'),
    );
    expect(await call('home.shopping_delete', {'shoppingItemId': lines['Apples']}), {
      'deleted': true,
      'shoppingItemId': lines['Apples'],
    });
    await expectLater(
      call('home.shopping_delete', {'shoppingItemId': lines['Apples']}),
      invalidParams('Unknown shoppingItemId: ${lines['Apples']}'),
    );
    await expectLater(
      call('home.shopping_move', {'shoppingItemId': 'missing', 'delta': 1}),
      invalidParams('Unknown shoppingItemId: missing'),
    );
    await expectLater(
      call('home.shopping_add', {'contextId': 'flat', 'name': 'Zero', 'quantity': 0}),
      invalidParams('quantity must be positive'),
    );
    await expectLater(
      call('home.shopping_update', {'shoppingItemId': lines['Bread'], 'quantity': -2}),
      invalidParams('quantity must be positive'),
    );
    await expectLater(
      call('home.shopping_update', {'shoppingItemId': lines['Bread'], 'categoryId': 'nope'}),
      invalidParams('Unknown categoryId: nope'),
    );
    await expectLater(
      call('home.shopping_update', {'shoppingItemId': lines['Bread'], 'unitId': 'nope'}),
      invalidParams('Unknown unitId: nope'),
    );
    await expectLater(
      call('home.shopping_add', {'contextId': 'flat', 'name': 'Bad', 'categoryId': 'nope'}),
      invalidParams('Unknown categoryId: nope'),
    );
  });

  test('inventory_save validates references and never propagates group fields', () async {
    await addHome('flat');
    await addHome('beach', 'Beach');
    await database.saveContext(
      const PlannerContext(id: 'office', spaceId: 'work', name: 'Office', colorValue: 0xFF223344),
    );
    await database.saveHomeCategory(const HomeCategory(id: 'pantry', name: 'Pantry', colorValue: 0xFF445566));
    await database.saveHomeUnit(const HomeUnit(id: 'litre', name: 'Litre', symbol: 'L'));
    await database.saveHomeLocation(const HomeLocation(id: 'shelf', name: 'Shelf', colorValue: 0xFF556677));

    final created = await call('home.inventory_save', {
      'contextId': 'flat',
      'name': 'Milk',
      'categoryId': 'pantry',
      'unitId': 'litre',
      'locationIds': ['shelf'],
      'quantity': 2.5,
      'minQuantity': 1,
      'expiresAt': '2026-12-01',
      'notes': 'Fridge door',
    });
    final id = created['id'] as String;
    expect(created['contextId'], 'flat');
    expect(created['category'], 'Pantry');
    expect(created['unit'], 'Litre');
    expect(created['location'], 'Shelf');
    expect(created['locationIds'], ['shelf']);
    expect(created['quantity'], 2.5);
    expect(created['minQuantity'], 1);
    expect(created['expiresAt'], '2026-12-01');
    expect(created['lowStock'], isFalse);
    expect(created['groupId'], id);

    final patched = await call('home.inventory_save', {
      'homeItemId': id,
      'name': 'Milk zero',
      'quantity': 0,
      'minQuantity': null,
      'categoryId': null,
      'unitId': null,
      'locationIds': <String>[],
    });
    expect(patched['name'], 'Milk zero');
    expect(patched['quantity'], 0);
    expect(patched['minQuantity'], isNull);
    expect(patched['category'], '');
    expect(patched['categoryId'], isNull);
    expect(patched['unit'], '');
    expect(patched['unitId'], isNull);
    expect(patched['location'], '');
    expect(patched['locationIds'], isEmpty);
    expect(patched['expiresAt'], '2026-12-01');
    expect(patched['lowStock'], isFalse);

    await expectLater(
      call('home.inventory_save', {'contextId': 'flat', 'name': 'Bad', 'categoryId': 'nope'}),
      invalidParams('Unknown categoryId: nope'),
    );
    await expectLater(
      call('home.inventory_save', {'contextId': 'flat', 'name': 'Bad', 'unitId': 'nope'}),
      invalidParams('Unknown unitId: nope'),
    );
    await expectLater(
      call('home.inventory_save', {
        'contextId': 'flat',
        'name': 'Bad',
        'locationIds': ['nope'],
      }),
      invalidParams('Unknown locationId: nope'),
    );
    await expectLater(
      call('home.inventory_save', {'contextId': 'office', 'name': 'Bad'}),
      invalidParams('Unknown Home contextId: office'),
    );
    await expectLater(
      call('home.inventory_save', {'name': 'Bad'}),
      invalidParams('contextId is required for a new home item'),
    );
    await expectLater(
      call('home.inventory_save', {'contextId': 'flat', 'name': 'Bad', 'quantity': -1}),
      invalidParams('quantity must not be negative'),
    );
    await expectLater(
      call('home.inventory_save', {'homeItemId': 'missing', 'name': 'Bad'}),
      invalidParams('Unknown homeItemId: missing'),
    );

    await database.saveHomeItem(
      const HomeItem(
        id: 'water-a',
        contextId: 'flat',
        groupId: 'water',
        name: 'Water A',
        quantity: 1,
        packSize: '5 gal',
      ),
    );
    await database.saveHomeItem(
      const HomeItem(
        id: 'water-b',
        contextId: 'flat',
        groupId: 'water',
        name: 'Water A',
        quantity: 1,
        packSize: '5 L',
      ),
    );
    final renamed = await call('home.inventory_save', {'homeItemId': 'water-b', 'name': 'Water B'});
    expect(renamed['name'], 'Water B');
    expect(renamed['groupId'], 'water');
    expect((await homeRow('water-a')).name, 'Water A');
    expect((await homeRow('water-b')).name, 'Water B');

    await expectLater(
      call('home.inventory_save', {'homeItemId': 'water-b', 'contextId': 'beach'}),
      invalidParams('A home item cannot move between Home contexts'),
    );
  });

  test('inventory list filters low stock, search and cursor pages', () async {
    await addHome('flat');
    for (final name in ['Rice', 'Water A', 'Water B', 'Soap']) {
      await call('home.inventory_save', {'contextId': 'flat', 'name': name, 'quantity': 2});
    }
    final waterA = (await database.watchHomeItems().first).singleWhere((item) => item.name == 'Water A');
    await call('home.inventory_save', {'homeItemId': waterA.id, 'quantity': 1, 'minQuantity': 5});

    final low = await call('home.inventory', {'contextId': 'flat', 'lowStock': true});
    expect((low['items'] as List).map((item) => (item as Map)['id']), [waterA.id]);

    final water = await call('home.inventory', {'query': 'water'});
    expect((water['items'] as List).map((item) => (item as Map)['name']), ['Water A', 'Water B']);

    final seen = <Object?>{};
    Map<String, Object?> page = await call('home.inventory', {'contextId': 'flat', 'limit': 2});
    var pages = 0;
    while (true) {
      pages++;
      for (final item in page['items'] as List) {
        expect(seen.add((item as Map)['id']), isTrue);
      }
      final cursor = page['nextCursor'];
      if (cursor == null) break;
      page = await call('home.inventory', {'contextId': 'flat', 'limit': 2, 'cursor': cursor});
    }
    expect(pages, 2);
    expect(seen, hasLength(4));

    await expectLater(
      call('home.inventory', {'contextId': 'missing'}),
      invalidParams('Unknown Home contextId: missing'),
    );
  });

  test('inventory adjust writes purchases and archive hides the variant', () async {
    await addHome('flat');
    await database.saveHomeItem(
      const HomeItem(id: 'rice', contextId: 'flat', name: 'Rice', quantity: 2, minQuantity: 1),
    );

    final added = await call('home.inventory_adjust', {'homeItemId': 'rice', 'delta': 3, 'note': 'Restock'});
    expect(added['quantity'], 5);
    final purchases = await call('home.purchases', {'homeItemId': 'rice'});
    final purchase = (purchases['purchases'] as List).single as Map;
    expect(purchase['quantity'], 3);
    expect(purchase['note'], 'Restock');

    final reduced = await call('home.inventory_adjust', {'homeItemId': 'rice', 'delta': -4.5});
    expect(reduced['quantity'], 0.5);
    expect(((await call('home.purchases', {'homeItemId': 'rice'}))['purchases'] as List), hasLength(1));

    final floored = await call('home.inventory_adjust', {'homeItemId': 'rice', 'delta': -100});
    expect(floored['quantity'], 0);

    await expectLater(
      call('home.inventory_adjust', {'homeItemId': 'rice', 'delta': 0}),
      invalidParams('delta must not be zero'),
    );
    await expectLater(
      call('home.inventory_adjust', {'homeItemId': 'missing', 'delta': 1}),
      invalidParams('Unknown homeItemId: missing'),
    );

    expect(await call('home.inventory_archive', {'homeItemId': 'rice'}), {
      'archived': true,
      'homeItemId': 'rice',
    });
    expect((await call('home.inventory', {'contextId': 'flat'}))['items'], isEmpty);
    await expectLater(
      call('home.inventory_archive', {'homeItemId': 'rice'}),
      invalidParams('Unknown homeItemId: rice'),
    );
    await expectLater(
      call('home.inventory_adjust', {'homeItemId': 'rice', 'delta': 1}),
      invalidParams('Unknown homeItemId: rice'),
    );
  });

  test('references and purchases paginate', () async {
    await addHome('flat');
    for (final id in ['pantry', 'fridge']) {
      await database.saveHomeCategory(HomeCategory(id: id, name: id, colorValue: 0xFF445566));
    }
    for (final id in ['shelf', 'garage']) {
      await database.saveHomeLocation(HomeLocation(id: id, name: id, colorValue: 0xFF556677));
    }
    for (final id in ['litre', 'kilogram']) {
      await database.saveHomeUnit(HomeUnit(id: id, name: id));
    }
    final referenceIds = <Object?>{};
    Map<String, Object?> page = await call('home.references', {'limit': 2});
    while (true) {
      for (final key in ['categories', 'locations', 'units']) {
        for (final row in page[key] as List) {
          expect(referenceIds.add((row as Map)['id']), isTrue);
        }
      }
      final cursor = page['nextCursor'];
      if (cursor == null) break;
      page = await call('home.references', {'limit': 2, 'cursor': cursor});
    }
    expect(referenceIds, containsAll(['pantry', 'fridge', 'shelf', 'garage', 'litre', 'kilogram']));
    expect(referenceIds.length, greaterThanOrEqualTo(6));
    expect(page['nextCursor'], isNull);

    await database.saveHomeItem(const HomeItem(id: 'rice', contextId: 'flat', name: 'Rice', quantity: 0));
    for (var index = 0; index < 3; index++) {
      await call('home.inventory_adjust', {'homeItemId': 'rice', 'delta': 1});
    }
    final first = await call('home.purchases', {'homeItemId': 'rice', 'limit': 2});
    expect((first['purchases'] as List), hasLength(2));
    expect(first['nextCursor'], isNotNull);
    final second = await call('home.purchases', {
      'homeItemId': 'rice',
      'limit': 2,
      'cursor': first['nextCursor'],
    });
    expect((second['purchases'] as List), hasLength(1));
    expect(second['nextCursor'], isNull);
    expect(second['total'], 3);

    await expectLater(
      call('home.purchases', {'homeItemId': 'missing'}),
      invalidParams('Unknown homeItemId: missing'),
    );
  });

  test('maintenance log backdates, records history and reschedules', () async {
    await addHome('flat');
    await database.saveEntry(
      Entry(
        id: 'boiler',
        spaceId: 'home',
        contextId: 'flat',
        title: 'Boiler',
        date: today.addDays(-10),
        allDay: true,
        repeatAfterCompletionDays: 30,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'birthday',
        spaceId: 'home',
        title: 'Birthday',
        date: today,
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'work-gadget',
        spaceId: 'work',
        title: 'Work gadget',
        date: today,
        allDay: true,
        repeatAfterCompletionDays: 30,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'sealed',
        spaceId: 'home',
        title: 'Sealed',
        date: today,
        allDay: true,
        repeatAfterCompletionDays: 30,
        readOnly: true,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final serviceDate = today.addDays(-5);
    final logged = await call('maintenance.log', {
      'entryId': 'boiler',
      'performedOn': serviceDate.iso,
      'note': 'Filter replaced',
      'durationMinutes': 90,
      'calendarEvent': {'title': 'Boiler visit', 'startMinute': 10 * 60, 'durationMinutes': 120},
    });
    expect(logged['performedOn'], serviceDate.iso);
    expect(logged['nextDue'], serviceDate.addDays(30).iso);
    expect((logged['entry'] as Map)['date'], serviceDate.addDays(30).iso);
    final log = logged['log'] as Map;
    expect(log['performedOn'], serviceDate.iso);
    expect(log['nextDue'], serviceDate.addDays(30).iso);
    expect(log['note'], 'Filter replaced');
    expect(log['durationMinutes'], 90);
    final event = logged['calendarEvent'] as Map;
    expect(event['title'], 'Boiler visit');
    expect(event['date'], serviceDate.iso);
    expect(event['status'], 'done');
    expect(event['contextId'], 'flat');
    expect(event['startMinute'], 10 * 60);
    expect(event['endMinute'], 12 * 60);
    expect(event['allDay'], isFalse);
    expect(await database.readEntry(event['id'] as String), isNotNull);

    final persisted = await database.readEntry('boiler');
    expect(
      persisted!.lastCompletedAt,
      DateTime.utc(serviceDate.year, serviceDate.month, serviceDate.day, 12),
    );

    final history = await call('maintenance.history', {'entryId': 'boiler'});
    expect((history['logs'] as List), hasLength(1));
    expect(((history['logs'] as List).single as Map)['note'], 'Filter replaced');

    await expectLater(
      call('maintenance.log', {'entryId': 'boiler', 'performedOn': today.addDays(1).iso}),
      invalidParams('performedOn cannot be in the future'),
    );

    final second = await call('maintenance.log', {
      'entryId': 'boiler',
      'performedOn': today.addDays(-2).iso,
      'durationMinutes': 30,
    });
    expect(second['nextDue'], today.addDays(28).iso);
    final paged = await call('maintenance.history', {'entryId': 'boiler', 'limit': 1});
    expect((paged['logs'] as List), hasLength(1));
    expect(paged['nextCursor'], isNotNull);
    final older = await call('maintenance.history', {
      'entryId': 'boiler',
      'limit': 1,
      'cursor': paged['nextCursor'],
    });
    expect((older['logs'] as List), hasLength(1));
    expect(older['nextCursor'], isNull);

    final rescheduled = await call('maintenance.reschedule', {
      'entryId': 'boiler',
      'nextDue': today.addDays(60).iso,
    });
    expect(rescheduled['nextDue'], today.addDays(60).iso);
    expect((rescheduled['entry'] as Map)['date'], today.addDays(60).iso);
    expect(((await call('maintenance.history', {'entryId': 'boiler'}))['logs'] as List), hasLength(2));

    await expectLater(
      call('maintenance.log', {'entryId': 'missing'}),
      invalidParams('Unknown entryId: missing'),
    );
    await expectLater(
      call('maintenance.log', {'entryId': 'birthday'}),
      invalidParams('entryId is not a Home maintenance entry'),
    );
    await expectLater(
      call('maintenance.log', {'entryId': 'work-gadget'}),
      invalidParams('entryId is not a Home maintenance entry'),
    );
    await expectLater(
      call('maintenance.log', {'entryId': 'sealed'}),
      invalidParams('This entry is read-only'),
    );
    await expectLater(
      call('maintenance.reschedule', {'entryId': 'birthday', 'nextDue': today.iso}),
      invalidParams('entryId is not a Home maintenance entry'),
    );
    await expectLater(
      call('maintenance.history', {'entryId': 'missing'}),
      invalidParams('Unknown entryId: missing'),
    );
    await expectLater(
      call('maintenance.log', {'entryId': 'boiler', 'durationMinutes': 0}),
      invalidParams('durationMinutes must be at least 1'),
    );
    await expectLater(
      call('maintenance.log', {
        'entryId': 'boiler',
        'calendarEvent': {'allDay': true, 'startMinute': 600},
      }),
      invalidParams('An all-day calendarEvent cannot carry times'),
    );
  });

  test('write tools stay behind the write gate', () async {
    await addHome('flat');
    writesEnabled = false;
    await expectLater(
      call('home.shopping_add', {'name': 'Milk'}),
      invalidParams('Write tools are disabled in Sundial settings'),
    );
    expect(await call('home.shopping'), containsPair('items', isEmpty));
    writesEnabled = true;
    final created = await call('home.shopping_add', {'name': 'Milk'});
    expect(created['name'], 'Milk');
    expect(afterWriteCalls, hasLength(1));
    expect((await shoppingRow(created['id'] as String)).name, 'Milk');
  });
}
