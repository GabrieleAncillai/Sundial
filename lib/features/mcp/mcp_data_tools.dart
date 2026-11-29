// The snake_case values are the public MCP wire format.
// ignore_for_file: constant_identifier_names

import 'dart:convert';

import '../export/csv_interchange.dart';
import '../export/ics_export_service.dart';
import 'mcp_errors.dart';
import 'mcp_tool_context.dart';
import 'mcp_tool_schema.dart';
import 'mcp_validation.dart';

enum _ExportFormat { entries_csv, shopping_csv, inventory_csv, calendar_ics }

/// Read-only file exports. No tool writes to disk and no backup import is
/// exposed: file replacement and destructive restore stay user-initiated in the
/// app.
class McpDataTools implements McpToolModule {
  const McpDataTools();

  @override
  List<Map<String, Object?>> tools() => [
    mcpToolDefinition(
      'data.export',
      'Export entries, shopping, inventory or a calendar range as text. '
          'Returns the filename, MIME type and content without writing a file.',
      {
        'format': {
          'type': 'string',
          'enum': [for (final format in _ExportFormat.values) format.name],
          'default': 'entries_csv',
        },
        'start': {'type': 'string', 'description': 'First day, YYYY-MM-DD. Defaults to today.'},
        'end': {'type': 'string', 'description': 'Last day, YYYY-MM-DD. Defaults to start + 30 days.'},
      },
      idempotent: true,
    ),
  ];

  @override
  Map<String, McpToolHandler> handlers() => {'data.export': _export};

  Future<Map<String, Object?>> _export(McpToolContext context, Map<String, Object?> arguments) async {
    final format = McpArguments.enumValue(
      arguments,
      'format',
      _ExportFormat.values,
      fallback: _ExportFormat.entries_csv,
    );
    final start = arguments.containsKey('start') ? McpArguments.date(arguments, 'start') : context.today;
    final end = arguments.containsKey('end') ? McpArguments.date(arguments, 'end') : start.addDays(30);
    if (end.isBefore(start) || end.differenceInDays(start) > 365) {
      throw const McpException.invalidParams('The export range must span at most 366 days');
    }
    final timeZone = context.deviceTimeZone();
    final csv = CsvInterchangeService(context.repository);
    final content = switch (format) {
      _ExportFormat.entries_csv => await csv.exportEntries(start: start, end: end, viewerTimeZone: timeZone),
      _ExportFormat.shopping_csv => await csv.exportShopping(),
      _ExportFormat.inventory_csv => await csv.exportInventory(),
      _ExportFormat.calendar_ics => await IcsExportService(
        context.repository,
        clock: context.clock,
      ).exportRange(start: start, end: end, viewerTimeZone: timeZone),
    };
    final filename = switch (format) {
      _ExportFormat.entries_csv => 'sundial-entries-${start.iso}-${end.iso}.csv',
      _ExportFormat.shopping_csv => 'sundial-shopping-${start.iso}.csv',
      _ExportFormat.inventory_csv => 'sundial-inventory-${start.iso}.csv',
      _ExportFormat.calendar_ics => 'sundial-calendar-${start.iso}-${end.iso}.ics',
    };
    final mimeType = switch (format) {
      _ExportFormat.entries_csv || _ExportFormat.shopping_csv || _ExportFormat.inventory_csv => 'text/csv',
      _ExportFormat.calendar_ics => 'text/calendar',
    };
    final bytes = utf8.encode(content).length;
    if (bytes > 2 * 1024 * 1024) {
      throw const McpException.invalidParams('Export is larger than 2 MiB; narrow the date range');
    }
    return {
      'format': format.name,
      'filename': filename,
      'mimeType': mimeType,
      'start': format == _ExportFormat.entries_csv || format == _ExportFormat.calendar_ics ? start.iso : null,
      'end': format == _ExportFormat.entries_csv || format == _ExportFormat.calendar_ics ? end.iso : null,
      'bytes': bytes,
      'content': content,
    };
  }
}
