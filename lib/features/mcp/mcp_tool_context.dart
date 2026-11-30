import 'package:sundial_core/sundial_core.dart';

import '../../models/app_settings.dart';
import '../../services/planner_repository.dart';
import 'mcp_errors.dart';

/// Dependencies and lifecycle shared by all MCP tool modules.
class McpToolContext {
  McpToolContext({
    required this.repository,
    required this.deviceTimeZone,
    required this.settings,
    required this.clock,
    required this.writesEnabled,
    required this.afterWrite,
  });

  final PlannerRepository repository;
  final String Function() deviceTimeZone;
  final AppSettings Function() settings;
  final DateTime Function() clock;
  final bool Function() writesEnabled;
  final Future<void> Function() afterWrite;

  LocalDate get today => localDateAt(clock(), deviceTimeZone());

  void requireWrites() {
    if (!writesEnabled()) {
      throw const McpException.invalidParams('Write tools are disabled in Sundial settings');
    }
  }

  Future<Map<String, Object?>> write(Future<Map<String, Object?>> Function() action) async {
    requireWrites();
    final result = await action();
    await afterWrite();
    return result;
  }
}

typedef McpToolHandler = Future<Map<String, Object?>> Function(
  McpToolContext context,
  Map<String, Object?> arguments,
);

/// One feature-owned tool module. The server aggregates catalogs and handlers;
/// feature modules never perform transport, authentication or SQL work.
abstract class McpToolModule {
  List<Map<String, Object?>> tools();
  Map<String, McpToolHandler> handlers();
}
