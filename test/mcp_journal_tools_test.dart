import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_errors.dart';
import 'package:sundial/features/mcp/mcp_journal_tools.dart';
import 'package:sundial/features/mcp/mcp_tool_context.dart';
import 'package:sundial/models/app_settings.dart';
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
  late McpJournalTools module;
  late McpToolContext toolContext;
  late bool writesEnabled;
  final now = DateTime.utc(2026, 11, 9, 12);
  const timeZone = 'Europe/Madrid';

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: timeZone);
    await database.seedDefaults();
    await database.saveTag(const Tag(id: 'shaved', name: 'Shaved', colorValue: 0xFF4A6FA5));
    module = const McpJournalTools();
    writesEnabled = true;
    toolContext = McpToolContext(
      repository: PlannerRepository(database),
      deviceTimeZone: () => timeZone,
      settings: () => const AppSettings(),
      clock: () => now,
      writesEnabled: () => writesEnabled,
      afterWrite: () async {},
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

  test('advertises journal reads and gated writes', () {
    final tools = module.tools();
    expect(
      tools.map((tool) => tool['name']),
      containsAll([
        'journal.list',
        'journal.get',
        'journal.on_this_day',
        'journal.random',
        'journal.stats',
        'journal.create',
        'journal.update',
        'journal.delete',
      ]),
    );
    for (final tool in tools) {
      final annotations = tool['annotations'] as Map;
      final write =
          tool['name'] == 'journal.create' ||
          tool['name'] == 'journal.update' ||
          tool['name'] == 'journal.delete';
      expect(annotations['readOnlyHint'], !write, reason: '${tool['name']}');
      final properties = (tool['inputSchema'] as Map)['properties'] as Map;
      if (write) {
        expect(properties, contains('idempotencyKey'), reason: '${tool['name']}');
      } else {
        expect(properties, isNot(contains('idempotencyKey')), reason: '${tool['name']}');
      }
    }
  });

  test('creates, lists, updates and deletes a memory', () async {
    final created = await call('journal.create', {
      'title': '  Shaved my beard  ',
      'body': 'Fresh start',
      'place': 'Bathroom',
      'tagIds': ['shaved'],
      'amount': 0,
      'currency': '€',
    });
    final entry = created['entry']! as Map<String, Object?>;
    final id = entry['id']! as String;
    expect(entry['date'], '2026-11-09');
    expect(entry['title'], 'Shaved my beard');
    expect(entry['place'], 'Bathroom');
    expect(entry['tagIds'], ['shaved']);

    final listed = await call('journal.list', {'start': '2026-11-09', 'end': '2026-11-09'});
    expect((listed['entries']! as List), hasLength(1));
    expect(listed['total'], 1);

    final fetched = await call('journal.get', {'entryId': id});
    expect((fetched['entry']! as Map)['id'], id);

    final updated = await call('journal.update', {
      'entryId': id,
      'title': 'Shaved my head',
      'amount': null,
      'place': null,
      'tagIds': <String>[],
    });
    final patched = updated['entry']! as Map<String, Object?>;
    expect(patched['title'], 'Shaved my head');
    expect(patched['amount'], isNull);
    expect(patched['place'], '');
    expect(patched['tagIds'], isEmpty);

    final deleted = await call('journal.delete', {'entryId': id});
    expect(deleted['deleted'], true);
    await expectLater(call('journal.get', {'entryId': id}), invalidParams('Journal entry not found'));
  });

  test('on this day and stats use dated memories', () async {
    await call('journal.create', {
      'date': '2025-11-09',
      'title': 'Watched a car crash',
      'tagIds': ['shaved'],
    });
    await call('journal.create', {
      'title': 'Bought groceries',
      'tagIds': ['shaved'],
      'amount': 35.5,
      'currency': '€',
    });

    final remembered = await call('journal.on_this_day', {'date': '2026-11-09'});
    final entries = remembered['entries']! as List;
    expect(entries, hasLength(1));
    expect((entries.single as Map)['title'], 'Watched a car crash');

    final random = await call('journal.random');
    expect(random['entry'], isNotNull);

    final stats = await call('journal.stats', {'start': '2026-01-01', 'end': '2026-12-31'});
    expect(stats['entries'], 1);
    expect(stats['activeDays'], 1);
    expect(stats['amountEntries'], 1);
    final tags = stats['tags']! as List;
    expect((tags.single as Map)['count'], 1);
    final currencies = stats['currencies']! as List;
    expect((currencies.single as Map)['total'], 35.5);
  });

  test('rejects writes when the setting is off', () async {
    writesEnabled = false;
    await expectLater(
      call('journal.create', {'title': 'Nope'}),
      invalidParams('Write tools are disabled in Sundial settings'),
    );
  });

  test('validates required fields and ranges', () async {
    await expectLater(call('journal.create', {'title': '   '}), invalidParams('title is required'));
    await expectLater(
      call('journal.list', {'start': '2026-11-10', 'end': '2026-11-09'}),
      invalidParams('Invalid start/end range'),
    );
    await expectLater(call('journal.get', {'entryId': 'missing'}), invalidParams('Journal entry not found'));
  });
}
