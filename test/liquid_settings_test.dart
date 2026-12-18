import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/core/sound/sound_service.dart';
import 'package:sundial/core/widgets/ui_kit.dart';
import 'package:sundial/features/settings/pages/settings_detail_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/visual_style.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  Future<ProviderContainer> pumpSection(
    WidgetTester tester, {
    required AppSettings settings,
    SettingsDetailSection section = SettingsDetailSection.appearance,
    Size? size,
  }) async {
    if (size != null) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    final database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(database.close);
    await database.seedDefaults();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: _SettingsHost(child: SettingsDetailPage(section: section)),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(SettingsDetailPage)));
  }

  testWidgets('the style row offers Classic, Aero and Liquid wired to setVisualStyle', (tester) async {
    final container = await pumpSection(tester, settings: const AppSettings(themeMode: ThemeMode.light));

    final control = tester.widget<SundialSegmented<SundialVisualStyle>>(
      find.byType(SundialSegmented<SundialVisualStyle>),
    );
    expect(control.segments.map((segment) => segment.value), [
      SundialVisualStyle.classic,
      SundialVisualStyle.aero,
      SundialVisualStyle.liquid,
    ]);
    expect(control.segments.map((segment) => segment.label), ['Classic', 'Aero', 'Liquid']);
    expect(control.compact, isTrue);
    expect(control.selected, SundialVisualStyle.classic);

    // The Glass section is hidden while Classic is selected.
    expect(find.text('GLASS'), findsNothing);
    expect(find.text('Reduce transparency'), findsNothing);

    await tester.tap(find.text('Liquid'));
    await tester.pumpAndSettle();

    expect(container.read(settingsProvider).visualStyle, SundialVisualStyle.liquid);
    expect(container.read(settingsProvider).soundPack, SundialSoundPack.liquid);
    final stored = await container.read(databaseProvider).readSettings();
    expect(stored[SettingsKeys.visualStyle], 'liquid');
    expect(stored[SettingsKeys.soundPack], 'liquid');

    // Switching to Liquid reveals the Glass section and renders under the Liquid theme.
    expect(find.text('GLASS'), findsOneWidget);
    expect(find.text('Material'), findsOneWidget);
    expect(find.text('Reduce transparency'), findsOneWidget);
  });

  testWidgets('the Glass section is only shown for Liquid and its controls persist', (tester) async {
    final container = await pumpSection(
      tester,
      settings: const AppSettings(visualStyle: SundialVisualStyle.liquid, themeMode: ThemeMode.light),
    );
    final database = container.read(databaseProvider);

    expect(find.text('GLASS'), findsOneWidget);
    expect(find.text('Material'), findsOneWidget);
    expect(find.text('How thick the glass reads over the aurora.'), findsOneWidget);
    expect(find.text('Reduce transparency'), findsOneWidget);
    expect(find.text('Draw glass surfaces solid, without blur.'), findsOneWidget);

    final preset = tester.widget<SundialSegmented<SundialGlassPreset>>(
      find.byType(SundialSegmented<SundialGlassPreset>),
    );
    expect(preset.segments.map((segment) => segment.value), [
      SundialGlassPreset.clear,
      SundialGlassPreset.frosted,
      SundialGlassPreset.crystal,
      SundialGlassPreset.lite,
    ]);
    expect(preset.segments.map((segment) => segment.label), ['Clear', 'Frosted', 'Crystal', 'Lite']);
    expect(preset.selected, SundialGlassPreset.clear);
    expect(preset.compact, isTrue);

    await tester.ensureVisible(find.text('Frosted'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Frosted'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).glassPreset, SundialGlassPreset.frosted);
    expect((await database.readSettings())[SettingsKeys.glassPreset], 'frosted');
    expect(
      tester
          .widget<SundialSegmented<SundialGlassPreset>>(find.byType(SundialSegmented<SundialGlassPreset>))
          .selected,
      SundialGlassPreset.frosted,
    );

    await tester.ensureVisible(find.text('Reduce transparency'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reduce transparency'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).reduceTransparency, isTrue);
    expect((await database.readSettings())[SettingsKeys.reduceTransparency], 'true');
    expect(
      tester.widget<TinySwitch>(find.byType(TinySwitch).first).value,
      isTrue,
      reason: 'the first switch on Appearance is Reduce transparency',
    );

    // Leaving Liquid removes the section again.
    await tester.ensureVisible(find.text('Classic'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Classic'));
    await tester.pumpAndSettle();
    expect(find.text('GLASS'), findsNothing);
    expect(find.text('Reduce transparency'), findsNothing);
  });

  testWidgets('the sound pack row offers Liquid and the sound library still lists every cue', (tester) async {
    final container = await pumpSection(
      tester,
      settings: const AppSettings(
        visualStyle: SundialVisualStyle.liquid,
        soundPack: SundialSoundPack.aero,
        themeMode: ThemeMode.light,
      ),
      section: SettingsDetailSection.preferences,
    );
    final database = container.read(databaseProvider);

    final pack = tester.widget<SundialSegmented<SundialSoundPack>>(
      find.byType(SundialSegmented<SundialSoundPack>),
    );
    expect(pack.segments.map((segment) => segment.value), [
      SundialSoundPack.soft,
      SundialSoundPack.aero,
      SundialSoundPack.liquid,
    ]);
    expect(pack.segments.map((segment) => segment.label), ['Soft', 'Aero', 'Liquid']);

    await tester.ensureVisible(find.text('Liquid'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liquid'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).soundPack, SundialSoundPack.liquid);
    expect((await database.readSettings())[SettingsKeys.soundPack], 'liquid');

    await tester.ensureVisible(find.text('Sound library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sound library'));
    await tester.pumpAndSettle();

    expect(find.text('Preview every cue in the current pack.'), findsWidgets);
    expect(find.byType(SheetAction), findsNWidgets(UiSound.values.length));
  });

  testWidgets('the Liquid appearance rows fit a 360x640 phone without overflow', (tester) async {
    await pumpSection(
      tester,
      settings: const AppSettings(visualStyle: SundialVisualStyle.liquid, themeMode: ThemeMode.light),
      size: const Size(360, 640),
    );

    expect(tester.takeException(), isNull);
    final styleRect = tester.getRect(find.byType(SundialSegmented<SundialVisualStyle>));
    expect(styleRect.left, greaterThanOrEqualTo(0));
    expect(styleRect.right, lessThanOrEqualTo(360));
    expect(find.text('GLASS'), findsOneWidget);
  });

  testWidgets('the sound pack row fits a 360x640 phone without overflow', (tester) async {
    await pumpSection(
      tester,
      settings: const AppSettings(visualStyle: SundialVisualStyle.liquid, themeMode: ThemeMode.light),
      section: SettingsDetailSection.preferences,
      size: const Size(360, 640),
    );

    expect(tester.takeException(), isNull);
    final packRect = tester.getRect(find.byType(SundialSegmented<SundialSoundPack>));
    expect(packRect.left, greaterThanOrEqualTo(0));
    expect(packRect.right, lessThanOrEqualTo(360));
  });
}

class _SettingsHost extends ConsumerWidget {
  const _SettingsHost({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: SundialTheme.forSettings(settings, Brightness.light),
      builder: (context, page) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: page!),
      home: child,
    );
  }
}
