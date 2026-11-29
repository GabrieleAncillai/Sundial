import 'package:flutter/widgets.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../core/i18n/l10n.dart';
import '../../models/app_settings.dart';
import '../../services/planner_repository.dart';
import 'home_widget_service.dart';

/// Rebuilds the Android home-screen widget from the current plan.
///
/// The app shell calls this after launch, resume, sync and completions. MCP
/// writes share the same path so an agent edit updates the widget too.
class HomeWidgetRefresh {
  HomeWidgetRefresh({
    required PlannerRepository repository,
    required HomeWidgetService widgetService,
    required String Function() deviceTimeZone,
    required AppSettings Function() settings,
    required DateTime Function() clock,
  }) : _repository = repository,
       _widgetService = widgetService,
       _deviceTimeZone = deviceTimeZone,
       _settings = settings,
       _clock = clock;

  final PlannerRepository _repository;
  final HomeWidgetService _widgetService;
  final String Function() _deviceTimeZone;
  final AppSettings Function() _settings;
  final DateTime Function() _clock;

  Future<void> refresh() async {
    final timeZone = _deviceTimeZone();
    final now = _clock();
    final today = localDateAt(now, timeZone);
    final entries = await _repository.loadEntries(today, today, timeZone);
    final shifts = await _repository.watchShifts(today, today, timeZone).first;
    final upcoming = await _repository.watchShifts(today, today.addDays(7), timeZone).first;
    // The widget lives outside the app's Localizations scope. English is the
    // source locale; a saved Spanish preference is applied explicitly.
    final locale = _settings().locale ?? const Locale('en');
    final l10n = await AppLocalizations.delegate.load(locale);

    await _widgetService.update(
      buildHomeWidgetData(
        todayEntries: entries,
        todayShifts: shifts,
        upcomingShifts: upcoming,
        now: now,
        timeZone: timeZone,
        title: l10n.today,
        emptyText: l10n.noPlanToday,
        nextPrefix: l10n.nextShiftPrefix,
      ),
    );
  }
}
