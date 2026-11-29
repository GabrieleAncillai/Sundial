import 'mcp_validation.dart';

/// Shared `limit`/`cursor` schema for paginated list tools.
const mcpPaginationProperties = <String, Object?>{
  'limit': {
    'type': 'integer',
    'minimum': 1,
    'maximum': McpPagination.maxLimit,
    'default': McpPagination.defaultLimit,
  },
  'cursor': {'type': 'string', 'description': 'Opaque cursor returned by the preceding page.'},
};

/// Builds the MCP tool metadata shared by every feature module.
Map<String, Object?> mcpToolDefinition(
  String name,
  String description,
  Map<String, Object?> properties, {
  List<String> required = const <String>[],
  bool write = false,
  bool destructive = false,
  bool idempotent = false,
}) {
  return {
    'name': name,
    'title': name,
    'description': description,
    'inputSchema': {
      'type': 'object',
      'properties': {
        ...properties,
        if (write)
          'idempotencyKey': {
            'type': 'string',
            'minLength': 1,
            'maxLength': 128,
            'description': 'Optional retry key. Reusing it with different arguments is rejected.',
          },
      },
      if (required.isNotEmpty) 'required': required,
      'additionalProperties': false,
    },
    'outputSchema': {'type': 'object', 'additionalProperties': true},
    'annotations': {
      'readOnlyHint': !write,
      'destructiveHint': destructive,
      'idempotentHint': idempotent,
      'openWorldHint': false,
    },
  };
}
