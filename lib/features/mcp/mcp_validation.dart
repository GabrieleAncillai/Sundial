import 'dart:convert';
import 'dart:math' as math;

import 'package:sundial_core/sundial_core.dart';

import 'mcp_errors.dart';

/// Strict argument readers shared by every MCP tool.
///
/// The advertised JSON Schema is not enforced by the server automatically, so
/// these readers reject wrong types instead of silently changing user intent.
abstract final class McpArguments {
  static Map<String, Object?> object(Map<String, Object?> arguments, String name, {bool optional = false}) {
    final value = arguments[name];
    if (value == null && optional) return const <String, Object?>{};
    if (value is! Map) throw McpException.invalidParams('$name must be an object');
    return Map<String, Object?>.from(value);
  }

  static List<Object?> list(Map<String, Object?> arguments, String name, {bool optional = false}) {
    final value = arguments[name];
    if (value == null && optional) return const <Object?>[];
    if (value is! List) throw McpException.invalidParams('$name must be an array');
    return value;
  }

  static String string(Map<String, Object?> arguments, String name, {bool optional = false, int? maxLength}) {
    final value = arguments[name];
    if (value == null && optional) return '';
    if (value is! String) throw McpException.invalidParams('$name must be a string');
    final trimmed = value.trim();
    if (!optional && trimmed.isEmpty) throw McpException.invalidParams('$name is required');
    if (maxLength != null && value.length > maxLength) {
      throw McpException.invalidParams('$name must be at most $maxLength characters');
    }
    return trimmed;
  }

  static String? nullableString(
    Map<String, Object?> arguments,
    String name, {
    bool present = false,
    int? maxLength,
  }) {
    if (!arguments.containsKey(name)) return null;
    final value = arguments[name];
    if (value == null) return null;
    if (value is! String) throw McpException.invalidParams('$name must be a string or null');
    if (maxLength != null && value.length > maxLength) {
      throw McpException.invalidParams('$name must be at most $maxLength characters');
    }
    return present ? value : value.trim();
  }

  static bool boolean(Map<String, Object?> arguments, String name, {bool? fallback, bool optional = false}) {
    final value = arguments[name];
    if (value == null && fallback != null) return fallback;
    if (value == null && optional) return false;
    if (value is! bool) throw McpException.invalidParams('$name must be a boolean');
    return value;
  }

  static int integer(
    Map<String, Object?> arguments,
    String name, {
    int? fallback,
    int? min,
    int? max,
    bool optional = false,
  }) {
    final value = arguments[name];
    if (value == null && fallback != null) return fallback;
    if (value == null && optional) return 0;
    if (value is! int) throw McpException.invalidParams('$name must be an integer');
    if (min != null && value < min) throw McpException.invalidParams('$name must be at least $min');
    if (max != null && value > max) throw McpException.invalidParams('$name must be at most $max');
    return value;
  }

  static int? nullableInt(Map<String, Object?> arguments, String name, {int? min, int? max}) {
    if (!arguments.containsKey(name)) return null;
    final value = arguments[name];
    if (value == null) return null;
    if (value is! int) throw McpException.invalidParams('$name must be an integer or null');
    if (min != null && value < min) throw McpException.invalidParams('$name must be at least $min');
    if (max != null && value > max) throw McpException.invalidParams('$name must be at most $max');
    return value;
  }

  static double number(
    Map<String, Object?> arguments,
    String name, {
    double? fallback,
    double? min,
    double? max,
    bool optional = false,
  }) {
    final value = arguments[name];
    if (value == null && fallback != null) return fallback;
    if (value == null && optional) return 0;
    if (value is! num || !value.toDouble().isFinite) {
      throw McpException.invalidParams('$name must be a finite number');
    }
    final result = value.toDouble();
    if (min != null && result < min) throw McpException.invalidParams('$name must be at least $min');
    if (max != null && result > max) throw McpException.invalidParams('$name must be at most $max');
    return result;
  }

