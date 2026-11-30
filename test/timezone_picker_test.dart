import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/core/timezone/timezone_picker.dart';

void main() {
  Widget host({required ValueChanged<BuildContext> onOpen}) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(onPressed: () => onOpen(context), child: const Text('open picker')),
        ),
      ),
    ),
  );

  Future<void> openPicker(WidgetTester tester, {required ValueChanged<BuildContext> onOpen}) async {
    await tester.pumpWidget(host(onOpen: onOpen));
    await tester.tap(find.text('open picker'));
    await tester.pumpAndSettle();
  }

  testWidgets('searches zones and returns the tapped IANA id', (tester) async {
    String? picked;
    await openPicker(
      tester,
      onOpen: (context) {
        showTimeZonePicker(
          context,
          selected: 'Europe/Madrid',
          title: 'Time zone',
          searchHint: 'Search city or region',
          deviceLabel: 'Device time zone',
          deviceZone: 'Europe/Madrid',
        ).then((value) => picked = value);
      },
    );

    await tester.enterText(find.byType(TextField), 'Madrid');
    await tester.pumpAndSettle();

    final row = find.descendant(of: find.byType(ListView), matching: find.text('Madrid'));
    expect(row, findsOneWidget);

    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(picked, 'Europe/Madrid');
  });

  testWidgets('shows the country flag for each zone', (tester) async {
    await openPicker(
      tester,
      onOpen: (context) {
        showTimeZonePicker(
          context,
          selected: 'Europe/Madrid',
          title: 'Time zone',
          searchHint: 'Search city or region',
          deviceLabel: 'Device time zone',
          deviceZone: 'Europe/Madrid',
        );
      },
    );

    await tester.enterText(find.byType(TextField), 'Madrid');
    await tester.pumpAndSettle();

    // The device zone and the Madrid row both resolve to Spain.
    expect(find.text('🇪🇸'), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), 'Bogota');
    await tester.pumpAndSettle();

    expect(find.text('🇨🇴'), findsOneWidget);
  });

  testWidgets('device row returns an empty zone id', (tester) async {
    String? picked;
    await openPicker(
      tester,
      onOpen: (context) {
        showTimeZonePicker(
          context,
          selected: 'Europe/Madrid',
          title: 'Time zone',
          searchHint: 'Search city or region',
          deviceLabel: 'Device time zone',
          deviceZone: 'Europe/Madrid',
        ).then((value) => picked = value);
      },
    );

    await tester.tap(find.text('Device time zone'));
    await tester.pumpAndSettle();

    expect(picked, '');
  });
}
