import '../../models/app_settings.dart';
import '../../services/planner_repository.dart';
import 'mcp_data_tools.dart';
import 'mcp_errors.dart';
import 'mcp_finance_tools.dart';
import 'mcp_home_tools.dart';
import 'mcp_insight_tools.dart';
import 'mcp_journal_tools.dart';
import 'mcp_organization_tools.dart';
import 'mcp_plan_tools.dart';
import 'mcp_shift_tools.dart';
import 'mcp_tool_context.dart';

/// Aggregates feature modules and enforces the advertised input schema before
/// handing a call to its owner.
class McpToolService {
  McpToolService({
    required PlannerRepository repository,
    required String Function() deviceTimeZone,
    required AppSettings Function() settings,
    required DateTime Function() clock,
    required bool Function() writesEnabled,
    required Future<void> Function() afterWrite,
  }) : context = McpToolContext(
         repository: repository,
         deviceTimeZone: deviceTimeZone,
         settings: settings,
         clock: clock,
         writesEnabled: writesEnabled,
         afterWrite: afterWrite,
       ) {
    for (final module in modules) {
      for (final tool in module.tools()) {
        final name = tool['name'];
        if (name is! String || name.isEmpty) {
          throw StateError('An MCP tool is missing its name');
        }
        if (_definitions.containsKey(name)) {
          throw StateError('Duplicate MCP tool name: $name');
        }
        _definitions[name] = tool;
      }
      for (final entry in module.handlers().entries) {
        if (_handlers.containsKey(entry.key)) {
          throw StateError('Duplicate MCP tool handler: ${entry.key}');
        }
        _handlers[entry.key] = entry.value;
      }
    }
    if (_definitions.keys.any((name) => !_handlers.containsKey(name))) {
      throw StateError('An MCP tool has no handler');
    }
  }

  final McpToolContext context;
  final List<McpToolModule> modules = const [
    McpPlanTools(),
    McpHomeTools(),
    McpOrganizationTools(),
    McpShiftTools(),
    McpInsightTools(),
    McpJournalTools(),
    McpFinanceTools(),
    McpDataTools(),
  ];

  final Map<String, Map<String, Object?>> _definitions = {};
  final Map<String, McpToolHandler> _handlers = {};

  /// Tools visible to a new client for the current write setting.
  List<Map<String, Object?>> tools() {
    final writes = context.writesEnabled();
    return [
      for (final tool in _definitions.values)
        if (writes || _isReadOnly(tool)) tool,
    ];
  }

  /// Every tool name, including writes while temporarily disabled. The MCP page
  /// uses this to explain the available surface without pretending writes work.
  List<String> get allToolNames => _definitions.keys.toList(growable: false);

  List<String> get toolNames => [for (final tool in tools()) tool['name'] as String];

  bool isWrite(String name) {
    final definition = _definitions[name];
    return definition != null && !_isReadOnly(definition);
  }

  Map<String, Object?> definition(String name) {
    final tool = _definitions[name];
    if (tool == null) throw McpException.methodNotFound('Unknown tool: $name');
    return tool;
  }

  Future<Map<String, Object?>> call(String name, Map<String, Object?> arguments) async {
    final tool = definition(name);
    final handler = _handlers[name];
    if (handler == null) throw McpException.methodNotFound('Unknown tool: $name');
    if (isWrite(name) && !context.writesEnabled()) {
      throw const McpException.invalidParams('Write tools are disabled in Sundial settings');
    }
    _validateArguments(name, tool, arguments);
    return handler(context, arguments);
  }

  static bool _isReadOnly(Map<String, Object?> tool) {
    final annotations = tool['annotations'];
    if (annotations is! Map) return false;
    return annotations['readOnlyHint'] == true;
  }

  static void _validateArguments(String name, Map<String, Object?> tool, Map<String, Object?> arguments) {
    final schema = tool['inputSchema'];
    if (schema is! Map) throw const McpException.internal('Tool schema is invalid');
    final properties = schema['properties'];
    final allowed = properties is Map ? properties.keys.whereType<String>().toSet() : <String>{};
    for (final key in arguments.keys) {
      if (!allowed.contains(key)) {
        throw McpException.invalidParams('Unknown argument for $name: $key');
      }
    }
    final required = schema['required'];
    if (required is List) {
      for (final key in required.whereType<String>()) {
        if (!arguments.containsKey(key) || arguments[key] == null) {
          throw McpException.invalidParams('$key is required');
        }
      }
    }
    if (properties is Map) {
      for (final entry in arguments.entries) {
        final property = properties[entry.key];
        if (property is Map) _validateType(entry.key, entry.value, property);
      }
    }
  }

  static void _validateType(String name, Object? value, Map<Object?, Object?> schema) {
    if (value == null) {
      final type = schema['type'];
      final nullable = type is List && type.contains('null');
      if (type != null && !nullable) {
        throw McpException.invalidParams('$name must not be null');
      }
      return;
    }
    final type = schema['type'];
    final types = type is List ? type.whereType<String>() : (type is String ? [type] : const <String>[]);
    if (types.isEmpty) return;
    final valid = types.any(
      (candidate) => switch (candidate) {
        'string' => value is String,
        'integer' => value is int,
        'number' => value is num && value.toDouble().isFinite,
        'boolean' => value is bool,
        'array' => value is List,
        'object' => value is Map,
        _ => true,
      },
    );
    if (!valid) throw McpException.invalidParams('$name has the wrong type');
  }
}
