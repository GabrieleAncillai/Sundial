import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/stats/report_data.dart'
    show ReportActivity, ReportActivityStatus, ReportData, ReportDetail, ReportRow;
import 'package:sundial/features/stats/report_writer.dart' show ReportWriter;
import 'package:sundial_core/sundial_core.dart' show EntryKind, initializeTimeZones, localDateTimeAt;

void main() {
  setUpAll(initializeTimeZones);

  late ReportData data;

  setUp(() {
    data = ReportData(
      title: 'Work report',
      rangeLabel: '2026-11-01 \u2013 2026-11-07',
      scopeLabel: 'Jobs: Office',
      generatedAt: DateTime(2026, 11, 12, 9, 30),
      totalTracked: const Duration(hours: 5, minutes: 30),
      completedTasks: 2,
      openTasks: 1,
      rows: const [
        ReportRow(label: 'Day job', tracked: Duration(hours: 3, minutes: 30), completed: 1),
        ReportRow(label: 'Home', tracked: Duration(hours: 2), completed: 1),
      ],
      activities: [
        ReportActivity(
          date: DateTime(2026, 11, 2),
          start: DateTime(2026, 11, 2, 9, 15),
          end: DateTime(2026, 11, 2, 11, 45),
          tracked: const Duration(hours: 2, minutes: 30),
          title: 'Quarterly "review", part 1',
          space: 'Work',
          context: 'Office',
          project: 'Day job',
          status: ReportActivityStatus.completed,
          kind: EntryKind.task,
        ),
        ReportActivity(
          date: DateTime(2026, 11, 3),
          start: DateTime(2026, 11, 3, 13),
          end: DateTime(2026, 11, 3, 16),
          tracked: const Duration(hours: 3),
          title: 'Groceries\nand meal prep',
          space: 'Home',
          context: 'Errands',
          status: ReportActivityStatus.completed,
          kind: EntryKind.task,
        ),
        ReportActivity(
          date: DateTime(2026, 11, 4),
          tracked: Duration.zero,
          title: 'Water plants',
          space: 'Home',
          context: 'Errands',
          status: ReportActivityStatus.open,
          kind: EntryKind.task,
        ),
      ],
      details: [
        ReportDetail(
          date: DateTime(2026, 11, 2),
          start: DateTime(2026, 11, 2, 9, 15),
          end: DateTime(2026, 11, 2, 11, 45),
          duration: const Duration(hours: 2, minutes: 30),
          title: 'Quarterly "review", part 1',
          space: 'Work',
          context: 'Office',
          project: 'Day job',
        ),
        ReportDetail(
          date: DateTime(2026, 11, 3),
          start: DateTime(2026, 11, 3, 13),
          end: DateTime(2026, 11, 3, 16),
          duration: const Duration(hours: 3),
          title: 'Groceries\nand meal prep',
          space: 'Home',
          context: 'Errands',
        ),
      ],
      profileLabel: 'Sam',
    );
  });

  test('summary PDF is a PDF document', () async {
    final bytes = await ReportWriter.summaryPdf(data);

    expect(bytes, isNotEmpty);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('detailed PDF includes activities and sessions', () async {
    final bytes = await ReportWriter.detailedPdf(data);

    expect(bytes, isNotEmpty);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(bytes.length, greaterThan(2000));
  });

  test('CSV has the activity header, CRLF endings and RFC 4180 escaping', () {
    final csv = ReportWriter.csv(data);

    expect(csv, startsWith('Date,Status,Space,Context,Project,Task,Start,End,Duration,Tracked\r\n'));
    expect(
      csv,
      contains(
        '2026-11-02,Completed,Work,Office,Day job,"Quarterly ""review"", part 1",09:15,11:45,2:30,2:30\r\n',
      ),
    );
    expect(
      csv,
      contains('2026-11-03,Completed,Home,Errands,,"Groceries\nand meal prep",13:00,16:00,3:00,3:00\r\n'),
    );
    expect(csv, contains('2026-11-04,Open,Home,Errands,,Water plants,,,,0:00\r\n'));
    expect(csv.split('\r\n').length, 5);
    expect(csv.codeUnitAt(0), isNot(0xFEFF));
  });

  test('summary CSV reconciles rows, shares and the total', () {
    final csv = ReportWriter.summaryCsv(data);
    final lines = csv.split('\r\n').where((line) => line.isNotEmpty).toList();

    expect(lines.first, 'Group,Tracked,Share,Completed');
    expect(lines, contains('Home,2:00,36.4%,1'));
    expect(lines, contains('Day job,3:30,63.6%,1'));
    expect(lines.last, 'Total,5:30,100%,2');
    expect(csv.codeUnitAt(0), isNot(0xFEFF));
  });

  test('summary CSV follows the report language', () {
    final spanish = ReportData(
      title: 'Informe',
      rangeLabel: '2026-11-01 \u2013 2026-11-07',
      generatedAt: DateTime(2026, 11, 12),
      totalTracked: const Duration(hours: 1),
      completedTasks: 1,
      openTasks: 0,
      rows: const [ReportRow(label: 'Trabajo', tracked: Duration(hours: 1), completed: 1)],
      details: const [],
      languageCode: 'es',
    );

    final csv = ReportWriter.summaryCsv(spanish);
    expect(csv, startsWith('Grupo,Tiempo,Porcentaje,Completadas\r\n'));
    expect(csv, endsWith('Total,1:00,100%,1\r\n'));
  });

  test('durations above 24 hours keep the H:MM shape', () {
    final long = ReportData(
      title: 'Long range',
      rangeLabel: '2026-11-01 \u2013 2026-11-30',
      generatedAt: DateTime(2026, 12, 1),
      totalTracked: const Duration(hours: 27, minutes: 5),
      completedTasks: 1,
      openTasks: 0,
      rows: const [ReportRow(label: 'Work', tracked: Duration(hours: 27, minutes: 5), completed: 1)],
      activities: [
        ReportActivity(
          date: DateTime(2026, 11, 30),
          start: DateTime(2026, 11, 30, 8),
          end: DateTime(2026, 12, 1, 11, 5),
          tracked: const Duration(hours: 27, minutes: 5),
          title: 'Long session',
          space: 'Work',
          status: ReportActivityStatus.completed,
          kind: EntryKind.event,
        ),
      ],
      details: [
        ReportDetail(
          date: DateTime(2026, 11, 30),
          start: DateTime(2026, 11, 30, 8),
          end: DateTime(2026, 12, 1, 11, 5),
          duration: const Duration(hours: 27, minutes: 5),
          title: 'Long session',
          space: 'Work',
        ),
      ],
    );

    expect(ReportWriter.csv(long), endsWith(',27:05\r\n'));
  });

  test('detailed CSV uses the report language', () {
    final spanish = ReportData(
      title: 'Informe',
      rangeLabel: '2026-11-01 \u2013 2026-11-07',
      generatedAt: DateTime(2026, 11, 12),
      totalTracked: const Duration(hours: 1),
      completedTasks: 1,
      openTasks: 0,
      rows: const [],
      activities: [
        ReportActivity(
          date: DateTime(2026, 11, 2),
          start: DateTime(2026, 11, 2, 9),
          end: DateTime(2026, 11, 2, 10),
          tracked: const Duration(hours: 1),
          title: 'Revisión',
          space: 'Trabajo',
          status: ReportActivityStatus.completed,
          kind: EntryKind.task,
        ),
      ],
      details: [
        ReportDetail(
          date: DateTime(2026, 11, 2),
          start: DateTime(2026, 11, 2, 9),
          end: DateTime(2026, 11, 2, 10),
          duration: const Duration(hours: 1),
          title: 'Revisión',
          space: 'Trabajo',
        ),
      ],
      languageCode: 'es',
    );

    final csv = ReportWriter.csv(spanish);
    expect(
      csv,
      startsWith('Fecha,Estado,Espacio,Contexto,Proyecto,Tarea,Inicio,Fin,Duración,Registrado\r\n'),
    );
    expect(csv, contains('2026-11-02,Completada,Trabajo,,,Revisión,09:00,10:00,1:00,1:00\r\n'));
  });

  test('formats the generated date on the viewer-local day near a UTC midnight', () {
    // 02:30 UTC on 13 November is 21:30 on 12 November in America/Bogota.
    final utcInstant = DateTime.utc(2026, 11, 13, 2, 30);
    final viewerLocal = localDateTimeAt(utcInstant, 'America/Bogota');
    expect(viewerLocal.day, 12);
    expect(ReportWriter.formatDate(viewerLocal, 'yyyy-MM-dd', 'en'), '2026-11-12');
    expect(ReportWriter.formatDate(viewerLocal, 'dd MMM yyyy', 'en'), '12 Nov 2026');
  });
}
