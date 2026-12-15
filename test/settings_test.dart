import 'dart:async';
import 'dart:ffi' show DynamicLibrary;

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/models/app_icon_style.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/date_range.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/sundial_style.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    tzdata.initializeTimeZones();
  });

  test('migrates the legacy Aero theme variant to the named style', () {
    final aero = AppSettings.fromMap({SettingsKeys.themeVariant: 'aero'});
    expect(aero.visualStyle, SundialVisualStyle.aero);
    expect(aero.themeMode, ThemeMode.light);

    final legacyDark = AppSettings.fromMap({SettingsKeys.themeVariant: 'dark'});
    expect(legacyDark.visualStyle, SundialVisualStyle.classic);
    expect(legacyDark.themeMode, ThemeMode.dark);

    final explicit = AppSettings.fromMap({
      SettingsKeys.themeVariant: 'aero',
      SettingsKeys.visualStyle: 'classic',
      SettingsKeys.themeMode: 'dark',
    });
    expect(explicit.visualStyle, SundialVisualStyle.classic);
    expect(explicit.themeMode, ThemeMode.dark);
  });

  test('parses stored settings with safe defaults', () {
    final settings = AppSettings.fromMap({
      SettingsKeys.themeMode: 'dark',
      SettingsKeys.locale: 'es',
      SettingsKeys.weekStart: '7',
      SettingsKeys.hideWorkSpace: 'true',
      SettingsKeys.defaultReminderOffsets: '60,10,10',
      SettingsKeys.syncEnabled: 'false',
      SettingsKeys.developerOptions: 'true',
    });

    expect(settings.themeMode, ThemeMode.dark);
    expect(settings.locale, const Locale('es'));
    expect(settings.weekStart, DateTime.sunday);
    expect(settings.hideWorkSpace, isTrue);
    expect(settings.defaultReminderOffsets, [10, 60]);
    expect(settings.syncEnabled, isFalse);
    expect(settings.developerOptionsEnabled, isTrue);
    expect(const AppSettings().developerOptionsEnabled, isFalse);
  });

  test('falls back on unknown values', () {
    final settings = AppSettings.fromMap({
      SettingsKeys.themeMode: 'neon',
      SettingsKeys.locale: 'tlh',
      SettingsKeys.weekStart: '4',
    });

    expect(settings.themeMode, ThemeMode.system);
    expect(settings.locale, const Locale('tlh'));
    expect(settings.weekStart, DateTime.monday);
  });

  test('parses the timer finish and guard settings with safe defaults', () {
    expect(const AppSettings().finishBehavior, TimeFinishBehavior.ask);
    expect(const AppSettings().runawayWarnHours, 8);
    expect(const AppSettings().autoPauseAtMidnight, isFalse);

    final parsed = AppSettings.fromMap({
      SettingsKeys.finishBehavior: 'complete',
      SettingsKeys.runawayWarnHours: '4',
      SettingsKeys.autoPauseAtMidnight: 'true',
    });
    expect(parsed.finishBehavior, TimeFinishBehavior.complete);
    expect(parsed.runawayWarnHours, 4);
    expect(parsed.autoPauseAtMidnight, isTrue);

    final clamped = AppSettings.fromMap({
      SettingsKeys.finishBehavior: 'nonsense',
      SettingsKeys.runawayWarnHours: '99',
    });
    expect(clamped.finishBehavior, TimeFinishBehavior.ask);
    expect(clamped.runawayWarnHours, 24);

    final copied = parsed.copyWith(finishBehavior: TimeFinishBehavior.keepOpen, runawayWarnHours: 0);
    expect(copied.finishBehavior, TimeFinishBehavior.keepOpen);
    expect(copied.runawayWarnHours, 0);
    expect(copied.autoPauseAtMidnight, isTrue);
  });

  test('parses the device-local launcher icon choice', () {
    expect(const AppSettings().appIconStyle, AppIconStyle.azureNoon);
    expect(
      AppSettings.fromMap({SettingsKeys.appIconStyle: AppIconStyle.midnightMeridian.name}).appIconStyle,
      AppIconStyle.midnightMeridian,
    );
    expect(AppSettings.fromMap({SettingsKeys.appIconStyle: 'neon'}).appIconStyle, AppIconStyle.azureNoon);
  });

  test('parses sound and planning time zone preferences', () {
    final settings = AppSettings.fromMap({
      SettingsKeys.soundsEnabled: 'true',
      SettingsKeys.soundPack: 'soft',
      SettingsKeys.alarmSound: 'bright',
      SettingsKeys.timezoneOverride: 'America/New_York',
    });

    expect(settings.soundsEnabled, isTrue);
    expect(settings.soundPack, SundialSoundPack.soft);
    expect(settings.alarmSound, SundialAlarmSound.bright);
    expect(settings.timezoneOverride, 'America/New_York');

    final fallback = AppSettings.fromMap({
      SettingsKeys.soundPack: 'neon',
      SettingsKeys.alarmSound: 'loud',
      SettingsKeys.timezoneOverride: 'Mars/Olympus',
    });
    expect(fallback.soundPack, SundialSoundPack.aero);
    expect(fallback.alarmSound, SundialAlarmSound.chime);
    expect(fallback.timezoneOverride, isEmpty);
  });

  test('the online master switch is authoritative over legacy rows', () {
    final off = AppSettings.fromMap({
      SettingsKeys.onlineEnabled: 'false',
      SettingsKeys.syncEnabled: 'true',
      SettingsKeys.mcpEnabled: 'true',
    });
    expect(off.onlineEnabled, isFalse);

    final legacyOn = AppSettings.fromMap({SettingsKeys.syncEnabled: 'true'});
    expect(legacyOn.onlineEnabled, isTrue);
  });

  test('sync keeps its own opt-in after the master switch', () {
    final fresh = AppSettings.fromMap(const {});
    expect(fresh.onlineEnabled, isFalse);
    expect(fresh.syncEnabled, isFalse);

    final legacyMasterOn = AppSettings.fromMap({SettingsKeys.onlineEnabled: 'true'});
    expect(legacyMasterOn.onlineEnabled, isTrue);
    expect(legacyMasterOn.syncEnabled, isTrue, reason: 'legacy installs stay syncing');

    final explicit = AppSettings.fromMap({
      SettingsKeys.onlineEnabled: 'true',
      SettingsKeys.syncEnabled: 'false',
    });
    expect(explicit.syncEnabled, isFalse);
  });

  test('OLED forces a readable dark palette', () {
    const settings = AppSettings(themeMode: ThemeMode.light, backgroundStyle: SundialBackgroundStyle.oled);
    expect(settings.resolvedThemeMode, ThemeMode.dark);
    expect(SundialTheme.forSettings(settings, Brightness.dark).brightness, Brightness.dark);
  });

  test('Aero follows brightness and OLED forces dark', () {
    const aeroLight = AppSettings(visualStyle: SundialVisualStyle.aero, themeMode: ThemeMode.light);
    expect(SundialTheme.forSettings(aeroLight, Brightness.light).brightness, Brightness.light);

    const aeroDark = AppSettings(visualStyle: SundialVisualStyle.aero, themeMode: ThemeMode.dark);
    expect(SundialTheme.forSettings(aeroDark, Brightness.dark).brightness, Brightness.dark);

    const aeroOled = AppSettings(
      visualStyle: SundialVisualStyle.aero,
      themeMode: ThemeMode.light,
      backgroundStyle: SundialBackgroundStyle.oled,
    );
    expect(aeroOled.resolvedThemeMode, ThemeMode.dark);
    expect(SundialTheme.forSettings(aeroOled, Brightness.light).brightness, Brightness.dark);
  });

  test('work and quiet windows use the device timezone', () {
    const settings = AppSettings(
      workHoursEnabled: true,
      workHoursStartMinute: 9 * 60,
      workHoursEndMinute: 17 * 60,
      quietHoursEnabled: true,
      quietHoursStartMinute: 22 * 60,
      quietHoursEndMinute: 7 * 60,
    );

    // 10:00 in Madrid (CET) is inside work hours and outside quiet hours.
    expect(settings.isWorkTime(DateTime.utc(2026, 11, 9, 9), 'Europe/Madrid'), isTrue);
    expect(settings.isQuietTime(DateTime.utc(2026, 11, 9, 9), 'Europe/Madrid'), isFalse);

    // 23:30 in Madrid is outside work hours and inside quiet hours.
    expect(settings.isWorkTime(DateTime.utc(2026, 11, 9, 22, 30), 'Europe/Madrid'), isFalse);
    expect(settings.isQuietTime(DateTime.utc(2026, 11, 9, 22, 30), 'Europe/Madrid'), isTrue);
  });

  test('reads automatic backup settings safely', () {
    final settings = AppSettings.fromMap({
      SettingsKeys.autoBackupEnabled: 'true',
      SettingsKeys.autoBackupKeep: '10',
    });
    expect(settings.autoBackupEnabled, isTrue);
    expect(settings.autoBackupKeep, 10);

    final clamped = AppSettings.fromMap({SettingsKeys.autoBackupKeep: '999'});
    expect(clamped.autoBackupKeep, 20);
  });

  test('settings persist through the repository and can be cleared', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await database.seedDefaults();

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(database),
        initialSettingsProvider.overrideWithValue(const AppSettings()),
      ],
    );
    addTearDown(container.dispose);

    final controller = container.read(settingsProvider.notifier);
    await controller.setThemeMode(ThemeMode.light);
    await controller.setLocale(const Locale('es'));
    await controller.setWeekStart(DateTime.saturday);
    await controller.setHideWorkSpace(true);
    await controller.setDefaultReminderOffsets([30, 1440, 30]);
    await controller.setSoundsEnabled(true);
    await controller.setSoundPack(SundialSoundPack.soft);
    await controller.setAlarmSound(SundialAlarmSound.bright);
    await controller.setAppIconStyle(AppIconStyle.midnightMeridian);
    await controller.setTimezoneOverride('Europe/Madrid');
    await controller.setDeveloperOptionsEnabled(true);

    final stored = await database.readSettings();
    expect(stored[SettingsKeys.themeMode], 'light');
    expect(stored[SettingsKeys.locale], 'es');
    expect(stored[SettingsKeys.weekStart], '6');
    expect(stored[SettingsKeys.hideWorkSpace], 'true');
    expect(stored[SettingsKeys.defaultReminderOffsets], '30,1440');
    expect(stored[SettingsKeys.soundsEnabled], 'true');
    expect(stored[SettingsKeys.soundPack], 'soft');
    expect(stored[SettingsKeys.alarmSound], 'bright');
    expect(stored[SettingsKeys.appIconStyle], 'midnightMeridian');
    expect(stored[SettingsKeys.timezoneOverride], 'Europe/Madrid');
    expect(stored[SettingsKeys.developerOptions], 'true');

    await controller.setTimezoneOverride('Not/AZone');
    expect(container.read(settingsProvider).timezoneOverride, 'Europe/Madrid');

    await controller.setLocale(null);
    expect(container.read(settingsProvider).locale, isNull);
    expect((await database.readSettings())[SettingsKeys.locale], '');
  });

  test('the tag filter also filters shift patterns', () async {
    final database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(database.close);
    await database.seedDefaults();
    final monday = LocalDate.parse('2026-11-09');
    await database.saveTag(const Tag(id: 'example-tag', name: 'Example tag', colorValue: 0xFF4A6FA5));
    await database.saveTag(const Tag(id: 'other', name: 'Other', colorValue: 0xFF5B7F6B));
    await database.saveShiftPattern(
      ShiftPattern(
        id: 'a',
        spaceId: 'work',
        name: 'A',
        timeZone: 'Europe/Madrid',
        cycleDays: 7,
        anchorDate: monday,
        tagIds: const {'example-tag'},
        slots: const [ShiftSlot(dayIndex: 0, startMinute: 600, endMinute: 660)],
      ),
    );
    await database.saveShiftPattern(
      ShiftPattern(
        id: 'b',
        spaceId: 'work',
        name: 'B',
        timeZone: 'Europe/Madrid',
        cycleDays: 7,
        anchorDate: monday,
        tagIds: const {'other'},
        slots: const [ShiftSlot(dayIndex: 0, startMinute: 720, endMinute: 780)],
      ),
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(database),
        initialSettingsProvider.overrideWithValue(const AppSettings()),
      ],
    );
    addTearDown(container.dispose);

    var shifts = await _waitForShifts(container, (start: monday, end: monday));
    expect(shifts.map((shift) => shift.pattern.id).toSet(), {'a', 'b'});

    container.read(tagFilterProvider.notifier).toggle('example-tag');
    shifts = await _waitForShifts(container, (
      start: monday,
      end: monday,
    ), matches: (items) => items.every((shift) => shift.pattern.id == 'a'));
    expect(shifts.map((shift) => shift.pattern.id).toSet(), {'a'});
  });

  test('the tag filter also filters open tasks', () async {
    final database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(database.close);
    await database.seedDefaults();
    final monday = LocalDate.parse('2026-11-09');
    final now = DateTime.utc(2026, 11, 9, 8);
    await database.saveTag(const Tag(id: 'chore', name: 'Chore', colorValue: 0xFF4A6FA5));
    await database.saveEntry(
      Entry(
        id: 'tagged',
        spaceId: 'personal',
        title: 'Tagged',
        date: monday,
        allDay: true,
        tagIds: const {'chore'},
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'loose',
        spaceId: 'personal',
        title: 'Loose',
        date: monday,
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(database),
        initialSettingsProvider.overrideWithValue(const AppSettings()),
      ],
    );
    addTearDown(container.dispose);

    var open = await _waitForOpenEntries(container, monday);
    expect(open.map((entry) => entry.id).toSet(), {'tagged', 'loose'});

    container.read(tagFilterProvider.notifier).toggle('chore');
    open = await _waitForOpenEntries(
      container,
      monday,
      matches: (entries) => entries.every((entry) => entry.id == 'tagged'),
    );
    expect(open.map((entry) => entry.id).toSet(), {'tagged'});
  });

  test('tag filters toggle and clear', () {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(database)]);
    addTearDown(container.dispose);

    final filter = container.read(tagFilterProvider.notifier);
    filter.toggle('a');
    filter.toggle('b');
    expect(container.read(tagFilterProvider), {'a', 'b'});
    filter.toggle('a');
    expect(container.read(tagFilterProvider), {'b'});
    filter.clear();
    expect(container.read(tagFilterProvider), isEmpty);
  });
}

Future<List<Entry>> _waitForOpenEntries(
  ProviderContainer container,
  LocalDate date, {
  bool Function(List<Entry>)? matches,
}) async {
  final completer = Completer<List<Entry>>();
  final subscription = container.listen(openEntriesProvider(date), (previous, next) {
    if (next.hasValue && !completer.isCompleted) {
      final value = next.requireValue;
      if (matches == null || matches(value)) completer.complete(value);
    }
  }, fireImmediately: true);
  try {
    return await completer.future;
  } finally {
    subscription.close();
  }
}

Future<List<ShiftOccurrence>> _waitForShifts(
  ProviderContainer container,
  DateRange range, {
  bool Function(List<ShiftOccurrence>)? matches,
}) async {
  final completer = Completer<List<ShiftOccurrence>>();
  final subscription = container.listen(shiftsProvider(range), (previous, next) {
    if (next.hasValue && !completer.isCompleted) {
      final value = next.requireValue;
      if (matches == null || matches(value)) completer.complete(value);
    }
  }, fireImmediately: true);
  try {
    return await completer.future;
  } finally {
    subscription.close();
  }
}
