import 'package:sundial_core/sundial_core.dart';

/// A read-only snapshot returned by a paired device.
///
/// It is display data, not a merged copy: Sundial keeps every device's plan
/// separate and asks the owner over the LAN.
class RemoteSnapshot {
  const RemoteSnapshot({
    required this.deviceId,
    required this.deviceName,
    required this.fetchedAt,
    required this.date,
    required this.todayEntries,
    required this.todayShifts,
    this.nextShiftLabel,
    this.nextShiftStart,
    required this.openShopping,
    this.contextCount = 0,
    this.projectCount = 0,
    this.homeItemCount = 0,
    this.shoppingItemCount = 0,
    this.payload = const <String, Object?>{},
  });

  final String deviceId;
  final String deviceName;
  final DateTime fetchedAt;
  final LocalDate date;
  final List<String> todayEntries;
  final List<String> todayShifts;
  final String? nextShiftLabel;
  final DateTime? nextShiftStart;
  final int openShopping;
  final int contextCount;
  final int projectCount;
  final int homeItemCount;
  final int shoppingItemCount;

  /// The full read-only query payload, kept so a restart can show the same
  /// snapshot without calling the peer again.
  final Map<String, Object?> payload;

  factory RemoteSnapshot.fromPayload({
    required String deviceId,
    required String deviceName,
    required DateTime fetchedAt,
    required Map<String, Object?> data,
  }) {
    final rawToday = data['today'];
    final today = rawToday is Map<Object?, Object?>
        ? Map<String, Object?>.from(rawToday)
        : const <String, Object?>{};
    final entries = <String>[];
    for (final raw in (today['entries'] as List<Object?>?) ?? const <Object?>[]) {
      if (raw is! Map<Object?, Object?>) continue;
      final entry = raw['entry'];
      if (entry is Map<Object?, Object?> && entry['title'] is String) {
        entries.add(entry['title'] as String);
      }
    }
    final shifts = <String>[];
    for (final raw in (today['shifts'] as List<Object?>?) ?? const <Object?>[]) {
      if (raw is! Map<Object?, Object?>) continue;
      final name = raw['patternName'] is String ? raw['patternName'] as String : 'Shift';
      final label = raw['label'] is String && (raw['label'] as String).isNotEmpty ? ' · ${raw['label']}' : '';
      shifts.add('$name$label');
    }

    String? nextShiftLabel;
    DateTime? nextShiftStart;
    final nextShifts = (data['nextShifts'] as List<Object?>?) ?? const <Object?>[];
    if (nextShifts.isNotEmpty && nextShifts.first is Map<Object?, Object?>) {
      final first = Map<String, Object?>.from(nextShifts.first as Map<Object?, Object?>);
      final name = first['patternName'] is String ? first['patternName'] as String : 'Shift';
      final label = first['label'] is String && (first['label'] as String).isNotEmpty
          ? ' · ${first['label']}'
          : '';
      nextShiftLabel = '$name$label';
      nextShiftStart = DateTime.tryParse('${first['startAt']}');
    }

    return RemoteSnapshot(
      deviceId: deviceId,
      deviceName: deviceName,
      fetchedAt: fetchedAt,
      date: _dateFrom(data, fetchedAt),
      todayEntries: entries,
      todayShifts: shifts,
      nextShiftLabel: nextShiftLabel,
      nextShiftStart: nextShiftStart,
      openShopping: data['openShopping'] is int ? data['openShopping'] as int : 0,
      contextCount: (data['contexts'] as List?)?.length ?? 0,
      projectCount: (data['projects'] as List?)?.length ?? 0,
      homeItemCount: (data['home'] as List?)?.length ?? 0,
      shoppingItemCount: (data['shopping'] as List?)?.length ?? 0,
      payload: data,
    );
  }

  static LocalDate _dateFrom(Map<String, Object?> data, DateTime fetchedAt) {
    try {
      return LocalDate.parse('${data['date']}');
    } on FormatException {
      return LocalDate.fromDateTime(fetchedAt.toLocal());
    }
  }
}