  static LocalDate date(
    Map<String, Object?> arguments,
    String name, {
    LocalDate? fallback,
    bool optional = false,
  }) {
    final value = arguments[name];
    if (value == null && fallback != null) return fallback;
    if (value == null && optional) throw McpException.invalidParams('$name is required');
    if (value is! String) throw McpException.invalidParams('$name must be YYYY-MM-DD');
    try {
      return LocalDate.parse(value);
    } on FormatException {
      throw McpException.invalidParams('$name must be YYYY-MM-DD');
    }
  }

  static LocalDate? nullableDate(Map<String, Object?> arguments, String name) {
    if (!arguments.containsKey(name)) return null;
    final value = arguments[name];
    if (value == null) return null;
    if (value is! String) throw McpException.invalidParams('$name must be YYYY-MM-DD or null');
    try {
      return LocalDate.parse(value);
    } on FormatException {
      throw McpException.invalidParams('$name must be YYYY-MM-DD or null');
    }
  }

  static T enumValue<T extends Enum>(
    Map<String, Object?> arguments,
    String name,
    List<T> values, {
    T? fallback,
    bool optional = false,
  }) {
    final value = arguments[name];
    if (value == null && fallback != null) return fallback;
    if (value == null && optional) throw McpException.invalidParams('$name is required');
    if (value is! String) throw McpException.invalidParams('$name must be a string');
    for (final candidate in values) {
      if (candidate.name == value) return candidate;
    }
    throw McpException.invalidParams('Unknown $name: $value');
  }

  static Set<String> stringSet(Map<String, Object?> arguments, String name, {bool optional = false}) {
    final values = list(arguments, name, optional: optional);
    final result = <String>{};
    for (final value in values) {
      if (value is! String || value.trim().isEmpty) {
        throw McpException.invalidParams('$name must contain non-empty strings');
      }
      result.add(value.trim());
    }
    return result;
  }

  static int color(Map<String, Object?> arguments, String name, {int? fallback}) {
    final value = arguments[name];
    if (value == null && fallback != null) return fallback;
    if (value is! int || value < 0 || value > 0xFFFFFFFF) {
      throw McpException.invalidParams('$name must be an ARGB integer');
    }
    return value;
  }
}

/// Opaque offset pagination. The fingerprint prevents a cursor from being
/// reused accidentally with a different filter or tool.
abstract final class McpPagination {
  static const defaultLimit = 50;
  static const maxLimit = 200;

  static int limit(Map<String, Object?> arguments) =>
      McpArguments.integer(arguments, 'limit', fallback: defaultLimit, min: 1, max: maxLimit);

  static String? cursor(Map<String, Object?> arguments) {
    final value = arguments['cursor'];
    if (value == null) return null;
    if (value is! String || value.length > 512) {
      throw McpException.invalidParams('cursor must be an opaque string');
    }
    return value;
  }

  static ({List<T> items, String? nextCursor}) page<T>(
    List<T> items,
    Map<String, Object?> arguments, {
    required String fingerprint,
  }) {
    final requested = cursor(arguments);
    var offset = 0;
    if (requested != null) {
      try {
        final decoded = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(requested))));
        if (decoded is! Map || decoded['fingerprint'] != fingerprint) {
          throw const FormatException('cursor does not match this query');
        }
        offset = decoded['offset'] as int;
        if (offset < 0 || offset > items.length) throw const FormatException('invalid offset');
      } on Object {
        throw McpException.invalidParams('Invalid cursor for this query');
      }
    }
    final count = limit(arguments);
    final end = math.min(items.length, offset + count);
    final next = end < items.length
        ? base64Url.encode(utf8.encode(jsonEncode({'fingerprint': fingerprint, 'offset': end})))
        : null;
    return (items: items.sublist(offset, end), nextCursor: next);
  }

  static String fingerprint(String tool, Map<String, Object?> arguments) {
    final filtered = Map<String, Object?>.from(arguments)
      ..remove('cursor')
      ..remove('limit');
    final keys = filtered.keys.toList()..sort();
    return base64Url.encode(
      utf8.encode(
        jsonEncode([
          tool,
          for (final key in keys) ...[key, filtered[key]],
        ]),
      ),
    );
  }
}
