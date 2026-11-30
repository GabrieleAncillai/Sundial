import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/settings/pages/about_page.dart';
import 'package:sundial/theme/app_theme.dart';

void main() {
  testWidgets('About shows the Linux packaging attribution', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: SundialTheme.light,
        home: const Scaffold(body: AboutPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Linux AppImage packaging adapted from Streak by InlitX (GPL-3.0-only).'),
      findsOneWidget,
    );
  });
}
