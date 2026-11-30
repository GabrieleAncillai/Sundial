import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/core/widgets/ui_kit.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );

  testWidgets('shows a bounded first page and reveals the rest', (tester) async {
    final items = [for (var index = 0; index < 45; index++) index];

    await tester.pumpWidget(
      host(
        SundialPagedList<int>(
          items: items,
          initialVisible: 20,
          itemBuilder: (context, item, index) => Text('row $item'),
        ),
      ),
    );

    expect(find.text('row 19'), findsOneWidget);
    expect(find.text('row 20'), findsNothing);
    expect(find.text('Show 25 more'), findsOneWidget);

    await tester.tap(find.text('Show 25 more'));
    await tester.pump();

    expect(find.text('row 39'), findsOneWidget);
    expect(find.text('Show 5 more'), findsOneWidget);

    await tester.ensureVisible(find.text('Show 5 more'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 5 more'));
    await tester.pump();

    expect(find.text('row 44'), findsOneWidget);
    expect(find.textContaining('more'), findsNothing);
  });

  testWidgets('renders a short list without a show-more action', (tester) async {
    await tester.pumpWidget(
      host(
        SundialPagedList<int>(
          items: const [1, 2, 3],
          itemBuilder: (context, item, index) => Text('row $item'),
        ),
      ),
    );

    expect(find.text('row 3'), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);
  });
}
