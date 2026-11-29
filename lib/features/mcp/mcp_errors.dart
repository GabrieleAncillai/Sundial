/// A JSON-RPC error that is safe to return to an MCP client.
class McpException implements Exception {
  const McpException(this.code, this.message);

  final int code;
  final String message;

  const McpException.invalidParams(String message) : this(-32602, message);
  const McpException.invalidRequest(String message) : this(-32600, message);
  const McpException.methodNotFound(String message) : this(-32601, message);
  const McpException.internal(String message) : this(-32603, message);

  @override
  String toString() => message;
}
