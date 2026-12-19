import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/core/widgets/glass_kit.dart';
import 'package:sundial/core/widgets/ui_kit.dart' hide GlassSurface;
import 'package:sundial/theme/app_colors.dart';
import 'package:sundial/theme/app_radii.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/liquid_colors.dart';
import 'package:sundial/theme/sundial_style.dart';

Widget _liquidHost(
  Widget child, {
  Brightness brightness = Brightness.light,
  bool performanceMode = false,
  bool reduceTransparency = false,
}) {
  return MaterialApp(
    theme: SundialTheme.forStyle(
      SundialVisualStyle.liquid,
      brightness,
      performanceMode: performanceMode,
      reduceTransparency: reduceTransparency,
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

Widget _sheetHost(Future<void> Function(BuildContext context) onOpen) => MaterialApp(
  theme: SundialTheme.forStyle(SundialVisualStyle.liquid, Brightness.light),
  locale: const Locale('en'),
  localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Builder(
      builder: (context) => Center(
        child: ElevatedButton(onPressed: () => onOpen(context), child: const Text('Open')),
      ),
    ),
  ),
);

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('SoftCard is a glass card (${brightness.name})', (tester) async {
      final theme = SundialTheme.forStyle(SundialVisualStyle.liquid, brightness);
      final c = theme.extension<SundialColors>()!;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Center(child: SoftCard(child: Text('Liquid card'))),
          ),
        ),
      );

      final cardFinder = find.descendant(of: find.byType(SoftCard), matching: find.byType(LiquidCard));
      expect(cardFinder, findsOneWidget);
      expect(find.descendant(of: find.byType(SoftCard), matching: find.byType(BackdropFilter)), findsOneWidget);
      expect(find.descendant(of: find.byType(SoftCard), matching: find.byType(GlassSurface)), findsOneWidget);
      final card = tester.widget<LiquidCard>(cardFinder);
      expect(card.radius, SundialRadii.lg);
      expect(card.tint, isNull);
      expect(card.fill, isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Center(
              child: SoftCard(color: c.accentSoft, child: const Text('Tinted')),
            ),
          ),
        ),
      );
      expect(
        tester
            .widget<LiquidCard>(find.descendant(of: find.byType(SoftCard), matching: find.byType(LiquidCard)))
            .fill,
        c.accentSoft,
      );
      expect(find.byType(GlassSurface), findsNothing);
    });

    testWidgets('nav shelf is floating glass with a candy selected pill (${brightness.name})', (
      tester,
    ) async {
      final theme = SundialTheme.forStyle(SundialVisualStyle.liquid, brightness);
      final c = theme.extension<SundialColors>()!;
      final style = theme.extension<SundialStyleTheme>()!.style;
      var index = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Center(
                child: SizedBox(
                  width: 360,
                  height: SundialNavBar.height,
                  child: SundialNavBar(
                    index: index,
                    onSelected: (value) => setState(() => index = value),
                    items: const [
                      (icon: Icons.today_outlined, selectedIcon: Icons.today, label: 'Today'),
                      (icon: Icons.work_outline, selectedIcon: Icons.work, label: 'Work'),
                      (icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'Home'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final surface = tester.widget<GlassSurface>(
        find.descendant(of: find.byType(SundialNavBar), matching: find.byType(GlassSurface)),
      );
      expect(surface.spec?.floating, isTrue);
      expect(surface.blur, 14);
      expect(surface.radius, SundialRadii.xxl);
      expect(
        find.descendant(of: find.byType(SundialNavBar), matching: find.byType(BackdropFilter)),
        findsOneWidget,
      );

      final firstRect = tester.getRect(find.byKey(const ValueKey('nav-selected-lens')));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nav-selected-lens')),
          matching: find.byType(GlassCandyPill),
        ),
        findsOneWidget,
      );
      final pill = tester.widget<Container>(
        find.descendant(of: find.byType(GlassCandyPill), matching: find.byType(Container)),
      );
      expect((pill.decoration! as BoxDecoration).gradient, style.selectedGradient);
      expect(tester.widget<Text>(find.text('Today')).style?.color, c.onAccent);

      await tester.tap(find.text('Work'));
      await tester.pumpAndSettle();
      final secondRect = tester.getRect(find.byKey(const ValueKey('nav-selected-lens')));
      expect(secondRect.left, greaterThan(firstRect.left));
      expect(tester.widget<Text>(find.text('Work')).style?.color, c.onAccent);
    });

    testWidgets('segmented has a glass track and sliding candy thumb (${brightness.name})', (tester) async {
      final theme = SundialTheme.forStyle(SundialVisualStyle.liquid, brightness);
      final c = theme.extension<SundialColors>()!;
      final style = theme.extension<SundialStyleTheme>()!.style;
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Center(
                child: SundialSegmented<int>(
                  segments: const [
                    SundialSegment(value: 0, label: 'One'),
                    SundialSegment(value: 1, label: 'Two'),
                    SundialSegment(value: 2, label: 'Three'),
                  ],
                  selected: selected,
                  onChanged: (value) => setState(() => selected = value),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GlassSurface), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
      final thumbFinder = find.byKey(const ValueKey('segmented-thumb'));
      expect(thumbFinder, findsOneWidget);
      final thumb = tester.widget<Container>(thumbFinder);
      expect((thumb.decoration! as BoxDecoration).gradient, style.selectedGradient);
      expect(tester.widget<Text>(find.text('One')).style?.color, c.onAccent);
      expect(tester.widget<Text>(find.text('Two')).style?.color, c.textSecondary);
      expect(LiquidTokens.contrast(c.accent, c.onAccent), greaterThanOrEqualTo(4.5));

      final firstX = tester.getCenter(thumbFinder).dx;
      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();
      final secondX = tester.getCenter(thumbFinder).dx;
      expect(secondX, greaterThan(firstX));
      expect(tester.widget<Text>(find.text('Two')).style?.color, c.onAccent);
    });

    testWidgets('TinySwitch has a glass track, white thumb and accent fill (${brightness.name})', (
      tester,
    ) async {
      final theme = SundialTheme.forStyle(SundialVisualStyle.liquid, brightness);
      final c = theme.extension<SundialColors>()!;
      final style = theme.extension<SundialStyleTheme>()!.style;
      var value = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Center(
                child: TinySwitch(
                  value: value,
                  semanticLabel: 'Liquid switch',
                  onChanged: (next) => setState(() => value = next),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final trackFinder = find.byKey(const ValueKey('tiny-switch-track'));
      expect(trackFinder, findsOneWidget);
      expect(find.descendant(of: trackFinder, matching: find.byType(BackdropFilter)), findsNothing);
      final before = tester.widget<Container>(trackFinder);
      final offColor = (before.decoration! as BoxDecoration).color!;
      expect(offColor, isNot(c.accent));

      final thumbFinder = find.byKey(const ValueKey('tiny-switch-thumb'));
      final thumb = tester.widget<Container>(thumbFinder);
      final thumbColor = (thumb.decoration! as BoxDecoration).color!;
      expect(LiquidTokens.luminance(thumbColor), greaterThan(0.75));
      final firstX = tester.getCenter(thumbFinder).dx;

      await tester.tap(find.bySemanticsLabel('Liquid switch'));
      await tester.pumpAndSettle();
      expect(value, isTrue);
      final after = tester.widget<Container>(trackFinder);
      expect((after.decoration! as BoxDecoration).color, c.accent);
      expect(tester.getCenter(thumbFinder).dx, greaterThan(firstX));
      expect(style.isLiquid, isTrue);
    });

    testWidgets('fields are glass wells and show an accent focus rim (${brightness.name})', (tester) async {
      final theme = SundialTheme.forStyle(SundialVisualStyle.liquid, brightness);
      final c = theme.extension<SundialColors>()!;
      final controller = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: SundialSearchField(
                  controller: controller,
                  focusNode: focusNode,
                  hint: 'Search',
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );

      final well = tester.widget<GlassSurface>(find.byType(GlassSurface));
      expect(well.radius, 16);
      expect(well.blur, 8);
      expect(well.dim, Colors.transparent);
      Color rimColor() {
        final rim = tester.widget<DecoratedBox>(find.byKey(const ValueKey('glass-well-rim')));
        return ((rim.decoration as BoxDecoration).border! as Border).top.color;
      }

      expect(rimColor(), isNot(c.accent));
      focusNode.requestFocus();
      await tester.pump();
      expect(rimColor(), c.accent);
    });
  }

  testWidgets('text, select and date fields use inset glass wells', (tester) async {
    final theme = SundialTheme.forStyle(SundialVisualStyle.liquid, Brightness.light);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                SundialTextField(label: 'Title', controller: controller, hintText: 'Name'),
                const SizedBox(height: 12),
                SundialSelectField(label: 'Space', valueLabel: 'Work', onTap: () => taps++),
                const SizedBox(height: 12),
                SundialDateField(label: 'Date', valueLabel: 'Today', onTap: () => taps++),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.byType(GlassSurface), findsNWidgets(3));

    await tester.tap(find.byType(TextFormField));
    await tester.pump();
    var rim = tester.widget<DecoratedBox>(find.byKey(const ValueKey('glass-well-rim')).first);
    expect(((rim.decoration as BoxDecoration).border! as Border).top.color, SundialColors.liquidLight.accent);

    await tester.tap(find.text('Work'));
    await tester.pump();
    expect(taps, 1);
    await tester.tap(find.text('Today'));
    await tester.pump();
    expect(taps, 2);
  });

  testWidgets('progress bar uses a glass track with a candy fill', (tester) async {
    await tester.pumpWidget(
      _liquidHost(
        const SizedBox(width: 220, child: SundialProgressBar(value: 0.5)),
        brightness: Brightness.dark,
      ),
    );
    final track = find.byKey(const ValueKey('progress-glass-track'));
    expect(track, findsOneWidget);
    expect(tester.widget<Container>(track), isNotNull);
    expect(find.descendant(of: track, matching: find.byType(BackdropFilter)), findsNothing);
  });

  testWidgets('GlassIconButton is a circular floating glass button', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _liquidHost(GlassIconButton(icon: Icons.add, tooltip: 'Add', onTap: () => taps++)),
    );
    final surface = tester.widget<GlassSurface>(find.byType(GlassSurface));
    expect(surface.radius, 20);
    expect(surface.blur, 10);
    expect(surface.spec?.floating, isTrue);
    expect(find.byType(GlassPress), findsOneWidget);
    await tester.tap(find.byTooltip('Add'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('empty state and notice sit on glass in Liquid', (tester) async {
    await tester.pumpWidget(
      _liquidHost(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 340,
              child: AppEmptyState(icon: Icons.event_note, title: 'Nothing planned', compact: true),
            ),
            SizedBox(
              width: 340,
              child: SundialNotice(text: 'Could not load', tone: SundialNoticeTone.danger),
            ),
          ],
        ),
      ),
    );
    expect(find.byType(LiquidCard), findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppEmptyState), matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );
    final notice = tester.widget<GlassSurface>(
      find.descendant(of: find.byType(SundialNotice), matching: find.byType(GlassSurface)),
    );
    expect(notice.radius, SundialRadii.pill);
    expect(notice.spec?.floating, isTrue);
  });

  testWidgets('the sheet is a floating glass panel with a handle', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _sheetHost(
        (context) => showAppSheet<void>(
          context: context,
          builder: (_) => const AppSheet(title: 'Reminders', children: [Text('At the start time')]),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-sheet-compact')), findsOneWidget);
    expect(find.byType(SheetHandle), findsOneWidget);
    final surface = tester.widget<GlassSurface>(
      find.descendant(of: find.byType(AppSheet), matching: find.byType(GlassSurface)),
    );
    expect(surface.radius, 32);
    expect(surface.blur, 12);
    expect(surface.spec?.menu, isTrue);
    expect(surface.spec?.floating, isTrue);
    expect(find.descendant(of: find.byType(AppSheet), matching: find.byType(BackdropFilter)), findsOneWidget);
  });

  testWidgets('the wide dialog is glass with a 28 radius panel', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _sheetHost(
        (context) => showAppSheet<void>(
          context: context,
          builder: (_) => const AppSheet(title: 'Reminders', children: [Text('At the start time')]),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final wide = find.byKey(const ValueKey('app-sheet-wide'));
    expect(wide, findsOneWidget);
    final surface = tester.widget<GlassSurface>(
      find.descendant(of: wide, matching: find.byType(GlassSurface)),
    );
    expect(surface.radius, 28);
    expect(surface.blur, 12);
    expect(surface.spec?.menu, isTrue);
    expect(surface.spec?.floating, isTrue);
  });

  testWidgets('the overflow menu uses the menu glass spec', (tester) async {
    await tester.pumpWidget(
      _liquidHost(
        SundialMenuButton<String>(
          headerTitle: 'Milk',
          headerCaption: '2 bottles',
          onSelected: (_) {},
          actions: const [SundialMenuAction(value: 'edit', label: 'Edit', icon: Icons.edit_outlined)],
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();

    final frame = find.byKey(const ValueKey('sundial-aero-menu-frame'));
    expect(frame, findsOneWidget);
    final surface = tester.widget<GlassSurface>(
      find.descendant(of: frame, matching: find.byType(GlassSurface)),
    );
    expect(surface.radius, 20);
    expect(surface.blur, 12);
    expect(surface.spec?.menu, isTrue);
    expect(surface.spec?.floating, isTrue);
    expect(surface.spec?.hasLens, isFalse);
    expect(find.descendant(of: frame, matching: find.byType(BackdropFilter)), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
  });

  testWidgets('performance mode draws every kit glass solid without BackdropFilter', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: SundialTheme.forStyle(SundialVisualStyle.liquid, Brightness.light, performanceMode: true),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const SoftCard(child: Text('Card')),
                const SizedBox(height: 12),
                SizedBox(
                  width: 320,
                  height: SundialNavBar.height,
                  child: SundialNavBar(
                    index: 0,
                    onSelected: (_) {},
                    items: const [
                      (icon: Icons.today_outlined, selectedIcon: Icons.today, label: 'Today'),
                      (icon: Icons.work_outline, selectedIcon: Icons.work, label: 'Work'),
                      (icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'Home'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SundialSearchField(controller: controller, hint: 'Search', onChanged: (_) {}),
                const SizedBox(height: 12),
                SundialSegmented<int>(
                  segments: const [
                    SundialSegment(value: 0, label: 'One'),
                    SundialSegment(value: 1, label: 'Two'),
                  ],
                  selected: 0,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 12),
                const TinySwitch(value: true, onChanged: null, semanticLabel: 'Switch'),
                const SizedBox(height: 12),
                const SizedBox(width: 200, child: SundialProgressBar(value: 0.4)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BackdropFilter), findsNothing);
    final surfaces = tester.widgetList<GlassSurface>(find.byType(GlassSurface));
    expect(surfaces, isNotEmpty);
    for (final surface in surfaces) {
      expect(surface.spec?.solid, isTrue);
    }
  });

  testWidgets('reduce transparency also yields solid glass with no BackdropFilter', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: SundialTheme.forStyle(SundialVisualStyle.liquid, Brightness.dark, reduceTransparency: true),
        home: const Scaffold(
          body: Center(child: SoftCard(child: Text('Solid'))),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(LiquidCard), findsOneWidget);
    // A glass chrome control still present: it must be drawn solid too.
    await tester.pumpWidget(
      MaterialApp(
        theme: SundialTheme.forStyle(SundialVisualStyle.liquid, Brightness.dark, reduceTransparency: true),
        home: Scaffold(
          body: Center(
            child: GlassIconButton(icon: Icons.add, tooltip: 'Add', onTap: () {}),
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.widget<GlassSurface>(find.byType(GlassSurface)).spec?.solid, isTrue);
  });
}
