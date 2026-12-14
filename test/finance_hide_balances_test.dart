import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/widgets/sensitive_amount.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';

void main() {
  Widget host(Widget child, {bool hide = false}) => ProviderScope(
    overrides: [initialSettingsProvider.overrideWithValue(AppSettings(financeHideBalances: hide))],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    ),
  );

  testWidgets('amounts stay plain text while hide balances is off', (tester) async {
    await tester.pumpWidget(host(const FinanceAmountText('USD 2,400.53')));
    expect(find.text('USD 2,400.53'), findsOneWidget);
    expect(find.byType(ImageFiltered), findsNothing);
  });

  testWidgets('hide balances blurs the amount until it is tapped', (tester) async {
    await tester.pumpWidget(host(const FinanceAmountText('USD 2,400.53'), hide: true));
    await tester.pumpAndSettle();

    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(find.bySemanticsLabel('Tap to reveal'), findsOneWidget);

    await tester.tap(find.byType(FinanceAmountText));
    await tester.pumpAndSettle();

    expect(find.byType(ImageFiltered), findsNothing);
    expect(find.text('USD 2,400.53'), findsOneWidget);
  });

  testWidgets('a revealed session does not persist across containers', (tester) async {
    await tester.pumpWidget(host(const FinanceAmountText('USD 10.00'), hide: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FinanceAmountText));
    await tester.pumpAndSettle();
    expect(find.byType(ImageFiltered), findsNothing);

    // A fresh provider container (a relaunch) starts hidden again.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(host(const FinanceAmountText('USD 10.00'), hide: true));
    await tester.pumpAndSettle();
    expect(find.byType(ImageFiltered), findsOneWidget);
  });
}
