// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('es')];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Sundial'**
  String get appName;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @week.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get week;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @shifts.
  ///
  /// In en, this message translates to:
  /// **'Shifts'**
  String get shifts;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActions;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @addEntry.
  ///
  /// In en, this message translates to:
  /// **'Add an entry'**
  String get addEntry;

  /// No description provided for @addSomething.
  ///
  /// In en, this message translates to:
  /// **'Add something'**
  String get addSomething;

  /// No description provided for @addOnThisDay.
  ///
  /// In en, this message translates to:
  /// **'Add on this day'**
  String get addOnThisDay;

  /// No description provided for @noPlanToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing planned for today.'**
  String get noPlanToday;

  /// No description provided for @noPlanTodayHint.
  ///
  /// In en, this message translates to:
  /// **'That is allowed. If something is missing, add it now.'**
  String get noPlanTodayHint;

  /// No description provided for @nothingPlanned.
  ///
  /// In en, this message translates to:
  /// **'Nothing planned'**
  String get nothingPlanned;

  /// No description provided for @shiftsSection.
  ///
  /// In en, this message translates to:
  /// **'Shifts'**
  String get shiftsSection;

  /// No description provided for @couldNotLoadDay.
  ///
  /// In en, this message translates to:
  /// **'Could not load your day: {error}'**
  String couldNotLoadDay(String error);

  /// No description provided for @couldNotLoadShifts.
  ///
  /// In en, this message translates to:
  /// **'Could not load shifts: {error}'**
  String couldNotLoadShifts(String error);

  /// No description provided for @allDay.
  ///
  /// In en, this message translates to:
  /// **'All day'**
  String get allDay;

  /// No description provided for @overnightSuffix.
  ///
  /// In en, this message translates to:
  /// **'(+1 day)'**
  String get overnightSuffix;

  /// No description provided for @importedEvent.
  ///
  /// In en, this message translates to:
  /// **'Imported calendar event'**
  String get importedEvent;

  /// No description provided for @readOnlyNotice.
  ///
  /// In en, this message translates to:
  /// **'This event comes from an imported calendar and is read-only.'**
  String get readOnlyNotice;

  /// No description provided for @newEntry.
  ///
  /// In en, this message translates to:
  /// **'New entry'**
  String get newEntry;

  /// No description provided for @editEntry.
  ///
  /// In en, this message translates to:
  /// **'Edit entry'**
  String get editEntry;

  /// No description provided for @titleQuestion.
  ///
  /// In en, this message translates to:
  /// **'What is it?'**
  String get titleQuestion;

  /// No description provided for @titleRequired.
  ///
  /// In en, this message translates to:
  /// **'Give it a name'**
  String get titleRequired;

  /// No description provided for @space.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get space;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get type;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @starts.
  ///
  /// In en, this message translates to:
  /// **'Starts'**
  String get starts;

  /// No description provided for @ends.
  ///
  /// In en, this message translates to:
  /// **'Ends'**
  String get ends;

  /// No description provided for @repeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeat;

  /// No description provided for @repeatNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get repeatNever;

  /// No description provided for @repeatDaily.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get repeatDaily;

  /// No description provided for @repeatWeekly.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get repeatWeekly;

  /// No description provided for @repeatMonthly.
  ///
  /// In en, this message translates to:
  /// **'Every month'**
  String get repeatMonthly;

  /// No description provided for @repeatYearly.
  ///
  /// In en, this message translates to:
  /// **'Every year'**
  String get repeatYearly;

  /// No description provided for @repeatAfterCompletion.
  ///
  /// In en, this message translates to:
  /// **'Repeat after completion'**
  String get repeatAfterCompletion;

  /// No description provided for @repeatAfterCompletionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Schedule the next one from the day you finish.'**
  String get repeatAfterCompletionSubtitle;

  /// No description provided for @daysRequired.
  ///
  /// In en, this message translates to:
  /// **'Use a number of days greater than zero.'**
  String get daysRequired;

  /// No description provided for @daysValue.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String daysValue(int count);

  /// No description provided for @repeatAfterDaysLabel.
  ///
  /// In en, this message translates to:
  /// **'Days between completions'**
  String get repeatAfterDaysLabel;

  /// No description provided for @couldNotComplete.
  ///
  /// In en, this message translates to:
  /// **'Could not complete: {error}'**
  String couldNotComplete(String error);

  /// No description provided for @notesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesOptional;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @deleteEntryQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this entry?'**
  String get deleteEntryQuestion;

  /// No description provided for @deleteEntryBody.
  ///
  /// In en, this message translates to:
  /// **'It will disappear from your plan.'**
  String get deleteEntryBody;

  /// No description provided for @endAfterStartError.
  ///
  /// In en, this message translates to:
  /// **'The end time has to be after the start.'**
  String get endAfterStartError;

  /// No description provided for @couldNotSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save: {error}'**
  String couldNotSave(String error);

  /// No description provided for @couldNotDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete: {error}'**
  String couldNotDelete(String error);

  /// No description provided for @timesDefinedIn.
  ///
  /// In en, this message translates to:
  /// **'Times are defined in {timeZone}'**
  String timesDefinedIn(String timeZone);

  /// No description provided for @markAsDone.
  ///
  /// In en, this message translates to:
  /// **'Mark {title} as done'**
  String markAsDone(String title);

  /// No description provided for @entryKindTask.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get entryKindTask;

  /// No description provided for @entryKindEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get entryKindEvent;

  /// No description provided for @entryKindObligation.
  ///
  /// In en, this message translates to:
  /// **'Obligation'**
  String get entryKindObligation;

  /// No description provided for @entryKindDeadline.
  ///
  /// In en, this message translates to:
  /// **'Deadline'**
  String get entryKindDeadline;

  /// No description provided for @recurrenceEveryDay.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get recurrenceEveryDay;

  /// No description provided for @recurrenceEveryNDays.
  ///
  /// In en, this message translates to:
  /// **'Every {count} days'**
  String recurrenceEveryNDays(int count);

  /// No description provided for @recurrenceEveryWeek.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get recurrenceEveryWeek;

  /// No description provided for @recurrenceEveryNWeeks.
  ///
  /// In en, this message translates to:
  /// **'Every {count} weeks'**
  String recurrenceEveryNWeeks(int count);

  /// No description provided for @recurrenceOnDays.
  ///
  /// In en, this message translates to:
  /// **'Every week on {days}'**
  String recurrenceOnDays(String days);

  /// No description provided for @recurrenceEveryNWeeksOnDays.
  ///
  /// In en, this message translates to:
  /// **'Every {count} weeks on {days}'**
  String recurrenceEveryNWeeksOnDays(int count, String days);

  /// No description provided for @recurrenceEveryMonth.
  ///
  /// In en, this message translates to:
  /// **'Every month'**
  String get recurrenceEveryMonth;

  /// No description provided for @recurrenceEveryNMonths.
  ///
  /// In en, this message translates to:
  /// **'Every {count} months'**
  String recurrenceEveryNMonths(int count);

  /// No description provided for @recurrenceEveryNMonthsOnDay.
  ///
  /// In en, this message translates to:
  /// **'Every {count} months on day {day}'**
  String recurrenceEveryNMonthsOnDay(int count, int day);

  /// No description provided for @recurrenceOnDayOfMonth.
  ///
  /// In en, this message translates to:
  /// **'Every month on day {day}'**
  String recurrenceOnDayOfMonth(int day);

  /// No description provided for @recurrenceEveryYear.
  ///
  /// In en, this message translates to:
  /// **'Every year'**
  String get recurrenceEveryYear;

  /// No description provided for @recurrenceEveryNYears.
  ///
  /// In en, this message translates to:
  /// **'Every {count} years'**
  String recurrenceEveryNYears(int count);

  /// No description provided for @previousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// No description provided for @previousWeek.
  ///
  /// In en, this message translates to:
  /// **'Previous week'**
  String get previousWeek;

  /// No description provided for @nextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get nextWeek;

  /// No description provided for @previousDay.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get previousDay;

  /// No description provided for @nextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get nextDay;

  /// No description provided for @jumpToToday.
  ///
  /// In en, this message translates to:
  /// **'Jump to today'**
  String get jumpToToday;

  /// No description provided for @monthView.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get monthView;

  /// No description provided for @weekView.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get weekView;

  /// No description provided for @selectedDay.
  ///
  /// In en, this message translates to:
  /// **'Selected day'**
  String get selectedDay;

  /// No description provided for @noEntriesOnDay.
  ///
  /// In en, this message translates to:
  /// **'Nothing planned on this day.'**
  String get noEntriesOnDay;

  /// No description provided for @calendarDaySemantics.
  ///
  /// In en, this message translates to:
  /// **'{date}, {count} items'**
  String calendarDaySemantics(String date, int count);

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @style.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get style;

  /// No description provided for @styleClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get styleClassic;

  /// No description provided for @styleAero.
  ///
  /// In en, this message translates to:
  /// **'Aero'**
  String get styleAero;

  /// No description provided for @styleLiquid.
  ///
  /// In en, this message translates to:
  /// **'Liquid'**
  String get styleLiquid;

  /// No description provided for @appIcon.
  ///
  /// In en, this message translates to:
  /// **'App icon'**
  String get appIcon;

  /// No description provided for @appIconSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the launcher icon for this device.'**
  String get appIconSubtitle;

  /// No description provided for @appIconAzureNoon.
  ///
  /// In en, this message translates to:
  /// **'Azure Noon'**
  String get appIconAzureNoon;

  /// No description provided for @appIconMidnightMeridian.
  ///
  /// In en, this message translates to:
  /// **'Midnight Meridian'**
  String get appIconMidnightMeridian;

  /// No description provided for @appIconHint.
  ///
  /// In en, this message translates to:
  /// **'Some launchers need a restart before the new icon appears.'**
  String get appIconHint;

  /// No description provided for @appIconHintLinux.
  ///
  /// In en, this message translates to:
  /// **'Log out and back in to refresh the desktop icon.'**
  String get appIconHintLinux;

  /// No description provided for @appIconApplyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update the app icon.'**
  String get appIconApplyFailed;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System language'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageSpanish.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get languageSpanish;

  /// No description provided for @weekStartsOn.
  ///
  /// In en, this message translates to:
  /// **'Week starts on'**
  String get weekStartsOn;

  /// No description provided for @weekStartMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get weekStartMonday;

  /// No description provided for @weekStartSaturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get weekStartSaturday;

  /// No description provided for @weekStartSunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get weekStartSunday;

  /// No description provided for @hideWorkSpace.
  ///
  /// In en, this message translates to:
  /// **'Hide the Work space'**
  String get hideWorkSpace;

  /// No description provided for @hideWorkSpaceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep work commitments out of Today, Week and Calendar.'**
  String get hideWorkSpaceSubtitle;

  /// No description provided for @defaultReminders.
  ///
  /// In en, this message translates to:
  /// **'Default reminders'**
  String get defaultReminders;

  /// No description provided for @defaultRemindersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pre-selected when you add an entry.'**
  String get defaultRemindersSubtitle;

  /// No description provided for @reminderAtTime.
  ///
  /// In en, this message translates to:
  /// **'At the start time'**
  String get reminderAtTime;

  /// No description provided for @reminderMinutesBefore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute before} other{{count} minutes before}}'**
  String reminderMinutesBefore(int count);

  /// No description provided for @reminderHoursBefore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour before} other{{count} hours before}}'**
  String reminderHoursBefore(int count);

  /// No description provided for @reminderDaysBefore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day before} other{{count} days before}}'**
  String reminderDaysBefore(int count);

  /// No description provided for @reminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminders;

  /// No description provided for @addReminder.
  ///
  /// In en, this message translates to:
  /// **'Add a reminder'**
  String get addReminder;

  /// No description provided for @removeReminder.
  ///
  /// In en, this message translates to:
  /// **'Remove reminder'**
  String get removeReminder;

  /// No description provided for @remindersOff.
  ///
  /// In en, this message translates to:
  /// **'No reminders'**
  String get remindersOff;

  /// No description provided for @notificationPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off. Enable them in system settings so reminders can reach you.'**
  String get notificationPermissionDenied;

  /// No description provided for @notificationChannelName.
  ///
  /// In en, this message translates to:
  /// **'Sundial reminders'**
  String get notificationChannelName;

  /// No description provided for @notificationChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Entry and all-day reminders'**
  String get notificationChannelDescription;

  /// No description provided for @notificationSnoozeAction.
  ///
  /// In en, this message translates to:
  /// **'Snooze 10 minutes'**
  String get notificationSnoozeAction;

  /// No description provided for @notificationCompleteAction.
  ///
  /// In en, this message translates to:
  /// **'Mark complete'**
  String get notificationCompleteAction;

  /// No description provided for @couldNotLoadReminders.
  ///
  /// In en, this message translates to:
  /// **'Could not load reminders: {error}'**
  String couldNotLoadReminders(String error);

  /// No description provided for @remindersUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Reminders could not be read, so they were left unchanged.'**
  String get remindersUnavailable;

  /// No description provided for @dataAndBackup.
  ///
  /// In en, this message translates to:
  /// **'Data and backup'**
  String get dataAndBackup;

  /// No description provided for @exportBackup.
  ///
  /// In en, this message translates to:
  /// **'Export a backup'**
  String get exportBackup;

  /// No description provided for @exportBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Write a versioned JSON file of all your data.'**
  String get exportBackupSubtitle;

  /// No description provided for @importBackup.
  ///
  /// In en, this message translates to:
  /// **'Import a backup'**
  String get importBackup;

  /// No description provided for @importBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Replace your data with a validated backup file.'**
  String get importBackupSubtitle;

  /// No description provided for @importCalendar.
  ///
  /// In en, this message translates to:
  /// **'Import a calendar'**
  String get importCalendar;

  /// No description provided for @importCalendarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read a local .ics file. Imported events are read-only.'**
  String get importCalendarSubtitle;

  /// No description provided for @importCalendarSpace.
  ///
  /// In en, this message translates to:
  /// **'Import into'**
  String get importCalendarSpace;

  /// No description provided for @importCalendarDone.
  ///
  /// In en, this message translates to:
  /// **'Imported {imported}, updated {updated}, skipped {skipped} duplicates or unsupported events.'**
  String importCalendarDone(int imported, int updated, int skipped);

  /// No description provided for @importCalendarEmpty.
  ///
  /// In en, this message translates to:
  /// **'No events were found in this file.'**
  String get importCalendarEmpty;

  /// No description provided for @importCalendarFailed.
  ///
  /// In en, this message translates to:
  /// **'Calendar import failed: {error}'**
  String importCalendarFailed(String error);

  /// No description provided for @importCompanion.
  ///
  /// In en, this message translates to:
  /// **'Import a companion export'**
  String get importCompanion;

  /// No description provided for @importCompanionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read a local JSON schedule exported by another app.'**
  String get importCompanionSubtitle;

  /// No description provided for @importCompanionDone.
  ///
  /// In en, this message translates to:
  /// **'Imported {imported} events. Skipped {skipped} duplicates or invalid rows.'**
  String importCompanionDone(int imported, int skipped);

  /// No description provided for @importCompanionEmpty.
  ///
  /// In en, this message translates to:
  /// **'No events were found in this file.'**
  String get importCompanionEmpty;

  /// No description provided for @importCompanionFailed.
  ///
  /// In en, this message translates to:
  /// **'Companion import failed: {error}'**
  String importCompanionFailed(String error);

  /// No description provided for @backupExported.
  ///
  /// In en, this message translates to:
  /// **'Backup written to {path}'**
  String backupExported(String path);

  /// No description provided for @backupImported.
  ///
  /// In en, this message translates to:
  /// **'Backup restored.'**
  String get backupImported;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {error}'**
  String backupFailed(String error);

  /// No description provided for @backupInvalid.
  ///
  /// In en, this message translates to:
  /// **'This file is not a valid Sundial backup.'**
  String get backupInvalid;

  /// No description provided for @backupFuture.
  ///
  /// In en, this message translates to:
  /// **'This backup comes from a newer version of Sundial.'**
  String get backupFuture;

  /// No description provided for @importConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace your data?'**
  String get importConfirmTitle;

  /// No description provided for @importConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The backup replaces every entry, shift, tag and setting on this device.'**
  String get importConfirmBody;

  /// No description provided for @syncAndAgent.
  ///
  /// In en, this message translates to:
  /// **'Sync and local agent'**
  String get syncAndAgent;

  /// No description provided for @syncEnabled.
  ///
  /// In en, this message translates to:
  /// **'LAN sync'**
  String get syncEnabled;

  /// No description provided for @syncEnabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Replicate changes with paired devices on this network.'**
  String get syncEnabledSubtitle;

  /// No description provided for @syncOffInfo.
  ///
  /// In en, this message translates to:
  /// **'Off by default. Automatic only between paired devices on the same network.'**
  String get syncOffInfo;

  /// No description provided for @on.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get on;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @mcpEnabled.
  ///
  /// In en, this message translates to:
  /// **'Local MCP endpoint'**
  String get mcpEnabled;

  /// No description provided for @mcpOffInfo.
  ///
  /// In en, this message translates to:
  /// **'Off by default. Lets a desktop agent read the plan over loopback.'**
  String get mcpOffInfo;

  /// No description provided for @aboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'License, credits and version'**
  String get aboutSubtitle;

  /// No description provided for @glassSection.
  ///
  /// In en, this message translates to:
  /// **'Glass'**
  String get glassSection;

  /// No description provided for @glassPresetLabel.
  ///
  /// In en, this message translates to:
  /// **'Material'**
  String get glassPresetLabel;

  /// No description provided for @glassPresetClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get glassPresetClear;

  /// No description provided for @glassPresetFrosted.
  ///
  /// In en, this message translates to:
  /// **'Frosted'**
  String get glassPresetFrosted;

  /// No description provided for @glassPresetCrystal.
  ///
  /// In en, this message translates to:
  /// **'Crystal'**
  String get glassPresetCrystal;

  /// No description provided for @glassPresetLite.
  ///
  /// In en, this message translates to:
  /// **'Lite'**
  String get glassPresetLite;

  /// No description provided for @glassPresetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How thick the glass reads over the aurora.'**
  String get glassPresetSubtitle;

  /// No description provided for @reduceTransparencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Reduce transparency'**
  String get reduceTransparencyLabel;

  /// No description provided for @reduceTransparencySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Draw glass surfaces solid, without blur.'**
  String get reduceTransparencySubtitle;

  /// No description provided for @appearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceSection;

  /// No description provided for @plannerSection.
  ///
  /// In en, this message translates to:
  /// **'Planner'**
  String get plannerSection;

  /// No description provided for @librarySection.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get librarySection;

  /// No description provided for @privacySection.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacySection;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get notSet;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @basedOnSundial.
  ///
  /// In en, this message translates to:
  /// **'Based on Sundial by Gabriele Ancillai'**
  String get basedOnSundial;

  /// No description provided for @inspiredBy.
  ///
  /// In en, this message translates to:
  /// **'Inspired by GymMane and Streak by InlitX'**
  String get inspiredBy;

  /// No description provided for @linuxPackagingCredit.
  ///
  /// In en, this message translates to:
  /// **'Linux AppImage packaging adapted from Streak by InlitX (GPL-3.0-only).'**
  String get linuxPackagingCredit;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String version(String version);

  /// No description provided for @license.
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get license;

  /// No description provided for @licenseBody.
  ///
  /// In en, this message translates to:
  /// **'Sundial is free software under GPL-3.0-only. It comes with no warranty. See LICENSE and ADDITIONAL_TERMS.md in the repository.'**
  String get licenseBody;

  /// No description provided for @credits.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get credits;

  /// No description provided for @creditsBody.
  ///
  /// In en, this message translates to:
  /// **'An independent project by Gabriele Ancillai.'**
  String get creditsBody;

  /// No description provided for @tagsManager.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tagsManager;

  /// No description provided for @homeInventory.
  ///
  /// In en, this message translates to:
  /// **'Home inventory'**
  String get homeInventory;

  /// No description provided for @homeInventorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Everything you keep at home, with stock levels that stay useful.'**
  String get homeInventorySubtitle;

  /// No description provided for @shoppingList.
  ///
  /// In en, this message translates to:
  /// **'Shopping list'**
  String get shoppingList;

  /// No description provided for @shoppingListSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Restock what the house needs, plus the occasional one-off.'**
  String get shoppingListSubtitle;

  /// No description provided for @addHomeItem.
  ///
  /// In en, this message translates to:
  /// **'Add an item'**
  String get addHomeItem;

  /// No description provided for @editHomeItem.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get editHomeItem;

  /// No description provided for @itemName.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get itemName;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @quantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantity;

  /// No description provided for @unit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unit;

  /// No description provided for @reorderLevel.
  ///
  /// In en, this message translates to:
  /// **'Reorder at'**
  String get reorderLevel;

  /// No description provided for @lowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get lowStock;

  /// No description provided for @inStock.
  ///
  /// In en, this message translates to:
  /// **'In stock'**
  String get inStock;

  /// No description provided for @addToShoppingList.
  ///
  /// In en, this message translates to:
  /// **'Add to shopping list'**
  String get addToShoppingList;

  /// No description provided for @addLowStockItems.
  ///
  /// In en, this message translates to:
  /// **'Add low-stock items'**
  String get addLowStockItems;

  /// No description provided for @noLowStock.
  ///
  /// In en, this message translates to:
  /// **'Nothing is below its minimum stock.'**
  String get noLowStock;

  /// No description provided for @homeInventoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your home inventory is empty.'**
  String get homeInventoryEmpty;

  /// No description provided for @shoppingListEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to buy yet.'**
  String get shoppingListEmpty;

  /// No description provided for @addShoppingItem.
  ///
  /// In en, this message translates to:
  /// **'Add to the list'**
  String get addShoppingItem;

  /// No description provided for @editShoppingItem.
  ///
  /// In en, this message translates to:
  /// **'Edit list item'**
  String get editShoppingItem;

  /// No description provided for @linkedItem.
  ///
  /// In en, this message translates to:
  /// **'Linked inventory item'**
  String get linkedItem;

  /// No description provided for @noLink.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get noLink;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @archiveItemQuestion.
  ///
  /// In en, this message translates to:
  /// **'Archive this item?'**
  String get archiveItemQuestion;

  /// No description provided for @archiveItemBody.
  ///
  /// In en, this message translates to:
  /// **'It disappears from the inventory but stays in backups.'**
  String get archiveItemBody;

  /// No description provided for @shoppingProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} bought'**
  String shoppingProgress(int done, int total);

  /// No description provided for @sleepWindow.
  ///
  /// In en, this message translates to:
  /// **'Sleep window'**
  String get sleepWindow;

  /// No description provided for @sleepWindowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A soft block from the last commitment today to the first tomorrow.'**
  String get sleepWindowSubtitle;

  /// No description provided for @sleepBuffers.
  ///
  /// In en, this message translates to:
  /// **'Sleep buffers'**
  String get sleepBuffers;

  /// No description provided for @sleepBuffersSummary.
  ///
  /// In en, this message translates to:
  /// **'{commute} commute · {windDown} wind-down · {wake} wake'**
  String sleepBuffersSummary(int commute, int windDown, int wake);

  /// No description provided for @commute.
  ///
  /// In en, this message translates to:
  /// **'Commute (minutes)'**
  String get commute;

  /// No description provided for @windDown.
  ///
  /// In en, this message translates to:
  /// **'Wind-down (minutes)'**
  String get windDown;

  /// No description provided for @wakeBuffer.
  ///
  /// In en, this message translates to:
  /// **'Wake buffer (minutes)'**
  String get wakeBuffer;

  /// No description provided for @sleepBedtime.
  ///
  /// In en, this message translates to:
  /// **'Bedtime around {time}'**
  String sleepBedtime(String time);

  /// No description provided for @sleepWake.
  ///
  /// In en, this message translates to:
  /// **'Wake around {time}'**
  String sleepWake(String time);

  /// No description provided for @sleepWarning.
  ///
  /// In en, this message translates to:
  /// **'This plan leaves little room to sleep.'**
  String get sleepWarning;

  /// No description provided for @sleepNoEarlyStart.
  ///
  /// In en, this message translates to:
  /// **'No early start tomorrow.'**
  String get sleepNoEarlyStart;

  /// No description provided for @minutesValue.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String minutesValue(int count);

  /// No description provided for @tagsManagerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Separate jobs in Work and people or groups in Personal.'**
  String get tagsManagerSubtitle;

  /// No description provided for @shiftPatterns.
  ///
  /// In en, this message translates to:
  /// **'Shift patterns'**
  String get shiftPatterns;

  /// No description provided for @shiftPatternsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Cycles, per-day slots and date exceptions.'**
  String get shiftPatternsSubtitle;

  /// No description provided for @addTag.
  ///
  /// In en, this message translates to:
  /// **'Add a tag'**
  String get addTag;

  /// No description provided for @editTag.
  ///
  /// In en, this message translates to:
  /// **'Edit tag'**
  String get editTag;

  /// No description provided for @tagName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get tagName;

  /// No description provided for @tagColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get tagColor;

  /// No description provided for @tagSpace.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get tagSpace;

  /// No description provided for @tagSpaceAny.
  ///
  /// In en, this message translates to:
  /// **'Any space'**
  String get tagSpaceAny;

  /// No description provided for @noTags.
  ///
  /// In en, this message translates to:
  /// **'No tags yet.'**
  String get noTags;

  /// No description provided for @deleteTagQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this tag?'**
  String get deleteTagQuestion;

  /// No description provided for @deleteTagBody.
  ///
  /// In en, this message translates to:
  /// **'It will be removed from every entry that uses it.'**
  String get deleteTagBody;

  /// No description provided for @tagNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Give the tag a name.'**
  String get tagNameRequired;

  /// No description provided for @manageTags.
  ///
  /// In en, this message translates to:
  /// **'Manage tags'**
  String get manageTags;

  /// No description provided for @filterByTag.
  ///
  /// In en, this message translates to:
  /// **'Filter by tag'**
  String get filterByTag;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @newShiftPattern.
  ///
  /// In en, this message translates to:
  /// **'New shift pattern'**
  String get newShiftPattern;

  /// No description provided for @editShiftPattern.
  ///
  /// In en, this message translates to:
  /// **'Edit shift pattern'**
  String get editShiftPattern;

  /// No description provided for @patternName.
  ///
  /// In en, this message translates to:
  /// **'Pattern name'**
  String get patternName;

  /// No description provided for @cycleLength.
  ///
  /// In en, this message translates to:
  /// **'Cycle length'**
  String get cycleLength;

  /// No description provided for @cycleLengthValue.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String cycleLengthValue(int count);

  /// No description provided for @anchorDate.
  ///
  /// In en, this message translates to:
  /// **'Anchor date'**
  String get anchorDate;

  /// No description provided for @timeZone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get timeZone;

  /// No description provided for @cycleDay.
  ///
  /// In en, this message translates to:
  /// **'Day {index}'**
  String cycleDay(int index);

  /// No description provided for @addSlot.
  ///
  /// In en, this message translates to:
  /// **'Add a slot'**
  String get addSlot;

  /// No description provided for @removeSlot.
  ///
  /// In en, this message translates to:
  /// **'Remove slot'**
  String get removeSlot;

  /// No description provided for @slotLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get slotLabel;

  /// No description provided for @startTime.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get startTime;

  /// No description provided for @endTime.
  ///
  /// In en, this message translates to:
  /// **'End time'**
  String get endTime;

  /// No description provided for @exceptions.
  ///
  /// In en, this message translates to:
  /// **'Date exceptions'**
  String get exceptions;

  /// No description provided for @addException.
  ///
  /// In en, this message translates to:
  /// **'Add exception'**
  String get addException;

  /// No description provided for @exceptionFree.
  ///
  /// In en, this message translates to:
  /// **'Free day'**
  String get exceptionFree;

  /// No description provided for @exceptionOverride.
  ///
  /// In en, this message translates to:
  /// **'Replace shifts'**
  String get exceptionOverride;

  /// No description provided for @exceptionExtra.
  ///
  /// In en, this message translates to:
  /// **'Extra shift'**
  String get exceptionExtra;

  /// No description provided for @exceptionNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get exceptionNote;

  /// No description provided for @exceptionDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get exceptionDate;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Next 28 days'**
  String get preview;

  /// No description provided for @conflictsFound.
  ///
  /// In en, this message translates to:
  /// **'Some shifts overlap. Fix them before saving.'**
  String get conflictsFound;

  /// No description provided for @noConflicts.
  ///
  /// In en, this message translates to:
  /// **'No overlapping shifts.'**
  String get noConflicts;

  /// No description provided for @savePattern.
  ///
  /// In en, this message translates to:
  /// **'Save pattern'**
  String get savePattern;

  /// No description provided for @deletePatternQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this shift pattern?'**
  String get deletePatternQuestion;

  /// No description provided for @deletePatternBody.
  ///
  /// In en, this message translates to:
  /// **'Its shifts will disappear from the calendar.'**
  String get deletePatternBody;

  /// No description provided for @discardChangesQuestion.
  ///
  /// In en, this message translates to:
  /// **'Discard your changes?'**
  String get discardChangesQuestion;

  /// No description provided for @discardChangesBody.
  ///
  /// In en, this message translates to:
  /// **'This shift pattern has unsaved changes. Leaving now will not save them.'**
  String get discardChangesBody;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @discardChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discardChanges;

  /// No description provided for @invalidTimeZone.
  ///
  /// In en, this message translates to:
  /// **'Use an IANA time zone such as Europe/Madrid.'**
  String get invalidTimeZone;

  /// No description provided for @patternNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Give the pattern a name.'**
  String get patternNameRequired;

  /// No description provided for @noShiftPatterns.
  ///
  /// In en, this message translates to:
  /// **'No shift patterns yet.'**
  String get noShiftPatterns;

  /// No description provided for @noSlots.
  ///
  /// In en, this message translates to:
  /// **'No slots on this day.'**
  String get noSlots;

  /// No description provided for @noExceptions.
  ///
  /// In en, this message translates to:
  /// **'No exceptions.'**
  String get noExceptions;

  /// No description provided for @adjustShifts.
  ///
  /// In en, this message translates to:
  /// **'Adjust shifts'**
  String get adjustShifts;

  /// No description provided for @shiftDayTitle.
  ///
  /// In en, this message translates to:
  /// **'Day shifts'**
  String get shiftDayTitle;

  /// No description provided for @shiftDayUsual.
  ///
  /// In en, this message translates to:
  /// **'Usual'**
  String get shiftDayUsual;

  /// No description provided for @shiftDayWorking.
  ///
  /// In en, this message translates to:
  /// **'Working'**
  String get shiftDayWorking;

  /// No description provided for @shiftDayFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get shiftDayFree;

  /// No description provided for @shiftDayFreeAllDay.
  ///
  /// In en, this message translates to:
  /// **'Free all day'**
  String get shiftDayFreeAllDay;

  /// No description provided for @shiftDayShiftCount.
  ///
  /// In en, this message translates to:
  /// **'{count} shifts'**
  String shiftDayShiftCount(int count);

  /// No description provided for @shiftDayMultipleHint.
  ///
  /// In en, this message translates to:
  /// **'This day has more than one shift. Edit the pattern to change them.'**
  String get shiftDayMultipleHint;

  /// No description provided for @shiftTimes.
  ///
  /// In en, this message translates to:
  /// **'Shift times'**
  String get shiftTimes;

  /// No description provided for @shiftChecklist.
  ///
  /// In en, this message translates to:
  /// **'Shift checklist'**
  String get shiftChecklist;

  /// No description provided for @shiftChecklistSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Items to tick off on each shift of this pattern.'**
  String get shiftChecklistSubtitle;

  /// No description provided for @addChecklistItem.
  ///
  /// In en, this message translates to:
  /// **'Add checklist item'**
  String get addChecklistItem;

  /// No description provided for @checklistItemLabel.
  ///
  /// In en, this message translates to:
  /// **'Checklist item'**
  String get checklistItemLabel;

  /// No description provided for @checklistAppliesTo.
  ///
  /// In en, this message translates to:
  /// **'Applies to'**
  String get checklistAppliesTo;

  /// No description provided for @noChecklistItems.
  ///
  /// In en, this message translates to:
  /// **'No checklist items yet.'**
  String get noChecklistItems;

  /// No description provided for @checklistDone.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done'**
  String checklistDone(int done, int total);

  /// No description provided for @devices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get devices;

  /// No description provided for @devicesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pair your own devices over the local network.'**
  String get devicesSubtitle;

  /// No description provided for @thisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get thisDevice;

  /// No description provided for @pairingIdentity.
  ///
  /// In en, this message translates to:
  /// **'Pairing identity'**
  String get pairingIdentity;

  /// No description provided for @pairingIdentitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'A local username and PIN. Never sent anywhere.'**
  String get pairingIdentitySubtitle;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @deviceName.
  ///
  /// In en, this message translates to:
  /// **'Device name'**
  String get deviceName;

  /// No description provided for @pin.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get pin;

  /// No description provided for @pinHint.
  ///
  /// In en, this message translates to:
  /// **'6 to 12 digits.'**
  String get pinHint;

  /// No description provided for @createIdentity.
  ///
  /// In en, this message translates to:
  /// **'Create identity'**
  String get createIdentity;

  /// No description provided for @identityCreated.
  ///
  /// In en, this message translates to:
  /// **'Pairing identity created.'**
  String get identityCreated;

  /// No description provided for @editIdentity.
  ///
  /// In en, this message translates to:
  /// **'Edit identity'**
  String get editIdentity;

  /// No description provided for @changePin.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get changePin;

  /// No description provided for @currentPin.
  ///
  /// In en, this message translates to:
  /// **'Current PIN'**
  String get currentPin;

  /// No description provided for @newPin.
  ///
  /// In en, this message translates to:
  /// **'New PIN'**
  String get newPin;

  /// No description provided for @identityRequired.
  ///
  /// In en, this message translates to:
  /// **'Set a username and PIN before pairing.'**
  String get identityRequired;

  /// No description provided for @pairDevice.
  ///
  /// In en, this message translates to:
  /// **'Pair a device'**
  String get pairDevice;

  /// No description provided for @showPairingCode.
  ///
  /// In en, this message translates to:
  /// **'Show a code on this device'**
  String get showPairingCode;

  /// No description provided for @enterPairingCode.
  ///
  /// In en, this message translates to:
  /// **'Enter a code from another device'**
  String get enterPairingCode;

  /// No description provided for @pairingCode.
  ///
  /// In en, this message translates to:
  /// **'Pairing code'**
  String get pairingCode;

  /// No description provided for @pairingCodeHint.
  ///
  /// In en, this message translates to:
  /// **'On the other device, choose “Enter a code” and type this code.'**
  String get pairingCodeHint;

  /// No description provided for @pairingExpires.
  ///
  /// In en, this message translates to:
  /// **'Valid for five minutes.'**
  String get pairingExpires;

  /// No description provided for @newCode.
  ///
  /// In en, this message translates to:
  /// **'New code'**
  String get newCode;

  /// No description provided for @pairingSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Paired with {name}.'**
  String pairingSucceeded(String name);

  /// No description provided for @pairingFailed.
  ///
  /// In en, this message translates to:
  /// **'Pairing failed: {error}'**
  String pairingFailed(String error);

  /// No description provided for @discoveredOnNetwork.
  ///
  /// In en, this message translates to:
  /// **'Found on this network'**
  String get discoveredOnNetwork;

  /// No description provided for @noDiscoveredDevices.
  ///
  /// In en, this message translates to:
  /// **'No other Sundial devices found yet.'**
  String get noDiscoveredDevices;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @port.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get port;

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get code;

  /// No description provided for @pair.
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get pair;

  /// No description provided for @pairedDevices.
  ///
  /// In en, this message translates to:
  /// **'Paired devices'**
  String get pairedDevices;

  /// No description provided for @noPairedDevices.
  ///
  /// In en, this message translates to:
  /// **'No paired devices yet.'**
  String get noPairedDevices;

  /// No description provided for @noPairedDevicesHint.
  ///
  /// In en, this message translates to:
  /// **'Pair a phone or computer to sync your plan here.'**
  String get noPairedDevicesHint;

  /// No description provided for @unpair.
  ///
  /// In en, this message translates to:
  /// **'Unpair'**
  String get unpair;

  /// No description provided for @unpairQuestion.
  ///
  /// In en, this message translates to:
  /// **'Unpair this device?'**
  String get unpairQuestion;

  /// No description provided for @unpairBody.
  ///
  /// In en, this message translates to:
  /// **'It disappears from this device. The other device keeps its own copy.'**
  String get unpairBody;

  /// No description provided for @lastSeen.
  ///
  /// In en, this message translates to:
  /// **'Last seen {time}'**
  String lastSeen(String time);

  /// No description provided for @neverReached.
  ///
  /// In en, this message translates to:
  /// **'Not reached yet'**
  String get neverReached;

  /// No description provided for @refreshDevices.
  ///
  /// In en, this message translates to:
  /// **'Refresh devices'**
  String get refreshDevices;

  /// No description provided for @remoteToday.
  ///
  /// In en, this message translates to:
  /// **'{entries} entries, {shifts} shifts today'**
  String remoteToday(int entries, int shifts);

  /// No description provided for @remoteNextShift.
  ///
  /// In en, this message translates to:
  /// **'Next shift: {label}'**
  String remoteNextShift(String label);

  /// No description provided for @remoteShopping.
  ///
  /// In en, this message translates to:
  /// **'{count} shopping items open'**
  String remoteShopping(int count);

  /// No description provided for @remoteContexts.
  ///
  /// In en, this message translates to:
  /// **'{count} jobs, homes or people'**
  String remoteContexts(int count);

  /// No description provided for @remoteInventory.
  ///
  /// In en, this message translates to:
  /// **'{count} inventory items'**
  String remoteInventory(int count);

  /// No description provided for @syncStatusNever.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get syncStatusNever;

  /// No description provided for @syncStatusPulling.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncStatusPulling;

  /// No description provided for @syncStatusLast.
  ///
  /// In en, this message translates to:
  /// **'Last synced {time}'**
  String syncStatusLast(String time);

  /// No description provided for @syncStatusError.
  ///
  /// In en, this message translates to:
  /// **'Sync error: {error}'**
  String syncStatusError(String error);

  /// No description provided for @syncStatusReplacing.
  ///
  /// In en, this message translates to:
  /// **'Replacing this device\'s plan…'**
  String get syncStatusReplacing;

  /// No description provided for @syncOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get syncOnline;

  /// No description provided for @syncOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get syncOffline;

  /// No description provided for @syncUnknownStatus.
  ///
  /// In en, this message translates to:
  /// **'Not detected'**
  String get syncUnknownStatus;

  /// No description provided for @syncChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get syncChecking;

  /// No description provided for @syncNearby.
  ///
  /// In en, this message translates to:
  /// **'Found on this network'**
  String get syncNearby;

  /// No description provided for @syncConnectionDetails.
  ///
  /// In en, this message translates to:
  /// **'Connection details'**
  String get syncConnectionDetails;

  /// No description provided for @syncDetailStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get syncDetailStatus;

  /// No description provided for @syncDetailAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get syncDetailAddress;

  /// No description provided for @syncDetailDiscovered.
  ///
  /// In en, this message translates to:
  /// **'Last found on this network'**
  String get syncDetailDiscovered;

  /// No description provided for @syncDetailContact.
  ///
  /// In en, this message translates to:
  /// **'Last successful contact'**
  String get syncDetailContact;

  /// No description provided for @syncDetailProbe.
  ///
  /// In en, this message translates to:
  /// **'Last connection check'**
  String get syncDetailProbe;

  /// No description provided for @syncDetailSync.
  ///
  /// In en, this message translates to:
  /// **'Last synced'**
  String get syncDetailSync;

  /// No description provided for @syncDetailError.
  ///
  /// In en, this message translates to:
  /// **'Last sync error'**
  String get syncDetailError;

  /// No description provided for @syncDiscoveryState.
  ///
  /// In en, this message translates to:
  /// **'Network discovery'**
  String get syncDiscoveryState;

  /// No description provided for @syncDiscoveryAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get syncDiscoveryAvailable;

  /// No description provided for @syncDiscoveryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get syncDiscoveryUnavailable;

  /// No description provided for @syncNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get syncNever;

  /// No description provided for @syncNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get syncNone;

  /// No description provided for @syncCheckNow.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get syncCheckNow;

  /// No description provided for @differentPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Different plan'**
  String get differentPlanTitle;

  /// No description provided for @differentPlanBody.
  ///
  /// In en, this message translates to:
  /// **'{name} keeps its own plan. Choose which plan this device should use.'**
  String differentPlanBody(String name);

  /// No description provided for @usePeerPlan.
  ///
  /// In en, this message translates to:
  /// **'Use {name}\'s plan'**
  String usePeerPlan(String name);

  /// No description provided for @keepThisPlan.
  ///
  /// In en, this message translates to:
  /// **'Keep this plan'**
  String get keepThisPlan;

  /// No description provided for @keepThisPlanNote.
  ///
  /// In en, this message translates to:
  /// **'To adopt this plan instead, open Sundial on {name} and choose “Replace this device from …”.'**
  String keepThisPlanNote(String name);

  /// No description provided for @replaceFromDevice.
  ///
  /// In en, this message translates to:
  /// **'Replace this device from {name}'**
  String replaceFromDevice(String name);

  /// No description provided for @replaceWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace this device\'s plan?'**
  String get replaceWarningTitle;

  /// No description provided for @replaceWarningBody.
  ///
  /// In en, this message translates to:
  /// **'The plan on {name} replaces this device\'s plan. Identity, pairing and device-local settings stay. A backup is written first when this device has data.'**
  String replaceWarningBody(String name);

  /// No description provided for @replacePinLabel.
  ///
  /// In en, this message translates to:
  /// **'This device\'s PIN'**
  String get replacePinLabel;

  /// No description provided for @replaceAction.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replaceAction;

  /// No description provided for @replaceDone.
  ///
  /// In en, this message translates to:
  /// **'The plan was replaced.'**
  String get replaceDone;

  /// No description provided for @replaceFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not replace the plan: {error}'**
  String replaceFailed(String error);

  /// No description provided for @knownDevicesTitle.
  ///
  /// In en, this message translates to:
  /// **'Known from your other devices'**
  String get knownDevicesTitle;

  /// No description provided for @knownDevicesBody.
  ///
  /// In en, this message translates to:
  /// **'These devices share a plan with a paired device. Pair them directly so their changes reach this device.'**
  String get knownDevicesBody;

  /// No description provided for @knownDeviceFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint {fingerprint}'**
  String knownDeviceFingerprint(String fingerprint);

  /// No description provided for @serverOnPort.
  ///
  /// In en, this message translates to:
  /// **'Server on port {port}'**
  String serverOnPort(int port);

  /// No description provided for @serverOff.
  ///
  /// In en, this message translates to:
  /// **'Server off'**
  String get serverOff;

  /// No description provided for @syncLocalOnline.
  ///
  /// In en, this message translates to:
  /// **'Online · {address}:{port}'**
  String syncLocalOnline(String address, int port);

  /// No description provided for @syncLocalWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a LAN address'**
  String get syncLocalWaiting;

  /// No description provided for @syncLocalOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get syncLocalOffline;

  /// No description provided for @syncReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting after a network change…'**
  String get syncReconnecting;

  /// No description provided for @discoveryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Network discovery is unavailable. Use the address manually.'**
  String get discoveryUnavailable;

  /// No description provided for @identityFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Certificate fingerprint'**
  String get identityFingerprint;

  /// No description provided for @manualAddress.
  ///
  /// In en, this message translates to:
  /// **'Device address'**
  String get manualAddress;

  /// No description provided for @manualAddressHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the address and port shown on the other device. Use this when network discovery is blocked.'**
  String get manualAddressHint;

  /// No description provided for @hostHint.
  ///
  /// In en, this message translates to:
  /// **'192.168.1.100'**
  String get hostHint;

  /// No description provided for @mcpEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Local MCP endpoint'**
  String get mcpEndpoint;

  /// No description provided for @mcpEndpointSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read-only by default, loopback only, off unless enabled.'**
  String get mcpEndpointSubtitle;

  /// No description provided for @mcpStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start the MCP server: {error}'**
  String mcpStartFailed(String error);

  /// No description provided for @mcpWriteTools.
  ///
  /// In en, this message translates to:
  /// **'Allow write tools'**
  String get mcpWriteTools;

  /// No description provided for @mcpWriteToolsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lets the local agent create and complete entries.'**
  String get mcpWriteToolsSubtitle;

  /// No description provided for @mcpToken.
  ///
  /// In en, this message translates to:
  /// **'Access token'**
  String get mcpToken;

  /// No description provided for @mcpTokenHint.
  ///
  /// In en, this message translates to:
  /// **'Use it as a Bearer token. Rotating it disconnects existing agents.'**
  String get mcpTokenHint;

  /// No description provided for @rotateToken.
  ///
  /// In en, this message translates to:
  /// **'Rotate token'**
  String get rotateToken;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied.'**
  String get copied;

  /// No description provided for @mcpLoopbackHint.
  ///
  /// In en, this message translates to:
  /// **'Bound to 127.0.0.1 only. The agent must run on this machine.'**
  String get mcpLoopbackHint;

  /// No description provided for @mcpRunning.
  ///
  /// In en, this message translates to:
  /// **'Listening on 127.0.0.1:{port}'**
  String mcpRunning(int port);

  /// No description provided for @mcpStopped.
  ///
  /// In en, this message translates to:
  /// **'MCP endpoint is off.'**
  String get mcpStopped;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search entries, tags, items'**
  String get searchHint;

  /// No description provided for @searchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Type a title, a note, a tag or a household item.'**
  String get searchPrompt;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches “{query}”.'**
  String searchNoResults(String query);

  /// No description provided for @searchEntries.
  ///
  /// In en, this message translates to:
  /// **'Entries'**
  String get searchEntries;

  /// No description provided for @searchHomeItems.
  ///
  /// In en, this message translates to:
  /// **'Home items'**
  String get searchHomeItems;

  /// No description provided for @nextShiftPrefix.
  ///
  /// In en, this message translates to:
  /// **'Next: '**
  String get nextShiftPrefix;

  /// No description provided for @backupRestoredReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders have been rescheduled.'**
  String get backupRestoredReminders;

  /// No description provided for @dayView.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get dayView;

  /// No description provided for @shiftTags.
  ///
  /// In en, this message translates to:
  /// **'Job tags'**
  String get shiftTags;

  /// No description provided for @commuteOverride.
  ///
  /// In en, this message translates to:
  /// **'Commute override'**
  String get commuteOverride;

  /// No description provided for @windDownOverride.
  ///
  /// In en, this message translates to:
  /// **'Wind-down override'**
  String get windDownOverride;

  /// No description provided for @inheritSleepBuffers.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to use the sleep settings.'**
  String get inheritSleepBuffers;

  /// No description provided for @endDate.
  ///
  /// In en, this message translates to:
  /// **'Ends on'**
  String get endDate;

  /// No description provided for @multiDayHint.
  ///
  /// In en, this message translates to:
  /// **'Leave the end date empty for a single day.'**
  String get multiDayHint;

  /// No description provided for @skipThisOccurrence.
  ///
  /// In en, this message translates to:
  /// **'Skip this occurrence'**
  String get skipThisOccurrence;

  /// No description provided for @skippedOccurrences.
  ///
  /// In en, this message translates to:
  /// **'Skipped dates'**
  String get skippedOccurrences;

  /// No description provided for @recurrenceExceptions.
  ///
  /// In en, this message translates to:
  /// **'Exceptions'**
  String get recurrenceExceptions;

  /// No description provided for @exportCalendar.
  ///
  /// In en, this message translates to:
  /// **'Export calendar (.ics)'**
  String get exportCalendar;

  /// No description provided for @exportCalendarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Share a read-only calendar file. No account or network is used.'**
  String get exportCalendarSubtitle;

  /// No description provided for @calendarExported.
  ///
  /// In en, this message translates to:
  /// **'Calendar exported to {path}'**
  String calendarExported(String path);

  /// No description provided for @calendarExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export the calendar: {error}'**
  String calendarExportFailed(String error);

  /// No description provided for @icsUpdated.
  ///
  /// In en, this message translates to:
  /// **'{count} updated'**
  String icsUpdated(int count);

  /// No description provided for @onlyThisOccurrence.
  ///
  /// In en, this message translates to:
  /// **'Only this occurrence'**
  String get onlyThisOccurrence;

  /// No description provided for @onlyThisOccurrenceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep the series and change just this date.'**
  String get onlyThisOccurrenceSubtitle;

  /// No description provided for @singleDay.
  ///
  /// In en, this message translates to:
  /// **'Single day'**
  String get singleDay;

  /// No description provided for @automaticBackups.
  ///
  /// In en, this message translates to:
  /// **'Automatic local backups'**
  String get automaticBackups;

  /// No description provided for @automaticBackupsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A daily JSON copy in the app folder. Older copies rotate out.'**
  String get automaticBackupsSubtitle;

  /// No description provided for @keepBackups.
  ///
  /// In en, this message translates to:
  /// **'Copies to keep'**
  String get keepBackups;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsv;

  /// No description provided for @exportCsvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Entries, shopping or inventory.'**
  String get exportCsvSubtitle;

  /// No description provided for @importCsv.
  ///
  /// In en, this message translates to:
  /// **'Import CSV'**
  String get importCsv;

  /// No description provided for @importCsvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Entries, shopping or inventory.'**
  String get importCsvSubtitle;

  /// No description provided for @csvEntries.
  ///
  /// In en, this message translates to:
  /// **'Entries'**
  String get csvEntries;

  /// No description provided for @csvShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get csvShopping;

  /// No description provided for @csvInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get csvInventory;

  /// No description provided for @csvExported.
  ///
  /// In en, this message translates to:
  /// **'CSV exported to {path}'**
  String csvExported(String path);

  /// No description provided for @csvExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export the CSV: {error}'**
  String csvExportFailed(String error);

  /// No description provided for @csvImportDone.
  ///
  /// In en, this message translates to:
  /// **'{imported} imported, {duplicates} duplicates, {skipped} skipped'**
  String csvImportDone(int imported, int duplicates, int skipped);

  /// No description provided for @csvImportEmpty.
  ///
  /// In en, this message translates to:
  /// **'No rows to import.'**
  String get csvImportEmpty;

  /// No description provided for @gymmaneImport.
  ///
  /// In en, this message translates to:
  /// **'GymMane schedule'**
  String get gymmaneImport;

  /// No description provided for @gymmaneImportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read-only weekly gym blocks from a GymMane JSON backup.'**
  String get gymmaneImportSubtitle;

  /// No description provided for @gymmaneImportDone.
  ///
  /// In en, this message translates to:
  /// **'{imported} blocks imported ({timed} timed, {allDay} all-day), {skipped} skipped.'**
  String gymmaneImportDone(int imported, int timed, int allDay, int skipped);

  /// No description provided for @gymmaneImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import GymMane: {error}'**
  String gymmaneImportFailed(String error);

  /// No description provided for @gymmaneImportEmpty.
  ///
  /// In en, this message translates to:
  /// **'The backup has no weekly plan.'**
  String get gymmaneImportEmpty;

  /// No description provided for @purchaseHistory.
  ///
  /// In en, this message translates to:
  /// **'Purchase history'**
  String get purchaseHistory;

  /// No description provided for @purchaseHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No purchases recorded yet.'**
  String get purchaseHistoryEmpty;

  /// No description provided for @increaseQuantity.
  ///
  /// In en, this message translates to:
  /// **'Increase quantity'**
  String get increaseQuantity;

  /// No description provided for @decreaseQuantity.
  ///
  /// In en, this message translates to:
  /// **'Decrease quantity'**
  String get decreaseQuantity;

  /// No description provided for @lowStockCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items below their minimum stock'**
  String lowStockCount(int count);

  /// No description provided for @maintenance.
  ///
  /// In en, this message translates to:
  /// **'Gadgets'**
  String get maintenance;

  /// No description provided for @maintenanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Service schedules for appliances, filters and vehicles.'**
  String get maintenanceSubtitle;

  /// No description provided for @maintenanceDue.
  ///
  /// In en, this message translates to:
  /// **'Due now'**
  String get maintenanceDue;

  /// No description provided for @maintenanceUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get maintenanceUpcoming;

  /// No description provided for @maintenanceNone.
  ///
  /// In en, this message translates to:
  /// **'No maintenance tasks yet.'**
  String get maintenanceNone;

  /// No description provided for @maintenanceDone.
  ///
  /// In en, this message translates to:
  /// **'Done. Next due {date}.'**
  String maintenanceDone(String date);

  /// No description provided for @clearChecked.
  ///
  /// In en, this message translates to:
  /// **'Clear bought'**
  String get clearChecked;

  /// No description provided for @clearCheckedBody.
  ///
  /// In en, this message translates to:
  /// **'Remove every bought line? This cannot be undone.'**
  String get clearCheckedBody;

  /// No description provided for @shoppingToBuy.
  ///
  /// In en, this message translates to:
  /// **'To buy'**
  String get shoppingToBuy;

  /// No description provided for @shoppingBought.
  ///
  /// In en, this message translates to:
  /// **'Bought'**
  String get shoppingBought;

  /// No description provided for @shoppingOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get shoppingOther;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @beforeStart.
  ///
  /// In en, this message translates to:
  /// **'Before the start'**
  String get beforeStart;

  /// No description provided for @atTimeSection.
  ///
  /// In en, this message translates to:
  /// **'At a time'**
  String get atTimeSection;

  /// No description provided for @addTime.
  ///
  /// In en, this message translates to:
  /// **'Add time'**
  String get addTime;

  /// No description provided for @customReminderHint.
  ///
  /// In en, this message translates to:
  /// **'A custom time fires on the occurrence day in the device timezone.'**
  String get customReminderHint;

  /// No description provided for @workHours.
  ///
  /// In en, this message translates to:
  /// **'Work hours'**
  String get workHours;

  /// No description provided for @workHoursSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hide Work tasks outside these hours. Work deadlines stay visible.'**
  String get workHoursSubtitle;

  /// No description provided for @quietHours.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get quietHours;

  /// No description provided for @quietHoursSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pause notifications during this window.'**
  String get quietHoursSubtitle;

  /// No description provided for @mcpTools.
  ///
  /// In en, this message translates to:
  /// **'MCP tools'**
  String get mcpTools;

  /// No description provided for @mcpToolsHint.
  ///
  /// In en, this message translates to:
  /// **'Loopback only. Initialize returns an Mcp-Session-Id; later calls need that session and MCP-Protocol-Version 2025-06-18. Results are JSON. Writes stay gated by the switch above.'**
  String get mcpToolsHint;

  /// No description provided for @hoursWindow.
  ///
  /// In en, this message translates to:
  /// **'Set window'**
  String get hoursWindow;

  /// No description provided for @todayTab.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todayTab;

  /// No description provided for @planTab.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get planTab;

  /// No description provided for @statsTab.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get statsTab;

  /// No description provided for @workTab.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get workTab;

  /// No description provided for @homeTab.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeTab;

  /// No description provided for @personalTab.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get personalTab;

  /// No description provided for @spacesTab.
  ///
  /// In en, this message translates to:
  /// **'Spaces'**
  String get spacesTab;

  /// No description provided for @workSpace.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get workSpace;

  /// No description provided for @homeSpace.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeSpace;

  /// No description provided for @personalSpace.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get personalSpace;

  /// No description provided for @jobs.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get jobs;

  /// No description provided for @homes.
  ///
  /// In en, this message translates to:
  /// **'Homes'**
  String get homes;

  /// No description provided for @chooseHome.
  ///
  /// In en, this message translates to:
  /// **'Choose a home'**
  String get chooseHome;

  /// No description provided for @peopleAndGroups.
  ///
  /// In en, this message translates to:
  /// **'People & groups'**
  String get peopleAndGroups;

  /// No description provided for @projectsSection.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get projectsSection;

  /// No description provided for @householdSection.
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get householdSection;

  /// No description provided for @tasksSection.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasksSection;

  /// No description provided for @habitsSection.
  ///
  /// In en, this message translates to:
  /// **'Habits'**
  String get habitsSection;

  /// No description provided for @gadgetsSection.
  ///
  /// In en, this message translates to:
  /// **'Gadgets'**
  String get gadgetsSection;

  /// No description provided for @inventorySection.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get inventorySection;

  /// No description provided for @shoppingSection.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get shoppingSection;

  /// No description provided for @newJob.
  ///
  /// In en, this message translates to:
  /// **'New job'**
  String get newJob;

  /// No description provided for @editJob.
  ///
  /// In en, this message translates to:
  /// **'Edit job'**
  String get editJob;

  /// No description provided for @newHome.
  ///
  /// In en, this message translates to:
  /// **'New home'**
  String get newHome;

  /// No description provided for @editHome.
  ///
  /// In en, this message translates to:
  /// **'Edit home'**
  String get editHome;

  /// No description provided for @newPerson.
  ///
  /// In en, this message translates to:
  /// **'New person or group'**
  String get newPerson;

  /// No description provided for @editPerson.
  ///
  /// In en, this message translates to:
  /// **'Edit person or group'**
  String get editPerson;

  /// No description provided for @newProject.
  ///
  /// In en, this message translates to:
  /// **'New project'**
  String get newProject;

  /// No description provided for @editProject.
  ///
  /// In en, this message translates to:
  /// **'Edit project'**
  String get editProject;

  /// No description provided for @jobName.
  ///
  /// In en, this message translates to:
  /// **'Job name'**
  String get jobName;

  /// No description provided for @homeName.
  ///
  /// In en, this message translates to:
  /// **'Home name'**
  String get homeName;

  /// No description provided for @personName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get personName;

  /// No description provided for @projectName.
  ///
  /// In en, this message translates to:
  /// **'Project name'**
  String get projectName;

  /// No description provided for @projectDescription.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get projectDescription;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @descriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get descriptionOptional;

  /// No description provided for @icon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get icon;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get color;

  /// No description provided for @image.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get image;

  /// No description provided for @chooseIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose an icon'**
  String get chooseIcon;

  /// No description provided for @searchIcons.
  ///
  /// In en, this message translates to:
  /// **'Search icons'**
  String get searchIcons;

  /// No description provided for @noIconsFound.
  ///
  /// In en, this message translates to:
  /// **'No icon matches that search.'**
  String get noIconsFound;

  /// No description provided for @recommendedIcons.
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get recommendedIcons;

  /// No description provided for @allIcons.
  ///
  /// In en, this message translates to:
  /// **'All icons'**
  String get allIcons;

  /// No description provided for @chooseImage.
  ///
  /// In en, this message translates to:
  /// **'Choose image'**
  String get chooseImage;

  /// No description provided for @changeImage.
  ///
  /// In en, this message translates to:
  /// **'Change image'**
  String get changeImage;

  /// No description provided for @removeImage.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get removeImage;

  /// No description provided for @imageHintEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add a photo or keep the icon.'**
  String get imageHintEmpty;

  /// No description provided for @imageHintSet.
  ///
  /// In en, this message translates to:
  /// **'Replace the photo or remove it.'**
  String get imageHintSet;

  /// No description provided for @createJob.
  ///
  /// In en, this message translates to:
  /// **'Create job'**
  String get createJob;

  /// No description provided for @createHome.
  ///
  /// In en, this message translates to:
  /// **'Create home'**
  String get createHome;

  /// No description provided for @createPerson.
  ///
  /// In en, this message translates to:
  /// **'Create person or group'**
  String get createPerson;

  /// No description provided for @createProject.
  ///
  /// In en, this message translates to:
  /// **'Create project'**
  String get createProject;

  /// No description provided for @noJobs.
  ///
  /// In en, this message translates to:
  /// **'No jobs yet.'**
  String get noJobs;

  /// No description provided for @noJobsHint.
  ///
  /// In en, this message translates to:
  /// **'Add a job to give its shifts, projects and tasks a home.'**
  String get noJobsHint;

  /// No description provided for @noHomes.
  ///
  /// In en, this message translates to:
  /// **'No homes yet.'**
  String get noHomes;

  /// No description provided for @noHomesHint.
  ///
  /// In en, this message translates to:
  /// **'Homes group house projects and tasks. Inventory and shopping work without one.'**
  String get noHomesHint;

  /// No description provided for @noPeople.
  ///
  /// In en, this message translates to:
  /// **'No people or groups yet.'**
  String get noPeople;

  /// No description provided for @noPeopleHint.
  ///
  /// In en, this message translates to:
  /// **'Use projects to keep time with different people separate.'**
  String get noPeopleHint;

  /// No description provided for @noProjects.
  ///
  /// In en, this message translates to:
  /// **'No projects yet.'**
  String get noProjects;

  /// No description provided for @noProjectsHint.
  ///
  /// In en, this message translates to:
  /// **'Projects group related tasks without adding another space.'**
  String get noProjectsHint;

  /// No description provided for @noHabits.
  ///
  /// In en, this message translates to:
  /// **'No habits yet.'**
  String get noHabits;

  /// No description provided for @noHabitsHint.
  ///
  /// In en, this message translates to:
  /// **'Add a habit to track a personal routine.'**
  String get noHabitsHint;

  /// No description provided for @noTasks.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get noTasks;

  /// No description provided for @noTasksHint.
  ///
  /// In en, this message translates to:
  /// **'Add a task from this screen or from Today.'**
  String get noTasksHint;

  /// No description provided for @upcomingTasks.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcomingTasks;

  /// No description provided for @openTasks.
  ///
  /// In en, this message translates to:
  /// **'Open tasks'**
  String get openTasks;

  /// No description provided for @overdueTasks.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdueTasks;

  /// No description provided for @unscheduledTasks.
  ///
  /// In en, this message translates to:
  /// **'Anytime'**
  String get unscheduledTasks;

  /// No description provided for @taskCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0 {No tasks} =1 {1 task} other {{count} tasks}}'**
  String taskCount(int count);

  /// No description provided for @projectCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0 {No projects} =1 {1 project} other {{count} projects}}'**
  String projectCount(int count);

  /// No description provided for @habitCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0 {No habits} =1 {1 habit} other {{count} habits}}'**
  String habitCount(int count);

  /// No description provided for @addTask.
  ///
  /// In en, this message translates to:
  /// **'Add a task'**
  String get addTask;

  /// No description provided for @addTaskFor.
  ///
  /// In en, this message translates to:
  /// **'Add a task for {name}'**
  String addTaskFor(String name);

  /// No description provided for @jobSummary.
  ///
  /// In en, this message translates to:
  /// **'Shifts, checklists and work projects'**
  String get jobSummary;

  /// No description provided for @homeSummary.
  ///
  /// In en, this message translates to:
  /// **'Inventory, gadgets and household projects'**
  String get homeSummary;

  /// No description provided for @personalSummary.
  ///
  /// In en, this message translates to:
  /// **'Projects, habits and personal admin'**
  String get personalSummary;

  /// No description provided for @manageJobs.
  ///
  /// In en, this message translates to:
  /// **'Manage jobs'**
  String get manageJobs;

  /// No description provided for @manageHomes.
  ///
  /// In en, this message translates to:
  /// **'Manage homes'**
  String get manageHomes;

  /// No description provided for @managePeople.
  ///
  /// In en, this message translates to:
  /// **'Manage people and groups'**
  String get managePeople;

  /// No description provided for @noContextsYet.
  ///
  /// In en, this message translates to:
  /// **'Create one to get started.'**
  String get noContextsYet;

  /// No description provided for @addFirstContext.
  ///
  /// In en, this message translates to:
  /// **'Create the first one'**
  String get addFirstContext;

  /// No description provided for @shiftChecklists.
  ///
  /// In en, this message translates to:
  /// **'Shift checklists'**
  String get shiftChecklists;

  /// No description provided for @checklistForDay.
  ///
  /// In en, this message translates to:
  /// **'Checklist for day {day}'**
  String checklistForDay(int day);

  /// No description provided for @allDays.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get allDays;

  /// No description provided for @checklistItemHint.
  ///
  /// In en, this message translates to:
  /// **'What needs doing?'**
  String get checklistItemHint;

  /// No description provided for @reorderChecklistHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder. Different days can have different lists.'**
  String get reorderChecklistHint;

  /// No description provided for @addProject.
  ///
  /// In en, this message translates to:
  /// **'Add project'**
  String get addProject;

  /// No description provided for @addHabit.
  ///
  /// In en, this message translates to:
  /// **'Add habit'**
  String get addHabit;

  /// No description provided for @editHabit.
  ///
  /// In en, this message translates to:
  /// **'Edit habit'**
  String get editHabit;

  /// No description provided for @deleteHabitQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this habit?'**
  String get deleteHabitQuestion;

  /// No description provided for @deleteHabitBody.
  ///
  /// In en, this message translates to:
  /// **'It and its check-in history will disappear from your plan.'**
  String get deleteHabitBody;

  /// No description provided for @habitName.
  ///
  /// In en, this message translates to:
  /// **'Habit name'**
  String get habitName;

  /// No description provided for @habitTargetPeriod.
  ///
  /// In en, this message translates to:
  /// **'Target period'**
  String get habitTargetPeriod;

  /// No description provided for @targetPerWeek.
  ///
  /// In en, this message translates to:
  /// **'Target per week'**
  String get targetPerWeek;

  /// No description provided for @targetPerMonth.
  ///
  /// In en, this message translates to:
  /// **'Target per month'**
  String get targetPerMonth;

  /// No description provided for @timesPerWeek.
  ///
  /// In en, this message translates to:
  /// **'{count}× per week'**
  String timesPerWeek(int count);

  /// No description provided for @timesPerMonth.
  ///
  /// In en, this message translates to:
  /// **'{count}× per month'**
  String timesPerMonth(int count);

  /// No description provided for @increaseTarget.
  ///
  /// In en, this message translates to:
  /// **'Increase target'**
  String get increaseTarget;

  /// No description provided for @decreaseTarget.
  ///
  /// In en, this message translates to:
  /// **'Decrease target'**
  String get decreaseTarget;

  /// No description provided for @streakDays.
  ///
  /// In en, this message translates to:
  /// **'{count} day streak'**
  String streakDays(int count);

  /// No description provided for @streakWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count} week streak'**
  String streakWeeks(int count);

  /// No description provided for @streakMonths.
  ///
  /// In en, this message translates to:
  /// **'{count} month streak'**
  String streakMonths(int count);

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get thisMonth;

  /// No description provided for @habitHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get habitHistory;

  /// No description provided for @habitActiveDays.
  ///
  /// In en, this message translates to:
  /// **'Active days'**
  String get habitActiveDays;

  /// No description provided for @habitCheckIns.
  ///
  /// In en, this message translates to:
  /// **'Check-ins'**
  String get habitCheckIns;

  /// No description provided for @habitHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Filled days are done. Outlined days are scheduled.'**
  String get habitHistoryHint;

  /// No description provided for @habitMonthHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Each bar is one month. The number shows check-ins against the target.'**
  String get habitMonthHistoryHint;

  /// No description provided for @markHabitDone.
  ///
  /// In en, this message translates to:
  /// **'Mark done'**
  String get markHabitDone;

  /// No description provided for @habitDone.
  ///
  /// In en, this message translates to:
  /// **'Done today'**
  String get habitDone;

  /// No description provided for @logHabitOne.
  ///
  /// In en, this message translates to:
  /// **'Log one'**
  String get logHabitOne;

  /// No description provided for @undoHabitOne.
  ///
  /// In en, this message translates to:
  /// **'Undo one'**
  String get undoHabitOne;

  /// No description provided for @addGadget.
  ///
  /// In en, this message translates to:
  /// **'Add gadget'**
  String get addGadget;

  /// No description provided for @gadgetEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit gadget'**
  String get gadgetEdit;

  /// No description provided for @gadgetIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get gadgetIcon;

  /// No description provided for @gadgetIntervalDays.
  ///
  /// In en, this message translates to:
  /// **'Interval (days)'**
  String get gadgetIntervalDays;

  /// No description provided for @gadgetLastServiced.
  ///
  /// In en, this message translates to:
  /// **'Last serviced'**
  String get gadgetLastServiced;

  /// No description provided for @gadgetNeverServiced.
  ///
  /// In en, this message translates to:
  /// **'Never serviced'**
  String get gadgetNeverServiced;

  /// No description provided for @gadgetLastServicedOn.
  ///
  /// In en, this message translates to:
  /// **'Last serviced {date}'**
  String gadgetLastServicedOn(String date);

  /// No description provided for @gadgetNextDue.
  ///
  /// In en, this message translates to:
  /// **'Next due {date}'**
  String gadgetNextDue(String date);

  /// No description provided for @clearDate.
  ///
  /// In en, this message translates to:
  /// **'Clear date'**
  String get clearDate;

  /// No description provided for @clearText.
  ///
  /// In en, this message translates to:
  /// **'Clear text'**
  String get clearText;

  /// No description provided for @gadgetName.
  ///
  /// In en, this message translates to:
  /// **'Gadget name'**
  String get gadgetName;

  /// No description provided for @maintenanceIntervalDays.
  ///
  /// In en, this message translates to:
  /// **'Days between services'**
  String get maintenanceIntervalDays;

  /// No description provided for @nextDue.
  ///
  /// In en, this message translates to:
  /// **'Next due {date}'**
  String nextDue(String date);

  /// No description provided for @deleteContextQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deleteContextQuestion(String name);

  /// No description provided for @deleteContextBody.
  ///
  /// In en, this message translates to:
  /// **'Its tasks stay in your plan but lose this grouping. Its shifts, habits and household links are removed.'**
  String get deleteContextBody;

  /// No description provided for @deleteProjectQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this project?'**
  String get deleteProjectQuestion;

  /// No description provided for @deleteProjectBody.
  ///
  /// In en, this message translates to:
  /// **'Tasks lose this project but keep their space and context.'**
  String get deleteProjectBody;

  /// No description provided for @listView.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get listView;

  /// No description provided for @timelineView.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get timelineView;

  /// No description provided for @progressToday.
  ///
  /// In en, this message translates to:
  /// **'Today\'s progress'**
  String get progressToday;

  /// No description provided for @doneOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done'**
  String doneOfTotal(int done, int total);

  /// No description provided for @allDone.
  ///
  /// In en, this message translates to:
  /// **'Everything for today is done.'**
  String get allDone;

  /// No description provided for @tasksLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} left today'**
  String tasksLeft(int count);

  /// No description provided for @clockIn.
  ///
  /// In en, this message translates to:
  /// **'Clock in'**
  String get clockIn;

  /// No description provided for @clockOut.
  ///
  /// In en, this message translates to:
  /// **'Clock out'**
  String get clockOut;

  /// No description provided for @clockedIn.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get clockedIn;

  /// No description provided for @trackedTime.
  ///
  /// In en, this message translates to:
  /// **'Tracked'**
  String get trackedTime;

  /// No description provided for @trackedTimeValue.
  ///
  /// In en, this message translates to:
  /// **'{duration} tracked'**
  String trackedTimeValue(String duration);

  /// No description provided for @deadline.
  ///
  /// In en, this message translates to:
  /// **'Deadline'**
  String get deadline;

  /// No description provided for @dueIn.
  ///
  /// In en, this message translates to:
  /// **'Due in {time}'**
  String dueIn(String time);

  /// No description provided for @overdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdue;

  /// No description provided for @anytime.
  ///
  /// In en, this message translates to:
  /// **'Anytime'**
  String get anytime;

  /// No description provided for @dueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get dueDate;

  /// No description provided for @noDueDate.
  ///
  /// In en, this message translates to:
  /// **'No due date'**
  String get noDueDate;

  /// No description provided for @dueDateHint.
  ///
  /// In en, this message translates to:
  /// **'Optional. The date above is when you plan to see it; this is when it expires.'**
  String get dueDateHint;

  /// No description provided for @dueToday.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get dueToday;

  /// No description provided for @dueTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Due tomorrow'**
  String get dueTomorrow;

  /// No description provided for @dueOnDate.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String dueOnDate(String date);

  /// No description provided for @endsToday.
  ///
  /// In en, this message translates to:
  /// **'Ends today'**
  String get endsToday;

  /// No description provided for @endsOnDate.
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String endsOnDate(String date);

  /// No description provided for @dueAtTime.
  ///
  /// In en, this message translates to:
  /// **'Due {time}'**
  String dueAtTime(String time);

  /// No description provided for @dueTodayCount.
  ///
  /// In en, this message translates to:
  /// **'Due today: {count}'**
  String dueTodayCount(int count);

  /// No description provided for @priority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get priority;

  /// No description provided for @priorityNone.
  ///
  /// In en, this message translates to:
  /// **'No priority'**
  String get priorityNone;

  /// No description provided for @priorityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get priorityLow;

  /// No description provided for @priorityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get priorityMedium;

  /// No description provided for @priorityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get priorityHigh;

  /// No description provided for @completeTask.
  ///
  /// In en, this message translates to:
  /// **'Complete task'**
  String get completeTask;

  /// No description provided for @reopenTask.
  ///
  /// In en, this message translates to:
  /// **'Reopen'**
  String get reopenTask;

  /// No description provided for @plan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get plan;

  /// No description provided for @month.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get month;

  /// No description provided for @day.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get day;

  /// No description provided for @collapseCalendar.
  ///
  /// In en, this message translates to:
  /// **'Collapse calendar'**
  String get collapseCalendar;

  /// No description provided for @expandCalendar.
  ///
  /// In en, this message translates to:
  /// **'Expand calendar'**
  String get expandCalendar;

  /// No description provided for @desktopWeekHint.
  ///
  /// In en, this message translates to:
  /// **'Drag blocks to move them, drag the bottom edge to resize, or drag an empty slot to create.'**
  String get desktopWeekHint;

  /// No description provided for @createEntryAt.
  ///
  /// In en, this message translates to:
  /// **'Create at {time}'**
  String createEntryAt(String time);

  /// No description provided for @entryMoved.
  ///
  /// In en, this message translates to:
  /// **'Entry moved.'**
  String get entryMoved;

  /// No description provided for @couldNotMoveEntry.
  ///
  /// In en, this message translates to:
  /// **'Could not move the entry: {error}'**
  String couldNotMoveEntry(String error);

  /// No description provided for @stats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get stats;

  /// No description provided for @overview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get overview;

  /// No description provided for @completionRate.
  ///
  /// In en, this message translates to:
  /// **'Completion rate'**
  String get completionRate;

  /// No description provided for @tasksCompleted.
  ///
  /// In en, this message translates to:
  /// **'Tasks completed'**
  String get tasksCompleted;

  /// No description provided for @overdueDeadlines.
  ///
  /// In en, this message translates to:
  /// **'Overdue deadlines'**
  String get overdueDeadlines;

  /// No description provided for @byGroup.
  ///
  /// In en, this message translates to:
  /// **'By group'**
  String get byGroup;

  /// No description provided for @bySpace.
  ///
  /// In en, this message translates to:
  /// **'By space'**
  String get bySpace;

  /// No description provided for @byProject.
  ///
  /// In en, this message translates to:
  /// **'By project'**
  String get byProject;

  /// No description provided for @byDay.
  ///
  /// In en, this message translates to:
  /// **'By day'**
  String get byDay;

  /// No description provided for @noDataInRange.
  ///
  /// In en, this message translates to:
  /// **'No data in this range.'**
  String get noDataInRange;

  /// No description provided for @habitConsistency.
  ///
  /// In en, this message translates to:
  /// **'Habit consistency'**
  String get habitConsistency;

  /// No description provided for @rangeWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get rangeWeek;

  /// No description provided for @rangeMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get rangeMonth;

  /// No description provided for @rangeQuarter.
  ///
  /// In en, this message translates to:
  /// **'Quarter'**
  String get rangeQuarter;

  /// No description provided for @rangeYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get rangeYear;

  /// No description provided for @previousPeriod.
  ///
  /// In en, this message translates to:
  /// **'Previous period'**
  String get previousPeriod;

  /// No description provided for @nextPeriod.
  ///
  /// In en, this message translates to:
  /// **'Next period'**
  String get nextPeriod;

  /// No description provided for @allActivities.
  ///
  /// In en, this message translates to:
  /// **'All activities'**
  String get allActivities;

  /// No description provided for @activities.
  ///
  /// In en, this message translates to:
  /// **'Activities'**
  String get activities;

  /// No description provided for @noActivitiesInRange.
  ///
  /// In en, this message translates to:
  /// **'No activities in this range.'**
  String get noActivitiesInRange;

  /// No description provided for @reportFilters.
  ///
  /// In en, this message translates to:
  /// **'Report filters'**
  String get reportFilters;

  /// No description provided for @reportFiltersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Limit activities, tracked time and exports to the groups you choose.'**
  String get reportFiltersSubtitle;

  /// No description provided for @filterSpaces.
  ///
  /// In en, this message translates to:
  /// **'Spaces'**
  String get filterSpaces;

  /// No description provided for @filterJobs.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get filterJobs;

  /// No description provided for @filterPeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get filterPeople;

  /// No description provided for @filterHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get filterHome;

  /// No description provided for @filterProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get filterProjects;

  /// No description provided for @filterClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get filterClearAll;

  /// No description provided for @filterApply.
  ///
  /// In en, this message translates to:
  /// **'Apply filters'**
  String get filterApply;

  /// No description provided for @statsOpen.
  ///
  /// In en, this message translates to:
  /// **'Open statistics'**
  String get statsOpen;

  /// No description provided for @statsOpenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Charts, breakdowns and report exports'**
  String get statsOpenSubtitle;

  /// No description provided for @statsInMobileTabs.
  ///
  /// In en, this message translates to:
  /// **'Show stats in the mobile bottom bar'**
  String get statsInMobileTabs;

  /// No description provided for @statsInMobileTabsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add the Stats tab to phone layouts on any device.'**
  String get statsInMobileTabsSubtitle;

  /// No description provided for @statsSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Statistics, reports and the mobile tab'**
  String get statsSectionSubtitle;

  /// No description provided for @exportReport.
  ///
  /// In en, this message translates to:
  /// **'Export report'**
  String get exportReport;

  /// No description provided for @exportSummaryReport.
  ///
  /// In en, this message translates to:
  /// **'Summary report'**
  String get exportSummaryReport;

  /// No description provided for @exportSummaryCsv.
  ///
  /// In en, this message translates to:
  /// **'Summary CSV'**
  String get exportSummaryCsv;

  /// No description provided for @exportDetailedCsv.
  ///
  /// In en, this message translates to:
  /// **'Detailed CSV'**
  String get exportDetailedCsv;

  /// No description provided for @exportDetailedReport.
  ///
  /// In en, this message translates to:
  /// **'Detailed report (PDF)'**
  String get exportDetailedReport;

  /// No description provided for @exportReportCsv.
  ///
  /// In en, this message translates to:
  /// **'Report (CSV)'**
  String get exportReportCsv;

  /// No description provided for @reportExported.
  ///
  /// In en, this message translates to:
  /// **'Report saved.'**
  String get reportExported;

  /// No description provided for @reportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export the report: {error}'**
  String reportFailed(String error);

  /// No description provided for @totalTracked.
  ///
  /// In en, this message translates to:
  /// **'Total tracked'**
  String get totalTracked;

  /// No description provided for @shiftHours.
  ///
  /// In en, this message translates to:
  /// **'Shift hours'**
  String get shiftHours;

  /// No description provided for @shiftHoursHint.
  ///
  /// In en, this message translates to:
  /// **'Scheduled shifts in this range. Not counted as tracked time.'**
  String get shiftHoursHint;

  /// No description provided for @shareOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareOfTotal;

  /// No description provided for @noTrackedTime.
  ///
  /// In en, this message translates to:
  /// **'No tracked time in this range.'**
  String get noTrackedTime;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @openLabel.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openLabel;

  /// No description provided for @deadlineLoad.
  ///
  /// In en, this message translates to:
  /// **'Deadlines'**
  String get deadlineLoad;

  /// No description provided for @settingsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search settings'**
  String get settingsSearch;

  /// No description provided for @generalSection.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get generalSection;

  /// No description provided for @noSettingsFound.
  ///
  /// In en, this message translates to:
  /// **'No setting matches that search.'**
  String get noSettingsFound;

  /// No description provided for @appearanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Theme, colour, background and text size'**
  String get appearanceSubtitle;

  /// No description provided for @preferencesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Language, dates, hours and reminders'**
  String get preferencesSubtitle;

  /// No description provided for @dataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Backups, calendars, CSV and local data'**
  String get dataSubtitle;

  /// No description provided for @onlineSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pair devices and run the local MCP endpoint'**
  String get onlineSubtitle;

  /// No description provided for @themeAero.
  ///
  /// In en, this message translates to:
  /// **'Aero'**
  String get themeAero;

  /// No description provided for @colorScheme.
  ///
  /// In en, this message translates to:
  /// **'Colour scheme'**
  String get colorScheme;

  /// No description provided for @schemeSage.
  ///
  /// In en, this message translates to:
  /// **'Sage'**
  String get schemeSage;

  /// No description provided for @schemeOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get schemeOcean;

  /// No description provided for @schemeSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get schemeSunset;

  /// No description provided for @schemeViolet.
  ///
  /// In en, this message translates to:
  /// **'Violet'**
  String get schemeViolet;

  /// No description provided for @schemeMono.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get schemeMono;

  /// No description provided for @background.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get background;

  /// No description provided for @backgroundDots.
  ///
  /// In en, this message translates to:
  /// **'Dots'**
  String get backgroundDots;

  /// No description provided for @backgroundGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get backgroundGrid;

  /// No description provided for @backgroundOled.
  ///
  /// In en, this message translates to:
  /// **'OLED black'**
  String get backgroundOled;

  /// No description provided for @backgroundPlain.
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get backgroundPlain;

  /// No description provided for @backgroundCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get backgroundCustom;

  /// No description provided for @customBackgroundColor.
  ///
  /// In en, this message translates to:
  /// **'Custom colour'**
  String get customBackgroundColor;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSize;

  /// No description provided for @textSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get textSmall;

  /// No description provided for @textDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get textDefault;

  /// No description provided for @textLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get textLarge;

  /// No description provided for @textExtraLarge.
  ///
  /// In en, this message translates to:
  /// **'Extra large'**
  String get textExtraLarge;

  /// No description provided for @navigationSide.
  ///
  /// In en, this message translates to:
  /// **'Navigation side'**
  String get navigationSide;

  /// No description provided for @navLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get navLeft;

  /// No description provided for @navRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get navRight;

  /// No description provided for @dateFormatLabel.
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get dateFormatLabel;

  /// No description provided for @dateFormatSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get dateFormatSystem;

  /// No description provided for @dateFormatDmy.
  ///
  /// In en, this message translates to:
  /// **'Day / month / year'**
  String get dateFormatDmy;

  /// No description provided for @dateFormatMdy.
  ///
  /// In en, this message translates to:
  /// **'Month / day / year'**
  String get dateFormatMdy;

  /// No description provided for @dateFormatYmd.
  ///
  /// In en, this message translates to:
  /// **'Year / month / day'**
  String get dateFormatYmd;

  /// No description provided for @performanceMode.
  ///
  /// In en, this message translates to:
  /// **'Performance mode'**
  String get performanceMode;

  /// No description provided for @performanceModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reduce blur, shadows and long animations.'**
  String get performanceModeSubtitle;

  /// No description provided for @preferencesSection.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get preferencesSection;

  /// No description provided for @dataSection.
  ///
  /// In en, this message translates to:
  /// **'Data and backup'**
  String get dataSection;

  /// No description provided for @onlineSection.
  ///
  /// In en, this message translates to:
  /// **'Online functionalities'**
  String get onlineSection;

  /// No description provided for @onlineEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable online functionalities'**
  String get onlineEnable;

  /// No description provided for @onlineEnableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Master switch for LAN sync, the local MCP endpoint and exchange-rate lookups. Off by default; the planner works without them.'**
  String get onlineEnableSubtitle;

  /// No description provided for @devicesAndSync.
  ///
  /// In en, this message translates to:
  /// **'Devices & Sync'**
  String get devicesAndSync;

  /// No description provided for @devicesAndSyncSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find devices on this network and pair them.'**
  String get devicesAndSyncSubtitle;

  /// No description provided for @mcpServer.
  ///
  /// In en, this message translates to:
  /// **'MCP Server'**
  String get mcpServer;

  /// No description provided for @mcpPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get mcpPort;

  /// No description provided for @mcpPortHint.
  ///
  /// In en, this message translates to:
  /// **'Loopback port between 1024 and 65535.'**
  String get mcpPortHint;

  /// No description provided for @applyPort.
  ///
  /// In en, this message translates to:
  /// **'Apply port'**
  String get applyPort;

  /// No description provided for @portSaved.
  ///
  /// In en, this message translates to:
  /// **'MCP endpoint now uses port {port}.'**
  String portSaved(int port);

  /// No description provided for @mcpPortUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not use port {port}. It may already be in use.'**
  String mcpPortUnavailable(int port);

  /// No description provided for @deleteAllData.
  ///
  /// In en, this message translates to:
  /// **'Delete all data'**
  String get deleteAllData;

  /// No description provided for @deleteAllDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove the plan, devices, backups links and settings from this device.'**
  String get deleteAllDataSubtitle;

  /// No description provided for @deleteAllDataQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete all local data?'**
  String get deleteAllDataQuestion;

  /// No description provided for @deleteAllDataBody.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone. Exported files are not deleted.'**
  String get deleteAllDataBody;

  /// No description provided for @dataDeleted.
  ///
  /// In en, this message translates to:
  /// **'Local data deleted.'**
  String get dataDeleted;

  /// No description provided for @dataDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete local data. Nothing was removed.'**
  String get dataDeleteFailed;

  /// No description provided for @dataDeleteIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The plan was deleted, but some media or automatic backups could not be removed. Check storage permissions and delete them from the app\'s data folder.'**
  String get dataDeleteIncomplete;

  /// No description provided for @nearbyDevices.
  ///
  /// In en, this message translates to:
  /// **'Nearby devices'**
  String get nearbyDevices;

  /// No description provided for @scanningDevices.
  ///
  /// In en, this message translates to:
  /// **'Looking for Sundial devices on this network…'**
  String get scanningDevices;

  /// No description provided for @searchingNearbyHint.
  ///
  /// In en, this message translates to:
  /// **'Keep both devices on the same network. You can also enter the address manually.'**
  String get searchingNearbyHint;

  /// No description provided for @noNearbyDevices.
  ///
  /// In en, this message translates to:
  /// **'No nearby Sundial devices found. Make sure the other device has online functionalities enabled.'**
  String get noNearbyDevices;

  /// No description provided for @pairWithDevice.
  ///
  /// In en, this message translates to:
  /// **'Pair with {name}'**
  String pairWithDevice(String name);

  /// No description provided for @pairCode.
  ///
  /// In en, this message translates to:
  /// **'Pairing code'**
  String get pairCode;

  /// No description provided for @pairCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the six-digit code shown on the other device.'**
  String get pairCodeHint;

  /// No description provided for @pairingWith.
  ///
  /// In en, this message translates to:
  /// **'Pairing with {name}'**
  String pairingWith(String name);

  /// No description provided for @sendPairingRequest.
  ///
  /// In en, this message translates to:
  /// **'Send pairing request'**
  String get sendPairingRequest;

  /// No description provided for @sendPairingRequestHint.
  ///
  /// In en, this message translates to:
  /// **'The other device shows an approval card. Approve it there with that device\'s PIN.'**
  String get sendPairingRequestHint;

  /// No description provided for @waitingForApproval.
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval on {name}…'**
  String waitingForApproval(String name);

  /// No description provided for @pairingRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Pairing request'**
  String get pairingRequestTitle;

  /// No description provided for @pairingRequestBody.
  ///
  /// In en, this message translates to:
  /// **'{name} ({username}) wants to pair with this device.'**
  String pairingRequestBody(String name, String username);

  /// No description provided for @pairingRequestCode.
  ///
  /// In en, this message translates to:
  /// **'Compare this verification code on both devices'**
  String get pairingRequestCode;

  /// No description provided for @pairingRequestCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Both devices must show the same code. Only approve if you started pairing here. The PIN is never sent.'**
  String get pairingRequestCodeHint;

  /// No description provided for @pairingRequestFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Certificate fingerprint'**
  String get pairingRequestFingerprint;

  /// No description provided for @pairingLocalFingerprint.
  ///
  /// In en, this message translates to:
  /// **'This device\'s certificate fingerprint'**
  String get pairingLocalFingerprint;

  /// No description provided for @pairingOtherFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Other device\'s certificate fingerprint'**
  String get pairingOtherFingerprint;

  /// No description provided for @pairingPlanSame.
  ///
  /// In en, this message translates to:
  /// **'Both devices use the same plan.'**
  String get pairingPlanSame;

  /// No description provided for @pairingPlanDifferent.
  ///
  /// In en, this message translates to:
  /// **'These devices have different plans. Pairing stores the link; full sync will ask which plan to keep.'**
  String get pairingPlanDifferent;

  /// No description provided for @pairingApproved.
  ///
  /// In en, this message translates to:
  /// **'Pairing approved'**
  String get pairingApproved;

  /// No description provided for @pairingApprovedHint.
  ///
  /// In en, this message translates to:
  /// **'Finish the request on {name}. It will connect on its own.'**
  String pairingApprovedHint(String name);

  /// No description provided for @pairingApprovePinHint.
  ///
  /// In en, this message translates to:
  /// **'Your PIN approves this request locally.'**
  String get pairingApprovePinHint;

  /// No description provided for @pairingRequestRejected.
  ///
  /// In en, this message translates to:
  /// **'The other device rejected the request.'**
  String get pairingRequestRejected;

  /// No description provided for @pairingRequestExpired.
  ///
  /// In en, this message translates to:
  /// **'The request expired. Make sure Sundial is open on the other device and send it again.'**
  String get pairingRequestExpired;

  /// No description provided for @pairingFailedGeneric.
  ///
  /// In en, this message translates to:
  /// **'Pairing did not finish. Try again.'**
  String get pairingFailedGeneric;

  /// No description provided for @invalidHostPort.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid address and port.'**
  String get invalidHostPort;

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @syncExplainer.
  ///
  /// In en, this message translates to:
  /// **'Sundial finds your other devices on the local network. Pairing stores a shared key once, so changing networks or IP addresses does not break the link. Changes then replicate directly over the LAN; the first pairing asks which plan should survive.'**
  String get syncExplainer;

  /// No description provided for @pairSuccess.
  ///
  /// In en, this message translates to:
  /// **'Device paired.'**
  String get pairSuccess;

  /// No description provided for @pairFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not pair: {error}'**
  String pairFailed(String error);

  /// No description provided for @timing.
  ///
  /// In en, this message translates to:
  /// **'Timing'**
  String get timing;

  /// No description provided for @timingScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get timingScheduled;

  /// No description provided for @timingClockIn.
  ///
  /// In en, this message translates to:
  /// **'Clock in'**
  String get timingClockIn;

  /// No description provided for @timingDeadline.
  ///
  /// In en, this message translates to:
  /// **'Deadline'**
  String get timingDeadline;

  /// No description provided for @timingAnytime.
  ///
  /// In en, this message translates to:
  /// **'Anytime'**
  String get timingAnytime;

  /// No description provided for @timingScheduledHint.
  ///
  /// In en, this message translates to:
  /// **'Starts and ends at a set time.'**
  String get timingScheduledHint;

  /// No description provided for @timingClockInHint.
  ///
  /// In en, this message translates to:
  /// **'Clock in when you start; clocking out pauses and keeps the tracked time.'**
  String get timingClockInHint;

  /// No description provided for @timingDeadlineHint.
  ///
  /// In en, this message translates to:
  /// **'Can happen any time until the deadline.'**
  String get timingDeadlineHint;

  /// No description provided for @timingAnytimeHint.
  ///
  /// In en, this message translates to:
  /// **'No fixed time. Complete it whenever it is done.'**
  String get timingAnytimeHint;

  /// No description provided for @context.
  ///
  /// In en, this message translates to:
  /// **'Job, home or person'**
  String get context;

  /// No description provided for @noContext.
  ///
  /// In en, this message translates to:
  /// **'No job, home or person'**
  String get noContext;

  /// No description provided for @noProject.
  ///
  /// In en, this message translates to:
  /// **'No project'**
  String get noProject;

  /// No description provided for @project.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get project;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @addCategory.
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get addCategory;

  /// No description provided for @editCategory.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get editCategory;

  /// No description provided for @categoryName.
  ///
  /// In en, this message translates to:
  /// **'Category name'**
  String get categoryName;

  /// No description provided for @noCategories.
  ///
  /// In en, this message translates to:
  /// **'No categories yet.'**
  String get noCategories;

  /// No description provided for @stickerImage.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get stickerImage;

  /// No description provided for @pickImage.
  ///
  /// In en, this message translates to:
  /// **'Pick an image'**
  String get pickImage;

  /// No description provided for @zoomHint.
  ///
  /// In en, this message translates to:
  /// **'Pinch or scroll to zoom and drag to frame the square.'**
  String get zoomHint;

  /// No description provided for @tolerance.
  ///
  /// In en, this message translates to:
  /// **'Background tolerance'**
  String get tolerance;

  /// No description provided for @outline.
  ///
  /// In en, this message translates to:
  /// **'White sticker outline'**
  String get outline;

  /// No description provided for @outlineWidth.
  ///
  /// In en, this message translates to:
  /// **'Outline width'**
  String get outlineWidth;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @useImage.
  ///
  /// In en, this message translates to:
  /// **'Use image'**
  String get useImage;

  /// No description provided for @noImage.
  ///
  /// In en, this message translates to:
  /// **'No image selected.'**
  String get noImage;

  /// No description provided for @imageError.
  ///
  /// In en, this message translates to:
  /// **'Could not load that image.'**
  String get imageError;

  /// No description provided for @choosePhotoOrIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo or use an icon'**
  String get choosePhotoOrIcon;

  /// No description provided for @mediaHint.
  ///
  /// In en, this message translates to:
  /// **'Crop the image, remove a plain background and add a white sticker outline.'**
  String get mediaHint;

  /// No description provided for @soundSection.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get soundSection;

  /// No description provided for @interactionSounds.
  ///
  /// In en, this message translates to:
  /// **'Interaction sounds'**
  String get interactionSounds;

  /// No description provided for @interactionSoundsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Short, quiet cues for taps, tabs, completions, checklists and timers. Off by default.'**
  String get interactionSoundsSubtitle;

  /// No description provided for @soundPackLabel.
  ///
  /// In en, this message translates to:
  /// **'Sound pack'**
  String get soundPackLabel;

  /// No description provided for @soundPackSoft.
  ///
  /// In en, this message translates to:
  /// **'Soft'**
  String get soundPackSoft;

  /// No description provided for @soundPackAero.
  ///
  /// In en, this message translates to:
  /// **'Aero'**
  String get soundPackAero;

  /// No description provided for @soundPackLiquid.
  ///
  /// In en, this message translates to:
  /// **'Liquid'**
  String get soundPackLiquid;

  /// No description provided for @previewSound.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get previewSound;

  /// No description provided for @soundLibrary.
  ///
  /// In en, this message translates to:
  /// **'Sound library'**
  String get soundLibrary;

  /// No description provided for @soundLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Preview every cue in the current pack.'**
  String get soundLibrarySubtitle;

  /// No description provided for @soundGroupNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get soundGroupNavigation;

  /// No description provided for @soundGroupToggles.
  ///
  /// In en, this message translates to:
  /// **'Toggles'**
  String get soundGroupToggles;

  /// No description provided for @soundGroupCompletion.
  ///
  /// In en, this message translates to:
  /// **'Completion'**
  String get soundGroupCompletion;

  /// No description provided for @soundGroupTimers.
  ///
  /// In en, this message translates to:
  /// **'Timers'**
  String get soundGroupTimers;

  /// No description provided for @soundGroupSystem.
  ///
  /// In en, this message translates to:
  /// **'Feedback'**
  String get soundGroupSystem;

  /// No description provided for @soundTap.
  ///
  /// In en, this message translates to:
  /// **'Tap'**
  String get soundTap;

  /// No description provided for @soundNavigate.
  ///
  /// In en, this message translates to:
  /// **'Tab change'**
  String get soundNavigate;

  /// No description provided for @soundOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get soundOpen;

  /// No description provided for @soundBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get soundBack;

  /// No description provided for @soundSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get soundSelect;

  /// No description provided for @soundToggleOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get soundToggleOn;

  /// No description provided for @soundToggleOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get soundToggleOff;

  /// No description provided for @soundComplete.
  ///
  /// In en, this message translates to:
  /// **'Task complete'**
  String get soundComplete;

  /// No description provided for @soundUncomplete.
  ///
  /// In en, this message translates to:
  /// **'Reopen task'**
  String get soundUncomplete;

  /// No description provided for @soundCheck.
  ///
  /// In en, this message translates to:
  /// **'Check off'**
  String get soundCheck;

  /// No description provided for @soundUncheck.
  ///
  /// In en, this message translates to:
  /// **'Uncheck'**
  String get soundUncheck;

  /// No description provided for @soundConfirm.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get soundConfirm;

  /// No description provided for @soundRemove.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get soundRemove;

  /// No description provided for @soundStart.
  ///
  /// In en, this message translates to:
  /// **'Start timer'**
  String get soundStart;

  /// No description provided for @soundPause.
  ///
  /// In en, this message translates to:
  /// **'Pause timer'**
  String get soundPause;

  /// No description provided for @soundFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish timer'**
  String get soundFinish;

  /// No description provided for @soundError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get soundError;

  /// No description provided for @alarmSounds.
  ///
  /// In en, this message translates to:
  /// **'Alarm sounds'**
  String get alarmSounds;

  /// No description provided for @alarmSoundsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used by scheduled reminders.'**
  String get alarmSoundsSubtitle;

  /// No description provided for @alarmSoundSoft.
  ///
  /// In en, this message translates to:
  /// **'Soft'**
  String get alarmSoundSoft;

  /// No description provided for @alarmSoundChime.
  ///
  /// In en, this message translates to:
  /// **'Chime'**
  String get alarmSoundChime;

  /// No description provided for @alarmSoundBright.
  ///
  /// In en, this message translates to:
  /// **'Bright'**
  String get alarmSoundBright;

  /// No description provided for @timezoneSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Zone for new timed entries. Display follows the device.'**
  String get timezoneSubtitle;

  /// No description provided for @timezoneDevice.
  ///
  /// In en, this message translates to:
  /// **'Device time zone'**
  String get timezoneDevice;

  /// No description provided for @timezoneSearch.
  ///
  /// In en, this message translates to:
  /// **'Search city or region'**
  String get timezoneSearch;

  /// No description provided for @timezoneUseDevice.
  ///
  /// In en, this message translates to:
  /// **'Use device time zone'**
  String get timezoneUseDevice;

  /// No description provided for @planningTimeZone.
  ///
  /// In en, this message translates to:
  /// **'Planning time zone'**
  String get planningTimeZone;

  /// No description provided for @repeatEnds.
  ///
  /// In en, this message translates to:
  /// **'Ends'**
  String get repeatEnds;

  /// No description provided for @repeatEndsNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get repeatEndsNever;

  /// No description provided for @repeatEndsOnDate.
  ///
  /// In en, this message translates to:
  /// **'On a date'**
  String get repeatEndsOnDate;

  /// No description provided for @repeatEndsAfter.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get repeatEndsAfter;

  /// No description provided for @repeatOccurrences.
  ///
  /// In en, this message translates to:
  /// **'{count} times'**
  String repeatOccurrences(int count);

  /// No description provided for @repeatEvery.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get repeatEvery;

  /// No description provided for @repeatUnitDays.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get repeatUnitDays;

  /// No description provided for @repeatUnitWeeks.
  ///
  /// In en, this message translates to:
  /// **'weeks'**
  String get repeatUnitWeeks;

  /// No description provided for @repeatUnitMonths.
  ///
  /// In en, this message translates to:
  /// **'months'**
  String get repeatUnitMonths;

  /// No description provided for @repeatUnitYears.
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get repeatUnitYears;

  /// No description provided for @repeatOnDays.
  ///
  /// In en, this message translates to:
  /// **'Repeat on'**
  String get repeatOnDays;

  /// No description provided for @repeatMonthlyMode.
  ///
  /// In en, this message translates to:
  /// **'Monthly pattern'**
  String get repeatMonthlyMode;

  /// No description provided for @repeatMonthlyDay.
  ///
  /// In en, this message translates to:
  /// **'Day of month'**
  String get repeatMonthlyDay;

  /// No description provided for @repeatMonthlyOrdinal.
  ///
  /// In en, this message translates to:
  /// **'Weekday position'**
  String get repeatMonthlyOrdinal;

  /// No description provided for @repeatOrdinalFirst.
  ///
  /// In en, this message translates to:
  /// **'First'**
  String get repeatOrdinalFirst;

  /// No description provided for @repeatOrdinalSecond.
  ///
  /// In en, this message translates to:
  /// **'Second'**
  String get repeatOrdinalSecond;

  /// No description provided for @repeatOrdinalThird.
  ///
  /// In en, this message translates to:
  /// **'Third'**
  String get repeatOrdinalThird;

  /// No description provided for @repeatOrdinalFourth.
  ///
  /// In en, this message translates to:
  /// **'Fourth'**
  String get repeatOrdinalFourth;

  /// No description provided for @repeatOrdinalLast.
  ///
  /// In en, this message translates to:
  /// **'Last'**
  String get repeatOrdinalLast;

  /// No description provided for @repeatEndDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get repeatEndDate;

  /// No description provided for @repeatSummaryNever.
  ///
  /// In en, this message translates to:
  /// **'Does not repeat'**
  String get repeatSummaryNever;

  /// No description provided for @clearStart.
  ///
  /// In en, this message translates to:
  /// **'Clear start'**
  String get clearStart;

  /// No description provided for @clearEnd.
  ///
  /// In en, this message translates to:
  /// **'Clear end'**
  String get clearEnd;

  /// No description provided for @clearTime.
  ///
  /// In en, this message translates to:
  /// **'Clear time'**
  String get clearTime;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @setTime.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get setTime;

  /// No description provided for @timeFieldInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a time like 9:30 or 21:30.'**
  String get timeFieldInvalid;

  /// No description provided for @noTime.
  ///
  /// In en, this message translates to:
  /// **'No time'**
  String get noTime;

  /// No description provided for @pauseTask.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseTask;

  /// No description provided for @resumeTask.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resumeTask;

  /// No description provided for @finishTask.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get finishTask;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @sessionsTracked.
  ///
  /// In en, this message translates to:
  /// **'{count} sessions'**
  String sessionsTracked(int count);

  /// No description provided for @sessionsTrackedOne.
  ///
  /// In en, this message translates to:
  /// **'1 session'**
  String get sessionsTrackedOne;

  /// No description provided for @trackedSessions.
  ///
  /// In en, this message translates to:
  /// **'Tracked sessions'**
  String get trackedSessions;

  /// No description provided for @noTrackedSessions.
  ///
  /// In en, this message translates to:
  /// **'No tracked sessions yet.'**
  String get noTrackedSessions;

  /// No description provided for @editSession.
  ///
  /// In en, this message translates to:
  /// **'Edit session'**
  String get editSession;

  /// No description provided for @deleteSession.
  ///
  /// In en, this message translates to:
  /// **'Delete session'**
  String get deleteSession;

  /// No description provided for @sessionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Session deleted.'**
  String get sessionDeleted;

  /// No description provided for @sessionRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get sessionRunning;

  /// No description provided for @sessionEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited'**
  String get sessionEdited;

  /// No description provided for @sessionEndBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'The end must be after the start.'**
  String get sessionEndBeforeStart;

  /// No description provided for @sessionStartInFuture.
  ///
  /// In en, this message translates to:
  /// **'The start cannot be in the future.'**
  String get sessionStartInFuture;

  /// No description provided for @sessionEndInFuture.
  ///
  /// In en, this message translates to:
  /// **'The end cannot be in the future.'**
  String get sessionEndInFuture;

  /// No description provided for @sessionSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The session could not be saved.'**
  String get sessionSaveFailed;

  /// No description provided for @finishDecisionTitle.
  ///
  /// In en, this message translates to:
  /// **'Complete \"{title}\"?'**
  String finishDecisionTitle(String title);

  /// No description provided for @finishDecisionBody.
  ///
  /// In en, this message translates to:
  /// **'The timer keeps running until you choose.'**
  String get finishDecisionBody;

  /// No description provided for @finishAndComplete.
  ///
  /// In en, this message translates to:
  /// **'Finish and complete'**
  String get finishAndComplete;

  /// No description provided for @finishKeepOpen.
  ///
  /// In en, this message translates to:
  /// **'Finish and leave open'**
  String get finishKeepOpen;

  /// No description provided for @finishRemember.
  ///
  /// In en, this message translates to:
  /// **'Remember my choice'**
  String get finishRemember;

  /// No description provided for @finishCompleted.
  ///
  /// In en, this message translates to:
  /// **'Finished and completed.'**
  String get finishCompleted;

  /// No description provided for @finishKeptOpen.
  ///
  /// In en, this message translates to:
  /// **'Finished. The task stays open.'**
  String get finishKeptOpen;

  /// No description provided for @doneToday.
  ///
  /// In en, this message translates to:
  /// **'Done today'**
  String get doneToday;

  /// No description provided for @completedAt.
  ///
  /// In en, this message translates to:
  /// **'Completed {date}'**
  String completedAt(String date);

  /// No description provided for @timeTrackingSection.
  ///
  /// In en, this message translates to:
  /// **'Time tracking'**
  String get timeTrackingSection;

  /// No description provided for @settingsTimerFinish.
  ///
  /// In en, this message translates to:
  /// **'Finishing a timer'**
  String get settingsTimerFinish;

  /// No description provided for @settingsTimerFinishHint.
  ///
  /// In en, this message translates to:
  /// **'Ask each time, complete the task, or leave it open.'**
  String get settingsTimerFinishHint;

  /// No description provided for @finishBehaviorAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask'**
  String get finishBehaviorAsk;

  /// No description provided for @finishBehaviorComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get finishBehaviorComplete;

  /// No description provided for @finishBehaviorKeepOpen.
  ///
  /// In en, this message translates to:
  /// **'Leave open'**
  String get finishBehaviorKeepOpen;

  /// No description provided for @settingsTimerGuard.
  ///
  /// In en, this message translates to:
  /// **'Long timer warning'**
  String get settingsTimerGuard;

  /// No description provided for @settingsTimerGuardHint.
  ///
  /// In en, this message translates to:
  /// **'Warn when a running session passes this limit. 0 turns the warning off.'**
  String get settingsTimerGuardHint;

  /// No description provided for @settingsRunawayHours.
  ///
  /// In en, this message translates to:
  /// **'Warn after {hours} h'**
  String settingsRunawayHours(int hours);

  /// No description provided for @settingsAutoPause.
  ///
  /// In en, this message translates to:
  /// **'Pause at midnight'**
  String get settingsAutoPause;

  /// No description provided for @settingsAutoPauseHint.
  ///
  /// In en, this message translates to:
  /// **'Stop running sessions at the day boundary so a forgotten timer cannot bank a whole day.'**
  String get settingsAutoPauseHint;

  /// No description provided for @runawayTimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Still working on {title}?'**
  String runawayTimerTitle(String title);

  /// No description provided for @runawayTimerBody.
  ///
  /// In en, this message translates to:
  /// **'The timer has been running for {hours} hours.'**
  String runawayTimerBody(int hours);

  /// No description provided for @recurrenceUntil.
  ///
  /// In en, this message translates to:
  /// **'until {date}'**
  String recurrenceUntil(Object date);

  /// No description provided for @homeInventoryEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Start from the household catalog or add something custom.'**
  String get homeInventoryEmptyBody;

  /// No description provided for @addInventoryItem.
  ///
  /// In en, this message translates to:
  /// **'Add to inventory'**
  String get addInventoryItem;

  /// No description provided for @browseHouseholdCatalog.
  ///
  /// In en, this message translates to:
  /// **'Browse the household catalog'**
  String get browseHouseholdCatalog;

  /// No description provided for @householdCatalog.
  ///
  /// In en, this message translates to:
  /// **'Household catalog'**
  String get householdCatalog;

  /// No description provided for @catalogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Common household items with sensible defaults.'**
  String get catalogSubtitle;

  /// No description provided for @catalogSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search olive oil, toilet paper, coffee…'**
  String get catalogSearchHint;

  /// No description provided for @catalogNoResults.
  ///
  /// In en, this message translates to:
  /// **'No catalog items match.'**
  String get catalogNoResults;

  /// No description provided for @catalogInInventory.
  ///
  /// In en, this message translates to:
  /// **'In inventory'**
  String get catalogInInventory;

  /// No description provided for @catalogAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get catalogAddItem;

  /// No description provided for @createCustomItem.
  ///
  /// In en, this message translates to:
  /// **'Create a custom item'**
  String get createCustomItem;

  /// No description provided for @createCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Something that is not in the catalog.'**
  String get createCustomHint;

  /// No description provided for @inventorySearch.
  ///
  /// In en, this message translates to:
  /// **'Search inventory'**
  String get inventorySearch;

  /// No description provided for @inventoryFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get inventoryFilterAll;

  /// No description provided for @inventoryFilterLow.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get inventoryFilterLow;

  /// No description provided for @inventoryFilterExpiring.
  ///
  /// In en, this message translates to:
  /// **'Expiring'**
  String get inventoryFilterExpiring;

  /// No description provided for @inventoryNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No items match these filters.'**
  String get inventoryNoMatches;

  /// No description provided for @uncategorized.
  ///
  /// In en, this message translates to:
  /// **'Uncategorized'**
  String get uncategorized;

  /// No description provided for @productsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} products'**
  String productsCount(int count);

  /// No description provided for @productsCountOne.
  ///
  /// In en, this message translates to:
  /// **'1 product'**
  String get productsCountOne;

  /// No description provided for @showMoreCount.
  ///
  /// In en, this message translates to:
  /// **'Show {count} more'**
  String showMoreCount(int count);

  /// No description provided for @variantsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sizes'**
  String variantsCount(int count);

  /// No description provided for @variantsCountOne.
  ///
  /// In en, this message translates to:
  /// **'1 size'**
  String get variantsCountOne;

  /// No description provided for @lowStockItems.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get lowStockItems;

  /// No description provided for @expiringItems.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon'**
  String get expiringItems;

  /// No description provided for @expiredItems.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get expiredItems;

  /// No description provided for @expiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String expiresOn(String date);

  /// No description provided for @expiresAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Expires at'**
  String get expiresAtLabel;

  /// No description provided for @noExpiry.
  ///
  /// In en, this message translates to:
  /// **'No expiry date'**
  String get noExpiry;

  /// No description provided for @expiresToday.
  ///
  /// In en, this message translates to:
  /// **'Expires today'**
  String get expiresToday;

  /// No description provided for @expiredOn.
  ///
  /// In en, this message translates to:
  /// **'Expired {date}'**
  String expiredOn(String date);

  /// No description provided for @minimumStock.
  ///
  /// In en, this message translates to:
  /// **'Minimum stock'**
  String get minimumStock;

  /// No description provided for @minStockValue.
  ///
  /// In en, this message translates to:
  /// **'Min {quantity}'**
  String minStockValue(String quantity);

  /// No description provided for @packSize.
  ///
  /// In en, this message translates to:
  /// **'Size / pack'**
  String get packSize;

  /// No description provided for @packSizeHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 5 gal bottle, 1 kg bag'**
  String get packSizeHint;

  /// No description provided for @packSizeRequired.
  ///
  /// In en, this message translates to:
  /// **'Give this size a pack description, for example 5 gal or 1 kg.'**
  String get packSizeRequired;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @locations.
  ///
  /// In en, this message translates to:
  /// **'Locations'**
  String get locations;

  /// No description provided for @addAnotherSize.
  ///
  /// In en, this message translates to:
  /// **'Add another size'**
  String get addAnotherSize;

  /// No description provided for @editProduct.
  ///
  /// In en, this message translates to:
  /// **'Edit product'**
  String get editProduct;

  /// No description provided for @variantEditHint.
  ///
  /// In en, this message translates to:
  /// **'Changes here apply to this size only. Open the product to rename every size.'**
  String get variantEditHint;

  /// No description provided for @archiveProductQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove this product?'**
  String get archiveProductQuestion;

  /// No description provided for @archiveProductBody.
  ///
  /// In en, this message translates to:
  /// **'Every size of this product leaves the inventory but stays in backups.'**
  String get archiveProductBody;

  /// No description provided for @archiveVariantQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove this size?'**
  String get archiveVariantQuestion;

  /// No description provided for @archiveVariantBody.
  ///
  /// In en, this message translates to:
  /// **'This size leaves the inventory. Other sizes stay.'**
  String get archiveVariantBody;

  /// No description provided for @inventorySetup.
  ///
  /// In en, this message translates to:
  /// **'Inventory setup'**
  String get inventorySetup;

  /// No description provided for @inventorySetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Categories, locations and units'**
  String get inventorySetupSubtitle;

  /// No description provided for @manageInventorySetup.
  ///
  /// In en, this message translates to:
  /// **'Manage categories, locations and units'**
  String get manageInventorySetup;

  /// No description provided for @manageCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get manageCategories;

  /// No description provided for @manageLocations.
  ///
  /// In en, this message translates to:
  /// **'Locations'**
  String get manageLocations;

  /// No description provided for @manageUnits.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get manageUnits;

  /// No description provided for @newCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get newCategory;

  /// No description provided for @newLocation.
  ///
  /// In en, this message translates to:
  /// **'New location'**
  String get newLocation;

  /// No description provided for @editLocation.
  ///
  /// In en, this message translates to:
  /// **'Edit location'**
  String get editLocation;

  /// No description provided for @newUnit.
  ///
  /// In en, this message translates to:
  /// **'New unit'**
  String get newUnit;

  /// No description provided for @editUnit.
  ///
  /// In en, this message translates to:
  /// **'Edit unit'**
  String get editUnit;

  /// No description provided for @noLocations.
  ///
  /// In en, this message translates to:
  /// **'No locations yet.'**
  String get noLocations;

  /// No description provided for @noUnits.
  ///
  /// In en, this message translates to:
  /// **'No units yet.'**
  String get noUnits;

  /// No description provided for @duplicateName.
  ///
  /// In en, this message translates to:
  /// **'That name is already in use.'**
  String get duplicateName;

  /// No description provided for @categoryManagerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Give each kind of household item a color and icon.'**
  String get categoryManagerSubtitle;

  /// No description provided for @locationManagerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where things live in and around the house.'**
  String get locationManagerSubtitle;

  /// No description provided for @unitManagerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How you count, weigh or measure stock.'**
  String get unitManagerSubtitle;

  /// No description provided for @categoryNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Category name'**
  String get categoryNameLabel;

  /// No description provided for @locationName.
  ///
  /// In en, this message translates to:
  /// **'Location name'**
  String get locationName;

  /// No description provided for @unitName.
  ///
  /// In en, this message translates to:
  /// **'Unit name'**
  String get unitName;

  /// No description provided for @unitSymbol.
  ///
  /// In en, this message translates to:
  /// **'Short form'**
  String get unitSymbol;

  /// No description provided for @unitKind.
  ///
  /// In en, this message translates to:
  /// **'Unit type'**
  String get unitKind;

  /// No description provided for @unitKindCount.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get unitKindCount;

  /// No description provided for @unitKindWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get unitKindWeight;

  /// No description provided for @unitKindVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get unitKindVolume;

  /// No description provided for @unitKindLength.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get unitKindLength;

  /// No description provided for @unitKindOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get unitKindOther;

  /// No description provided for @deleteCategoryQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this category?'**
  String get deleteCategoryQuestion;

  /// No description provided for @deleteCategoryBody.
  ///
  /// In en, this message translates to:
  /// **'Items keep their text category until you edit them.'**
  String get deleteCategoryBody;

  /// No description provided for @deleteLocationQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this location?'**
  String get deleteLocationQuestion;

  /// No description provided for @deleteLocationBody.
  ///
  /// In en, this message translates to:
  /// **'It is removed from every item that uses it.'**
  String get deleteLocationBody;

  /// No description provided for @deleteUnitQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this unit?'**
  String get deleteUnitQuestion;

  /// No description provided for @deleteUnitBody.
  ///
  /// In en, this message translates to:
  /// **'Items keep the unit text until you edit them.'**
  String get deleteUnitBody;

  /// No description provided for @inStockCount.
  ///
  /// In en, this message translates to:
  /// **'{count} in stock'**
  String inStockCount(String count);

  /// No description provided for @shoppingListEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add an item or let the inventory suggest what is running low.'**
  String get shoppingListEmptyBody;

  /// No description provided for @couldNotLoadHome.
  ///
  /// In en, this message translates to:
  /// **'Could not load household data: {error}'**
  String couldNotLoadHome(Object error);

  /// No description provided for @stockSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Stock suggestions'**
  String get stockSuggestions;

  /// No description provided for @stockSuggestionsBody.
  ///
  /// In en, this message translates to:
  /// **'From your inventory, ready to add.'**
  String get stockSuggestionsBody;

  /// No description provided for @addAllSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Add all'**
  String get addAllSuggestions;

  /// No description provided for @suggestionLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock · buy {quantity}'**
  String suggestionLowStock(String quantity);

  /// No description provided for @suggestionOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get suggestionOutOfStock;

  /// No description provided for @suggestionExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired · replace'**
  String get suggestionExpired;

  /// No description provided for @suggestionAlreadyListed.
  ///
  /// In en, this message translates to:
  /// **'On the list'**
  String get suggestionAlreadyListed;

  /// No description provided for @addSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addSuggestion;

  /// No description provided for @shoppingSearch.
  ///
  /// In en, this message translates to:
  /// **'Search the list'**
  String get shoppingSearch;

  /// No description provided for @shoppingOneOff.
  ///
  /// In en, this message translates to:
  /// **'One-off item'**
  String get shoppingOneOff;

  /// No description provided for @shoppingOneOffHint.
  ///
  /// In en, this message translates to:
  /// **'Something you do not keep in inventory.'**
  String get shoppingOneOffHint;

  /// No description provided for @shoppingAddHint.
  ///
  /// In en, this message translates to:
  /// **'What do you need to buy?'**
  String get shoppingAddHint;

  /// No description provided for @linkedInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get linkedInventory;

  /// No description provided for @linkedTo.
  ///
  /// In en, this message translates to:
  /// **'Linked to {name}'**
  String linkedTo(String name);

  /// No description provided for @restocksInventory.
  ///
  /// In en, this message translates to:
  /// **'Restocks inventory'**
  String get restocksInventory;

  /// No description provided for @addedToInventory.
  ///
  /// In en, this message translates to:
  /// **'Added {quantity} to {name}.'**
  String addedToInventory(String quantity, String name);

  /// No description provided for @shoppingItemCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get shoppingItemCategory;

  /// No description provided for @shoppingItemQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get shoppingItemQuantity;

  /// No description provided for @shoppingItemUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get shoppingItemUnit;

  /// No description provided for @shoppingItemPack.
  ///
  /// In en, this message translates to:
  /// **'Size / pack'**
  String get shoppingItemPack;

  /// No description provided for @shoppingItemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String shoppingItemsCount(int count);

  /// No description provided for @shoppingItemsCountOne.
  ///
  /// In en, this message translates to:
  /// **'1 item'**
  String get shoppingItemsCountOne;

  /// No description provided for @noShoppingSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs restocking.'**
  String get noShoppingSuggestions;

  /// No description provided for @markBought.
  ///
  /// In en, this message translates to:
  /// **'Mark bought'**
  String get markBought;

  /// No description provided for @markNotBought.
  ///
  /// In en, this message translates to:
  /// **'Mark not bought'**
  String get markNotBought;

  /// No description provided for @gadgetsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No gadgets yet.'**
  String get gadgetsEmpty;

  /// No description provided for @gadgetsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Track the AC, water tank, boiler, car and anything else that needs service.'**
  String get gadgetsEmptyBody;

  /// No description provided for @gadgetAll.
  ///
  /// In en, this message translates to:
  /// **'All gadgets'**
  String get gadgetAll;

  /// No description provided for @gadgetEveryDays.
  ///
  /// In en, this message translates to:
  /// **'Every {count} days'**
  String gadgetEveryDays(int count);

  /// No description provided for @gadgetDueToday.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get gadgetDueToday;

  /// No description provided for @gadgetDueIn.
  ///
  /// In en, this message translates to:
  /// **'Due in {count} days'**
  String gadgetDueIn(int count);

  /// No description provided for @gadgetOverdueBy.
  ///
  /// In en, this message translates to:
  /// **'Overdue by {count} days'**
  String gadgetOverdueBy(int count);

  /// No description provided for @gadgetNoTime.
  ///
  /// In en, this message translates to:
  /// **'All day'**
  String get gadgetNoTime;

  /// No description provided for @gadgetTimeRange.
  ///
  /// In en, this message translates to:
  /// **'{start}–{end}'**
  String gadgetTimeRange(String start, String end);

  /// No description provided for @logService.
  ///
  /// In en, this message translates to:
  /// **'Log service'**
  String get logService;

  /// No description provided for @logServiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Log service'**
  String get logServiceTitle;

  /// No description provided for @serviceDate.
  ///
  /// In en, this message translates to:
  /// **'Service date'**
  String get serviceDate;

  /// No description provided for @serviceNote.
  ///
  /// In en, this message translates to:
  /// **'What was done?'**
  String get serviceNote;

  /// No description provided for @serviceNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Optional notes for the history'**
  String get serviceNoteHint;

  /// No description provided for @serviceLogged.
  ///
  /// In en, this message translates to:
  /// **'Service logged. Next due {date}.'**
  String serviceLogged(String date);

  /// No description provided for @couldNotLogService.
  ///
  /// In en, this message translates to:
  /// **'Could not log the service. Check the gadget and try again.'**
  String get couldNotLogService;

  /// No description provided for @couldNotReschedule.
  ///
  /// In en, this message translates to:
  /// **'Could not reschedule. The gadget may have changed.'**
  String get couldNotReschedule;

  /// No description provided for @serviceHistory.
  ///
  /// In en, this message translates to:
  /// **'Service history'**
  String get serviceHistory;

  /// No description provided for @serviceHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No services logged yet.'**
  String get serviceHistoryEmpty;

  /// No description provided for @serviceHistoryNext.
  ///
  /// In en, this message translates to:
  /// **'Next due {date}'**
  String serviceHistoryNext(String date);

  /// No description provided for @reschedule.
  ///
  /// In en, this message translates to:
  /// **'Reschedule'**
  String get reschedule;

  /// No description provided for @rescheduleMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Reschedule maintenance'**
  String get rescheduleMaintenance;

  /// No description provided for @rescheduleBody.
  ///
  /// In en, this message translates to:
  /// **'Move the next due date without logging a service.'**
  String get rescheduleBody;

  /// No description provided for @newDueDate.
  ///
  /// In en, this message translates to:
  /// **'New due date'**
  String get newDueDate;

  /// No description provided for @rescheduled.
  ///
  /// In en, this message translates to:
  /// **'Next due {date}.'**
  String rescheduled(String date);

  /// No description provided for @addCalendarEvent.
  ///
  /// In en, this message translates to:
  /// **'Add to calendar'**
  String get addCalendarEvent;

  /// No description provided for @addCalendarEventBody.
  ///
  /// In en, this message translates to:
  /// **'Record the service as a completed event with a time block.'**
  String get addCalendarEventBody;

  /// No description provided for @serviceAt.
  ///
  /// In en, this message translates to:
  /// **'Service time'**
  String get serviceAt;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @durationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String durationMinutes(int count);

  /// No description provided for @durationHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h'**
  String durationHours(int count);

  /// No description provided for @durationCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get durationCustom;

  /// No description provided for @durationMinutesLabel.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get durationMinutesLabel;

  /// No description provided for @blockCalendar.
  ///
  /// In en, this message translates to:
  /// **'Show on the calendar'**
  String get blockCalendar;

  /// No description provided for @blockCalendarBody.
  ///
  /// In en, this message translates to:
  /// **'Reserve a time block on the due date.'**
  String get blockCalendarBody;

  /// No description provided for @serviceEventTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} service'**
  String serviceEventTitle(String name);

  /// No description provided for @developerSection.
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get developerSection;

  /// No description provided for @developerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic tools and local logs'**
  String get developerSubtitle;

  /// No description provided for @developerOptions.
  ///
  /// In en, this message translates to:
  /// **'Enable developer options'**
  String get developerOptions;

  /// No description provided for @developerOptionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show diagnostic tools such as the sync log.'**
  String get developerOptionsSubtitle;

  /// No description provided for @syncDebugLog.
  ///
  /// In en, this message translates to:
  /// **'Sync debug log'**
  String get syncDebugLog;

  /// No description provided for @syncDebugLogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Inspect field-level HLC changes, versions and peer cursors.'**
  String get syncDebugLogSubtitle;

  /// No description provided for @syncDebugTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync debug'**
  String get syncDebugTitle;

  /// No description provided for @syncDebugSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local HLC merge bookkeeping on this device.'**
  String get syncDebugSubtitle;

  /// No description provided for @syncDebugExplainer.
  ///
  /// In en, this message translates to:
  /// **'Each local edit appends a change with the HLC of every changed field group. Remote applies update the field versions but never append here.'**
  String get syncDebugExplainer;

  /// No description provided for @syncDebugLocalState.
  ///
  /// In en, this message translates to:
  /// **'Local sync state'**
  String get syncDebugLocalState;

  /// No description provided for @syncDebugChanges.
  ///
  /// In en, this message translates to:
  /// **'Changes'**
  String get syncDebugChanges;

  /// No description provided for @syncDebugFields.
  ///
  /// In en, this message translates to:
  /// **'Fields'**
  String get syncDebugFields;

  /// No description provided for @syncDebugFieldVersions.
  ///
  /// In en, this message translates to:
  /// **'Field versions'**
  String get syncDebugFieldVersions;

  /// No description provided for @syncDebugTombstones.
  ///
  /// In en, this message translates to:
  /// **'Tombstones'**
  String get syncDebugTombstones;

  /// No description provided for @syncDebugPeers.
  ///
  /// In en, this message translates to:
  /// **'Peers'**
  String get syncDebugPeers;

  /// No description provided for @syncDebugRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh log'**
  String get syncDebugRefresh;

  /// No description provided for @syncDebugCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy log'**
  String get syncDebugCopy;

  /// No description provided for @syncDebugCopied.
  ///
  /// In en, this message translates to:
  /// **'Sync log copied.'**
  String get syncDebugCopied;

  /// No description provided for @syncDebugCopyChange.
  ///
  /// In en, this message translates to:
  /// **'Copy change'**
  String get syncDebugCopyChange;

  /// No description provided for @syncDebugCopiedChange.
  ///
  /// In en, this message translates to:
  /// **'Change copied.'**
  String get syncDebugCopiedChange;

  /// No description provided for @syncDebugFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter entity, row, field or value'**
  String get syncDebugFilter;

  /// No description provided for @syncDebugShowing.
  ///
  /// In en, this message translates to:
  /// **'Showing {shown} of {total}'**
  String syncDebugShowing(int shown, int total);

  /// No description provided for @syncDebugNoChanges.
  ///
  /// In en, this message translates to:
  /// **'No local changes yet.'**
  String get syncDebugNoChanges;

  /// No description provided for @syncDebugNoFields.
  ///
  /// In en, this message translates to:
  /// **'No field versions yet.'**
  String get syncDebugNoFields;

  /// No description provided for @syncDebugNoTombstones.
  ///
  /// In en, this message translates to:
  /// **'No tombstones.'**
  String get syncDebugNoTombstones;

  /// No description provided for @syncDebugNoPeers.
  ///
  /// In en, this message translates to:
  /// **'No peer cursors yet.'**
  String get syncDebugNoPeers;

  /// No description provided for @syncDebugNoMatches.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches that filter.'**
  String get syncDebugNoMatches;

  /// No description provided for @syncDebugNode.
  ///
  /// In en, this message translates to:
  /// **'Node'**
  String get syncDebugNode;

  /// No description provided for @syncDebugDataset.
  ///
  /// In en, this message translates to:
  /// **'Dataset'**
  String get syncDebugDataset;

  /// No description provided for @syncDebugEpoch.
  ///
  /// In en, this message translates to:
  /// **'Epoch'**
  String get syncDebugEpoch;

  /// No description provided for @syncDebugClock.
  ///
  /// In en, this message translates to:
  /// **'HLC clock'**
  String get syncDebugClock;

  /// No description provided for @syncDebugUpsert.
  ///
  /// In en, this message translates to:
  /// **'Upsert'**
  String get syncDebugUpsert;

  /// No description provided for @syncDebugDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get syncDebugDelete;

  /// No description provided for @syncDebugFieldsChanged.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 field} other{{count} fields}}'**
  String syncDebugFieldsChanged(int count);

  /// No description provided for @syncDebugTombstone.
  ///
  /// In en, this message translates to:
  /// **'Tombstone'**
  String get syncDebugTombstone;

  /// No description provided for @syncDebugRowPayload.
  ///
  /// In en, this message translates to:
  /// **'Row payload'**
  String get syncDebugRowPayload;

  /// No description provided for @syncDebugCursor.
  ///
  /// In en, this message translates to:
  /// **'Cursor'**
  String get syncDebugCursor;

  /// No description provided for @syncDebugLastSynced.
  ///
  /// In en, this message translates to:
  /// **'Last synced'**
  String get syncDebugLastSynced;

  /// No description provided for @syncDebugPeerError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get syncDebugPeerError;

  /// No description provided for @syncDebugUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get syncDebugUpdated;

  /// No description provided for @saveSettings.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveSettings;

  /// No description provided for @journalTab.
  ///
  /// In en, this message translates to:
  /// **'Journal'**
  String get journalTab;

  /// No description provided for @journalHeadline.
  ///
  /// In en, this message translates to:
  /// **'Memories'**
  String get journalHeadline;

  /// No description provided for @journalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Small things worth remembering.'**
  String get journalSubtitle;

  /// No description provided for @journalTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get journalTimeline;

  /// No description provided for @journalInsights.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get journalInsights;

  /// No description provided for @journalQuickHint.
  ///
  /// In en, this message translates to:
  /// **'What happened today?'**
  String get journalQuickHint;

  /// No description provided for @journalQuickAdd.
  ///
  /// In en, this message translates to:
  /// **'Save memory'**
  String get journalQuickAdd;

  /// No description provided for @journalAddMemory.
  ///
  /// In en, this message translates to:
  /// **'Add a memory'**
  String get journalAddMemory;

  /// No description provided for @journalEditMemory.
  ///
  /// In en, this message translates to:
  /// **'Edit memory'**
  String get journalEditMemory;

  /// No description provided for @journalEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No memories yet.'**
  String get journalEmptyTitle;

  /// No description provided for @journalEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Write down something small. Future you will be glad you did.'**
  String get journalEmptyBody;

  /// No description provided for @journalOnThisDay.
  ///
  /// In en, this message translates to:
  /// **'On this day'**
  String get journalOnThisDay;

  /// No description provided for @journalRandomMemory.
  ///
  /// In en, this message translates to:
  /// **'Surprise me'**
  String get journalRandomMemory;

  /// No description provided for @journalRandomEmpty.
  ///
  /// In en, this message translates to:
  /// **'Write a memory first and this will pick one for you.'**
  String get journalRandomEmpty;

  /// No description provided for @journalSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search memories'**
  String get journalSearchHint;

  /// No description provided for @journalDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get journalDate;

  /// No description provided for @journalTodayQuick.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get journalTodayQuick;

  /// No description provided for @journalYesterdayQuick.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get journalYesterdayQuick;

  /// No description provided for @journalMemoryTitle.
  ///
  /// In en, this message translates to:
  /// **'What happened?'**
  String get journalMemoryTitle;

  /// No description provided for @journalTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Write what happened first.'**
  String get journalTitleRequired;

  /// No description provided for @journalTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get journalTags;

  /// No description provided for @journalPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get journalPhotos;

  /// No description provided for @journalAddPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get journalAddPhoto;

  /// No description provided for @journalRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get journalRemovePhoto;

  /// No description provided for @journalPhotoError.
  ///
  /// In en, this message translates to:
  /// **'Could not attach that image.'**
  String get journalPhotoError;

  /// No description provided for @journalDeleteQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this memory?'**
  String get journalDeleteQuestion;

  /// No description provided for @journalDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'It will disappear from your journal.'**
  String get journalDeleteBody;

  /// No description provided for @journalMemorySaved.
  ///
  /// In en, this message translates to:
  /// **'Memory saved.'**
  String get journalMemorySaved;

  /// No description provided for @journalMemoryDeleted.
  ///
  /// In en, this message translates to:
  /// **'Memory deleted.'**
  String get journalMemoryDeleted;

  /// No description provided for @journalCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load memories: {error}'**
  String journalCouldNotLoad(String error);

  /// No description provided for @journalCouldNotSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save the memory: {error}'**
  String journalCouldNotSave(String error);

  /// No description provided for @journalCouldNotDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the memory: {error}'**
  String journalCouldNotDelete(String error);

  /// No description provided for @journalMemoriesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 memory} other{{count} memories}}'**
  String journalMemoriesCount(int count);

  /// No description provided for @journalStatsEntries.
  ///
  /// In en, this message translates to:
  /// **'Memories'**
  String get journalStatsEntries;

  /// No description provided for @journalStatsActiveDays.
  ///
  /// In en, this message translates to:
  /// **'Active days'**
  String get journalStatsActiveDays;

  /// No description provided for @journalStatsTopTags.
  ///
  /// In en, this message translates to:
  /// **'Most logged'**
  String get journalStatsTopTags;

  /// No description provided for @journalStatsWeekdays.
  ///
  /// In en, this message translates to:
  /// **'By weekday'**
  String get journalStatsWeekdays;

  /// No description provided for @journalStatsMonths.
  ///
  /// In en, this message translates to:
  /// **'By month'**
  String get journalStatsMonths;

  /// No description provided for @journalStatsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add a few memories to see patterns here.'**
  String get journalStatsEmpty;

  /// No description provided for @journalStatsThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get journalStatsThisMonth;

  /// No description provided for @journalStatsThisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get journalStatsThisYear;

  /// No description provided for @journalStatsAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get journalStatsAllTime;

  /// No description provided for @journalStatsNoTags.
  ///
  /// In en, this message translates to:
  /// **'Tag memories to see topics here.'**
  String get journalStatsNoTags;

  /// No description provided for @journalSearchResults.
  ///
  /// In en, this message translates to:
  /// **'Memories'**
  String get journalSearchResults;

  /// No description provided for @journalFilterTags.
  ///
  /// In en, this message translates to:
  /// **'Filter by memory tag'**
  String get journalFilterTags;

  /// No description provided for @journalMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'Write more'**
  String get journalMoreOptions;

  /// No description provided for @journalNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No memories match these filters.'**
  String get journalNoMatches;

  /// No description provided for @financeTab.
  ///
  /// In en, this message translates to:
  /// **'Finance'**
  String get financeTab;

  /// No description provided for @financeAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get financeAccounts;

  /// No description provided for @financeAccountsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 account} other{{count} accounts}}'**
  String financeAccountsCount(int count);

  /// No description provided for @financeEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No accounts yet.'**
  String get financeEmptyTitle;

  /// No description provided for @financeEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Add a bank account, cash pot or card to start tracking your money.'**
  String get financeEmptyMessage;

  /// No description provided for @financeAddAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get financeAddAccount;

  /// No description provided for @financeEditAccount.
  ///
  /// In en, this message translates to:
  /// **'Edit account'**
  String get financeEditAccount;

  /// No description provided for @financeNewAccount.
  ///
  /// In en, this message translates to:
  /// **'New account'**
  String get financeNewAccount;

  /// No description provided for @financeAccountName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get financeAccountName;

  /// No description provided for @financeNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Give the account a name.'**
  String get financeNameRequired;

  /// No description provided for @financeKind.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get financeKind;

  /// No description provided for @financeKindBank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get financeKindBank;

  /// No description provided for @financeKindCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get financeKindCash;

  /// No description provided for @financeKindSavings.
  ///
  /// In en, this message translates to:
  /// **'Savings'**
  String get financeKindSavings;

  /// No description provided for @financeKindCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get financeKindCard;

  /// No description provided for @financeKindOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get financeKindOther;

  /// No description provided for @financeCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get financeCurrency;

  /// No description provided for @financeCurrencySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search currencies'**
  String get financeCurrencySearchHint;

  /// No description provided for @financeCurrencyManual.
  ///
  /// In en, this message translates to:
  /// **'Or type a 3-letter code'**
  String get financeCurrencyManual;

  /// No description provided for @financeCurrencyManualInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use three letters, like USD.'**
  String get financeCurrencyManualInvalid;

  /// No description provided for @financeCurrencyUse.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get financeCurrencyUse;

  /// No description provided for @financeCurrencyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No currency matches that search.'**
  String get financeCurrencyEmpty;

  /// No description provided for @financeOpeningBalance.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get financeOpeningBalance;

  /// No description provided for @financeOpeningDate.
  ///
  /// In en, this message translates to:
  /// **'As of'**
  String get financeOpeningDate;

  /// No description provided for @financeInstitution.
  ///
  /// In en, this message translates to:
  /// **'Institution (optional)'**
  String get financeInstitution;

  /// No description provided for @financeNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get financeNotes;

  /// No description provided for @financeAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount.'**
  String get financeAmountInvalid;

  /// No description provided for @financeAmountPositive.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount greater than zero.'**
  String get financeAmountPositive;

  /// No description provided for @financeSaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Save account'**
  String get financeSaveAccount;

  /// No description provided for @financeCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get financeCreateAccount;

  /// No description provided for @financeSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get financeSaveChanges;

  /// No description provided for @financeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get financeCancel;

  /// No description provided for @financeDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get financeDelete;

  /// No description provided for @financeDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get financeDeleteAccount;

  /// No description provided for @financeArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get financeArchive;

  /// No description provided for @financeUnarchive.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get financeUnarchive;

  /// No description provided for @financeDeleteAccountQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String financeDeleteAccountQuestion(String name);

  /// No description provided for @financeDeleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'The account will disappear from Finance.'**
  String get financeDeleteAccountBody;

  /// No description provided for @financeAccountMeta.
  ///
  /// In en, this message translates to:
  /// **'{kind} · {currency}'**
  String financeAccountMeta(String kind, String currency);

  /// No description provided for @financeAccountMetaOwed.
  ///
  /// In en, this message translates to:
  /// **'{kind} · {currency} · owed'**
  String financeAccountMetaOwed(String kind, String currency);

  /// No description provided for @financeOwed.
  ///
  /// In en, this message translates to:
  /// **'owed'**
  String get financeOwed;

  /// No description provided for @financeTotal.
  ///
  /// In en, this message translates to:
  /// **'Total · {currency}'**
  String financeTotal(String currency);

  /// No description provided for @financeBalanceAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get financeBalanceAvailable;

  /// No description provided for @financeBalanceOwed.
  ///
  /// In en, this message translates to:
  /// **'Owed'**
  String get financeBalanceOwed;

  /// No description provided for @financeMovements.
  ///
  /// In en, this message translates to:
  /// **'Movements'**
  String get financeMovements;

  /// No description provided for @financeAddTransaction.
  ///
  /// In en, this message translates to:
  /// **'Add transaction'**
  String get financeAddTransaction;

  /// No description provided for @financeSaveTransaction.
  ///
  /// In en, this message translates to:
  /// **'Save transaction'**
  String get financeSaveTransaction;

  /// No description provided for @financeNoTransactions.
  ///
  /// In en, this message translates to:
  /// **'No movements yet.'**
  String get financeNoTransactions;

  /// No description provided for @financeNoTransactionsHint.
  ///
  /// In en, this message translates to:
  /// **'Add the first one and it will show up here.'**
  String get financeNoTransactionsHint;

  /// No description provided for @financeDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get financeDirection;

  /// No description provided for @financeDirectionExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get financeDirectionExpense;

  /// No description provided for @financeDirectionIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get financeDirectionIncome;

  /// No description provided for @financeDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get financeDate;

  /// No description provided for @financeAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get financeAmount;

  /// No description provided for @financePayee.
  ///
  /// In en, this message translates to:
  /// **'Payee (optional)'**
  String get financePayee;

  /// No description provided for @financeCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get financeCategory;

  /// No description provided for @financeCategoryNone.
  ///
  /// In en, this message translates to:
  /// **'No category'**
  String get financeCategoryNone;

  /// No description provided for @financeTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get financeTransfer;

  /// No description provided for @financeMovement.
  ///
  /// In en, this message translates to:
  /// **'Movement'**
  String get financeMovement;

  /// No description provided for @financeAccountNotFound.
  ///
  /// In en, this message translates to:
  /// **'Account not found.'**
  String get financeAccountNotFound;

  /// No description provided for @financeCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load accounts: {error}'**
  String financeCouldNotLoad(String error);

  /// No description provided for @financeCouldNotSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save: {error}'**
  String financeCouldNotSave(String error);

  /// No description provided for @financeCouldNotDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete: {error}'**
  String financeCouldNotDelete(String error);

  /// No description provided for @financeDeleteTransactionQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this movement?'**
  String get financeDeleteTransactionQuestion;

  /// No description provided for @financeDeleteTransactionBody.
  ///
  /// In en, this message translates to:
  /// **'The balance will update without it.'**
  String get financeDeleteTransactionBody;

  /// No description provided for @financeDeleteMovement.
  ///
  /// In en, this message translates to:
  /// **'Delete movement'**
  String get financeDeleteMovement;

  /// No description provided for @financeMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get financeMoreActions;

  /// No description provided for @financeMovementMeta.
  ///
  /// In en, this message translates to:
  /// **'{date} · {category}'**
  String financeMovementMeta(String date, String category);

  /// No description provided for @financeRecurringTitle.
  ///
  /// In en, this message translates to:
  /// **'Recurring'**
  String get financeRecurringTitle;

  /// No description provided for @financeRecurringCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 template} other{{count} templates}}'**
  String financeRecurringCount(int count);

  /// No description provided for @financeRecurringAdd.
  ///
  /// In en, this message translates to:
  /// **'Add recurring payment'**
  String get financeRecurringAdd;

  /// No description provided for @financeRecurringNew.
  ///
  /// In en, this message translates to:
  /// **'New recurring payment'**
  String get financeRecurringNew;

  /// No description provided for @financeRecurringEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit recurring payment'**
  String get financeRecurringEdit;

  /// No description provided for @financeRecurringEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No recurring payments yet.'**
  String get financeRecurringEmptyTitle;

  /// No description provided for @financeRecurringEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Add a bill or income and Sundial will keep its window in view.'**
  String get financeRecurringEmptyMessage;

  /// No description provided for @financeRecurringName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get financeRecurringName;

  /// No description provided for @financeRecurringNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Give the template a name.'**
  String get financeRecurringNameRequired;

  /// No description provided for @financeAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get financeAccount;

  /// No description provided for @financeAccountRequired.
  ///
  /// In en, this message translates to:
  /// **'Pick an account.'**
  String get financeAccountRequired;

  /// No description provided for @financeRecurringNoAccounts.
  ///
  /// In en, this message translates to:
  /// **'Add an account before adding recurring payments.'**
  String get financeRecurringNoAccounts;

  /// No description provided for @financeAmountType.
  ///
  /// In en, this message translates to:
  /// **'Amount type'**
  String get financeAmountType;

  /// No description provided for @financeFixed.
  ///
  /// In en, this message translates to:
  /// **'Fixed'**
  String get financeFixed;

  /// No description provided for @financeVariable.
  ///
  /// In en, this message translates to:
  /// **'Variable'**
  String get financeVariable;

  /// No description provided for @financeVariableHint.
  ///
  /// In en, this message translates to:
  /// **'You enter the amount when you record each payment.'**
  String get financeVariableHint;

  /// No description provided for @financeRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get financeRepeat;

  /// No description provided for @financeRepeatMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get financeRepeatMonthly;

  /// No description provided for @financeRepeatWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get financeRepeatWeekly;

  /// No description provided for @financeMonthDay.
  ///
  /// In en, this message translates to:
  /// **'Day of month'**
  String get financeMonthDay;

  /// No description provided for @financeMonthDayInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use a day from 1 to 31.'**
  String get financeMonthDayInvalid;

  /// No description provided for @financeWeekday.
  ///
  /// In en, this message translates to:
  /// **'Weekday'**
  String get financeWeekday;

  /// No description provided for @financeClampHint.
  ///
  /// In en, this message translates to:
  /// **'Short months clamp to the last day.'**
  String get financeClampHint;

  /// No description provided for @financeScheduleMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly · day {day}'**
  String financeScheduleMonthly(int day);

  /// No description provided for @financeScheduleMonthlyLastDay.
  ///
  /// In en, this message translates to:
  /// **'Monthly · last day'**
  String get financeScheduleMonthlyLastDay;

  /// No description provided for @financeScheduleWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly · {weekday}'**
  String financeScheduleWeekly(String weekday);

  /// No description provided for @financeScheduleDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get financeScheduleDaily;

  /// No description provided for @financeScheduleYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get financeScheduleYearly;

  /// No description provided for @financeScheduleNoWindow.
  ///
  /// In en, this message translates to:
  /// **'no window'**
  String get financeScheduleNoWindow;

  /// No description provided for @financeScheduleSameDay.
  ///
  /// In en, this message translates to:
  /// **'same day'**
  String get financeScheduleSameDay;

  /// No description provided for @financeScheduleWindowRange.
  ///
  /// In en, this message translates to:
  /// **'window {start} → {end}'**
  String financeScheduleWindowRange(int start, int end);

  /// No description provided for @financePosting.
  ///
  /// In en, this message translates to:
  /// **'Posting'**
  String get financePosting;

  /// No description provided for @financePostingAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get financePostingAuto;

  /// No description provided for @financePostingManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get financePostingManual;

  /// No description provided for @financeAutoNeedsFixed.
  ///
  /// In en, this message translates to:
  /// **'Auto needs a fixed amount; this template asks you for the number.'**
  String get financeAutoNeedsFixed;

  /// No description provided for @financeWindow.
  ///
  /// In en, this message translates to:
  /// **'Payment window'**
  String get financeWindow;

  /// No description provided for @financeWindowNone.
  ///
  /// In en, this message translates to:
  /// **'Same day'**
  String get financeWindowNone;

  /// No description provided for @financeWindowDayOfMonth.
  ///
  /// In en, this message translates to:
  /// **'By day of month'**
  String get financeWindowDayOfMonth;

  /// No description provided for @financeWindowDaysAfter.
  ///
  /// In en, this message translates to:
  /// **'Days after'**
  String get financeWindowDaysAfter;

  /// No description provided for @financePayByDay.
  ///
  /// In en, this message translates to:
  /// **'Pay by day'**
  String get financePayByDay;

  /// No description provided for @financeWindowDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get financeWindowDays;

  /// No description provided for @financeWindowDaysInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use 1 to 365 days.'**
  String get financeWindowDaysInvalid;

  /// No description provided for @financeWindowDaysHint.
  ///
  /// In en, this message translates to:
  /// **'Counts the due date as day 1.'**
  String get financeWindowDaysHint;

  /// No description provided for @financePreview.
  ///
  /// In en, this message translates to:
  /// **'Next three'**
  String get financePreview;

  /// No description provided for @financePreviewText.
  ///
  /// In en, this message translates to:
  /// **'Next: {ranges}'**
  String financePreviewText(String ranges);

  /// No description provided for @financePreviewRange.
  ///
  /// In en, this message translates to:
  /// **'{start} → {end}'**
  String financePreviewRange(String start, String end);

  /// No description provided for @financeReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get financeReminders;

  /// No description provided for @financeReminderDaysBefore.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day before close} other{{days} days before close}}'**
  String financeReminderDaysBefore(int days);

  /// No description provided for @financeCreateRecurring.
  ///
  /// In en, this message translates to:
  /// **'Create template'**
  String get financeCreateRecurring;

  /// No description provided for @financeDeleteTemplate.
  ///
  /// In en, this message translates to:
  /// **'Delete template'**
  String get financeDeleteTemplate;

  /// No description provided for @financeDeleteRecurringQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String financeDeleteRecurringQuestion(String name);

  /// No description provided for @financeDeleteRecurringBody.
  ///
  /// In en, this message translates to:
  /// **'Upcoming occurrences will be removed. Past payments stay in the ledger.'**
  String get financeDeleteRecurringBody;

  /// No description provided for @financePause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get financePause;

  /// No description provided for @financeResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get financeResume;

  /// No description provided for @financePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get financePaused;

  /// No description provided for @financeEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get financeEdit;

  /// No description provided for @financeNextOccurrence.
  ///
  /// In en, this message translates to:
  /// **'Next: {date}'**
  String financeNextOccurrence(String date);

  /// No description provided for @financeRecurringCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load recurring payments: {error}'**
  String financeRecurringCouldNotLoad(String error);

  /// No description provided for @financeComingUp.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get financeComingUp;

  /// No description provided for @financeManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get financeManage;

  /// No description provided for @financeNoUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Nothing due soon.'**
  String get financeNoUpcoming;

  /// No description provided for @financeSkipThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Skip this month'**
  String get financeSkipThisMonth;

  /// No description provided for @financeCouldNotSkip.
  ///
  /// In en, this message translates to:
  /// **'Could not skip: {error}'**
  String financeCouldNotSkip(String error);

  /// No description provided for @financeRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get financeRecordPayment;

  /// No description provided for @financePaymentNote.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get financePaymentNote;

  /// No description provided for @financeLastPaid.
  ///
  /// In en, this message translates to:
  /// **'Last paid: {amount}'**
  String financeLastPaid(String amount);

  /// No description provided for @financeDueOn.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String financeDueOn(String date);

  /// No description provided for @financeDueCloses.
  ///
  /// In en, this message translates to:
  /// **'Due {due} · closes {end}'**
  String financeDueCloses(String due, String end);

  /// No description provided for @financeOutsideWindow.
  ///
  /// In en, this message translates to:
  /// **'Outside the window; you can still record it.'**
  String get financeOutsideWindow;

  /// No description provided for @financeClosesOn.
  ///
  /// In en, this message translates to:
  /// **'closes {date}'**
  String financeClosesOn(String date);

  /// No description provided for @financeOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get financeOverdue;

  /// No description provided for @financeMarkPaid.
  ///
  /// In en, this message translates to:
  /// **'Mark paid'**
  String get financeMarkPaid;

  /// No description provided for @financeAutoPostedOn.
  ///
  /// In en, this message translates to:
  /// **'Auto-posted · {date}'**
  String financeAutoPostedOn(String date);

  /// No description provided for @financeExchangeRates.
  ///
  /// In en, this message translates to:
  /// **'Exchange rates'**
  String get financeExchangeRates;

  /// No description provided for @financeExchangeRatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Frankfurter v2, keyless. Off by default; only currency codes and dates leave the device.'**
  String get financeExchangeRatesSubtitle;

  /// No description provided for @financeDisplayCurrency.
  ///
  /// In en, this message translates to:
  /// **'Display currency'**
  String get financeDisplayCurrency;

  /// No description provided for @financeDisplayCurrencySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Balances are converted into this currency'**
  String get financeDisplayCurrencySubtitle;

  /// No description provided for @financeRefreshRates.
  ///
  /// In en, this message translates to:
  /// **'Refresh rates now'**
  String get financeRefreshRates;

  /// No description provided for @financeRefreshRatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fetch the latest published rates for the currencies you use'**
  String get financeRefreshRatesSubtitle;

  /// No description provided for @financeRatesRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Rates updated'**
  String get financeRatesRefreshed;

  /// No description provided for @financeClearRates.
  ///
  /// In en, this message translates to:
  /// **'Clear cached rates'**
  String get financeClearRates;

  /// No description provided for @financeClearRatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Removes the rates stored on this device'**
  String get financeClearRatesSubtitle;

  /// No description provided for @financeRatesCleared.
  ///
  /// In en, this message translates to:
  /// **'Cached rates cleared'**
  String get financeRatesCleared;

  /// No description provided for @financeRateLine.
  ///
  /// In en, this message translates to:
  /// **'rate {rate} · {date}'**
  String financeRateLine(String rate, String date);

  /// No description provided for @financeRateStale.
  ///
  /// In en, this message translates to:
  /// **'stale'**
  String get financeRateStale;

  /// No description provided for @financeTotalDisplay.
  ///
  /// In en, this message translates to:
  /// **'Total · {currency}'**
  String financeTotalDisplay(String currency);

  /// No description provided for @financeCapture.
  ///
  /// In en, this message translates to:
  /// **'Capture invoice'**
  String get financeCapture;

  /// No description provided for @financeCaptureTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get financeCaptureTakePhoto;

  /// No description provided for @financeCaptureChooseImage.
  ///
  /// In en, this message translates to:
  /// **'Choose image'**
  String get financeCaptureChooseImage;

  /// No description provided for @financeCaptureEnterManually.
  ///
  /// In en, this message translates to:
  /// **'Enter manually'**
  String get financeCaptureEnterManually;

  /// No description provided for @financeCaptureProcessing.
  ///
  /// In en, this message translates to:
  /// **'Reading the receipt on this device…'**
  String get financeCaptureProcessing;

  /// No description provided for @financeCaptureReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review spending'**
  String get financeCaptureReviewTitle;

  /// No description provided for @financeCaptureRetake.
  ///
  /// In en, this message translates to:
  /// **'Retake'**
  String get financeCaptureRetake;

  /// No description provided for @financeCaptureUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Reading receipts needs Android; the photo still attaches.'**
  String get financeCaptureUnavailable;

  /// No description provided for @financeCaptureFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read a total. Type it below.'**
  String get financeCaptureFailed;

  /// No description provided for @financeCaptureNoCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera not available here. Choose an image instead.'**
  String get financeCaptureNoCamera;

  /// No description provided for @financeCaptureMerchant.
  ///
  /// In en, this message translates to:
  /// **'Merchant'**
  String get financeCaptureMerchant;

  /// No description provided for @financeCaptureTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get financeCaptureTotal;

  /// No description provided for @financeCaptureDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get financeCaptureDate;

  /// No description provided for @financeCaptureCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get financeCaptureCurrency;

  /// No description provided for @financeCaptureCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get financeCaptureCategory;

  /// No description provided for @financeCaptureAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get financeCaptureAccount;

  /// No description provided for @financeCaptureNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get financeCaptureNote;

  /// No description provided for @financeCaptureSave.
  ///
  /// In en, this message translates to:
  /// **'Save spending'**
  String get financeCaptureSave;

  /// No description provided for @financeCaptureReceiptKept.
  ///
  /// In en, this message translates to:
  /// **'Photo kept · nothing saved yet'**
  String get financeCaptureReceiptKept;

  /// No description provided for @financeCaptureAmountRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount.'**
  String get financeCaptureAmountRequired;

  /// No description provided for @financeCaptureCurrencyMismatch.
  ///
  /// In en, this message translates to:
  /// **'The account is in {currency}. Pick another account or currency.'**
  String financeCaptureCurrencyMismatch(String currency);

  /// No description provided for @financeCaptureCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get financeCaptureCheck;

  /// No description provided for @financeCaptureReceipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get financeCaptureReceipt;

  /// No description provided for @financeTransactionDetail.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get financeTransactionDetail;

  /// No description provided for @financeTransactionNotFound.
  ///
  /// In en, this message translates to:
  /// **'Transaction not found'**
  String get financeTransactionNotFound;

  /// No description provided for @financeEditTransaction.
  ///
  /// In en, this message translates to:
  /// **'Edit transaction'**
  String get financeEditTransaction;

  /// No description provided for @financeTransactionSaved.
  ///
  /// In en, this message translates to:
  /// **'Transaction saved'**
  String get financeTransactionSaved;

  /// No description provided for @financeTransactionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Transaction deleted'**
  String get financeTransactionDeleted;

  /// No description provided for @financeRateSnapshotLine.
  ///
  /// In en, this message translates to:
  /// **'rate {rate} on {date}, saved with the entry'**
  String financeRateSnapshotLine(String rate, String date);

  /// No description provided for @financeRateLookupLine.
  ///
  /// In en, this message translates to:
  /// **'rate {rate} on {date}, looked up later'**
  String financeRateLookupLine(String rate, String date);

  /// No description provided for @financeRateLookupTag.
  ///
  /// In en, this message translates to:
  /// **'looked up'**
  String get financeRateLookupTag;

  /// No description provided for @financeRateUnavailableLine.
  ///
  /// In en, this message translates to:
  /// **'No rate for that date'**
  String get financeRateUnavailableLine;

  /// No description provided for @financeLinkedRecurring.
  ///
  /// In en, this message translates to:
  /// **'Recurring payment'**
  String get financeLinkedRecurring;

  /// No description provided for @financeManualRates.
  ///
  /// In en, this message translates to:
  /// **'Manual rates'**
  String get financeManualRates;

  /// No description provided for @financeManualRatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add a rate for pairs the provider does not cover'**
  String get financeManualRatesSubtitle;

  /// No description provided for @financeManualRateAdd.
  ///
  /// In en, this message translates to:
  /// **'Add manual rate'**
  String get financeManualRateAdd;

  /// No description provided for @financeManualRateEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit manual rate'**
  String get financeManualRateEdit;

  /// No description provided for @financeManualRateBase.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get financeManualRateBase;

  /// No description provided for @financeManualRateQuote.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get financeManualRateQuote;

  /// No description provided for @financeManualRateValue.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get financeManualRateValue;

  /// No description provided for @financeManualRateDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get financeManualRateDate;

  /// No description provided for @financeManualRateEmpty.
  ///
  /// In en, this message translates to:
  /// **'No manual rates'**
  String get financeManualRateEmpty;

  /// No description provided for @financeManualRateEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'A manual rate overrides the provider for the same pair and date.'**
  String get financeManualRateEmptyHint;

  /// No description provided for @financeManualRateInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive rate, like 0.0002851'**
  String get financeManualRateInvalid;

  /// No description provided for @financeManualRateSamePair.
  ///
  /// In en, this message translates to:
  /// **'Choose two different currencies'**
  String get financeManualRateSamePair;

  /// No description provided for @financeManualRateSaved.
  ///
  /// In en, this message translates to:
  /// **'Manual rate saved'**
  String get financeManualRateSaved;

  /// No description provided for @financeManualRateDeleted.
  ///
  /// In en, this message translates to:
  /// **'Manual rate removed'**
  String get financeManualRateDeleted;

  /// No description provided for @financeManualRateDeleteQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove this manual rate?'**
  String get financeManualRateDeleteQuestion;

  /// No description provided for @financeRateSourceManual.
  ///
  /// In en, this message translates to:
  /// **'manual'**
  String get financeRateSourceManual;

  /// No description provided for @financeHideBalances.
  ///
  /// In en, this message translates to:
  /// **'Hide balances'**
  String get financeHideBalances;

  /// No description provided for @financeHideBalancesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Blur amounts until you tap them; resets each launch'**
  String get financeHideBalancesSubtitle;

  /// No description provided for @financeTapToReveal.
  ///
  /// In en, this message translates to:
  /// **'Tap to reveal'**
  String get financeTapToReveal;

  /// No description provided for @financeThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get financeThisMonth;

  /// No description provided for @financeMonthIn.
  ///
  /// In en, this message translates to:
  /// **'In'**
  String get financeMonthIn;

  /// No description provided for @financeMonthOut.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get financeMonthOut;

  /// No description provided for @financeMonthNet.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get financeMonthNet;

  /// No description provided for @financeMonthSummary.
  ///
  /// In en, this message translates to:
  /// **'Month summary'**
  String get financeMonthSummary;

  /// No description provided for @financeMonthSummarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Income and spending by category'**
  String get financeMonthSummarySubtitle;

  /// No description provided for @financeMonthEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded this month yet'**
  String get financeMonthEmpty;

  /// No description provided for @financeExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export finance CSV'**
  String get financeExportCsv;

  /// No description provided for @financeExportCsvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Accounts, transactions, recurring payments and categories'**
  String get financeExportCsvSubtitle;

  /// No description provided for @financeExportCsvSaved.
  ///
  /// In en, this message translates to:
  /// **'Finance CSV saved'**
  String get financeExportCsvSaved;

  /// No description provided for @financeExportCsvFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the finance CSV'**
  String get financeExportCsvFailed;

  /// No description provided for @financeReceiptStorage.
  ///
  /// In en, this message translates to:
  /// **'Receipt photos'**
  String get financeReceiptStorage;

  /// No description provided for @financeReceiptUsage.
  ///
  /// In en, this message translates to:
  /// **'{count} receipts · {size}'**
  String financeReceiptUsage(String count, String size);

  /// No description provided for @financeReceiptUsageEmpty.
  ///
  /// In en, this message translates to:
  /// **'No receipts stored'**
  String get financeReceiptUsageEmpty;

  /// No description provided for @financeDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete all finance data'**
  String get financeDeleteAll;

  /// No description provided for @financeDeleteAllSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Accounts, transactions, recurring payments, receipts and cached rates'**
  String get financeDeleteAllSubtitle;

  /// No description provided for @financeDeleteAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all finance data? This cannot be undone.'**
  String get financeDeleteAllConfirm;

  /// No description provided for @financeDeleteAllDone.
  ///
  /// In en, this message translates to:
  /// **'Finance data deleted'**
  String get financeDeleteAllDone;

  /// No description provided for @financeAssetsAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get financeAssetsAll;

  /// No description provided for @financeAssetsFiat.
  ///
  /// In en, this message translates to:
  /// **'Currencies'**
  String get financeAssetsFiat;

  /// No description provided for @financeAssetsCrypto.
  ///
  /// In en, this message translates to:
  /// **'Crypto'**
  String get financeAssetsCrypto;

  /// No description provided for @financeAssetsMetals.
  ///
  /// In en, this message translates to:
  /// **'Metals'**
  String get financeAssetsMetals;

  /// No description provided for @financeKindCrypto.
  ///
  /// In en, this message translates to:
  /// **'Crypto wallet'**
  String get financeKindCrypto;

  /// No description provided for @financeOpeningBalanceOwed.
  ///
  /// In en, this message translates to:
  /// **'Current amount owed'**
  String get financeOpeningBalanceOwed;

  /// No description provided for @financeCreditLimit.
  ///
  /// In en, this message translates to:
  /// **'Credit limit'**
  String get financeCreditLimit;

  /// No description provided for @financeCreditLimitHint.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get financeCreditLimitHint;

  /// No description provided for @financeStatementDay.
  ///
  /// In en, this message translates to:
  /// **'Statement closing day'**
  String get financeStatementDay;

  /// No description provided for @financeStatementDayHint.
  ///
  /// In en, this message translates to:
  /// **'1–31'**
  String get financeStatementDayHint;

  /// No description provided for @financePaymentDays.
  ///
  /// In en, this message translates to:
  /// **'Payment period (days)'**
  String get financePaymentDays;

  /// No description provided for @financePaymentDaysHint.
  ///
  /// In en, this message translates to:
  /// **'Days after the cut to pay'**
  String get financePaymentDaysHint;

  /// No description provided for @financeCardTermsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a closing day 1–31 and a payment period 1–60.'**
  String get financeCardTermsInvalid;

  /// No description provided for @financeCardTermsIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Set both the closing day and the payment period.'**
  String get financeCardTermsIncomplete;

  /// No description provided for @financeWalletNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get financeWalletNetwork;

  /// No description provided for @financeWalletNetworkHint.
  ///
  /// In en, this message translates to:
  /// **'Bitcoin, Ethereum, Solana…'**
  String get financeWalletNetworkHint;

  /// No description provided for @financeWalletAddress.
  ///
  /// In en, this message translates to:
  /// **'Public address (optional)'**
  String get financeWalletAddress;

  /// No description provided for @financeWalletAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Public address'**
  String get financeWalletAddressLabel;

  /// No description provided for @financeWalletAddressHint.
  ///
  /// In en, this message translates to:
  /// **'Watch-only. Never enter a private key or seed phrase.'**
  String get financeWalletAddressHint;

  /// No description provided for @financeCryptoQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get financeCryptoQuantity;

  /// No description provided for @financeCryptoAsset.
  ///
  /// In en, this message translates to:
  /// **'Asset'**
  String get financeCryptoAsset;

  /// No description provided for @financeOpeningQuantity.
  ///
  /// In en, this message translates to:
  /// **'Opening quantity'**
  String get financeOpeningQuantity;

  /// No description provided for @financeCardAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available credit'**
  String get financeCardAvailable;

  /// No description provided for @financeCardLimitLine.
  ///
  /// In en, this message translates to:
  /// **'Limit {amount}'**
  String financeCardLimitLine(String amount);

  /// No description provided for @financeCardStatement.
  ///
  /// In en, this message translates to:
  /// **'Statement'**
  String get financeCardStatement;

  /// No description provided for @financeCardStatementBalance.
  ///
  /// In en, this message translates to:
  /// **'Statement balance'**
  String get financeCardStatementBalance;

  /// No description provided for @financeCardRemainingDue.
  ///
  /// In en, this message translates to:
  /// **'Payment due'**
  String get financeCardRemainingDue;

  /// No description provided for @financeCardUnbilled.
  ///
  /// In en, this message translates to:
  /// **'Unbilled'**
  String get financeCardUnbilled;

  /// No description provided for @financeCardDueOn.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String financeCardDueOn(String date);

  /// No description provided for @financeCardPaid.
  ///
  /// In en, this message translates to:
  /// **'Statement paid'**
  String get financeCardPaid;

  /// No description provided for @financeCardOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue since {date}'**
  String financeCardOverdue(String date);

  /// No description provided for @financeCardClosesOn.
  ///
  /// In en, this message translates to:
  /// **'Closes {date}'**
  String financeCardClosesOn(String date);

  /// No description provided for @financeCardDueShort.
  ///
  /// In en, this message translates to:
  /// **'due {date}'**
  String financeCardDueShort(String date);

  /// No description provided for @financePayCard.
  ///
  /// In en, this message translates to:
  /// **'Pay card'**
  String get financePayCard;

  /// No description provided for @financeTransferFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get financeTransferFrom;

  /// No description provided for @financeTransferTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get financeTransferTo;

  /// No description provided for @financeTransferAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount sent'**
  String get financeTransferAmount;

  /// No description provided for @financeTransferReceived.
  ///
  /// In en, this message translates to:
  /// **'Amount received'**
  String get financeTransferReceived;

  /// No description provided for @financeTransferRate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get financeTransferRate;

  /// No description provided for @financeTransferRateRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a rate to convert between these currencies.'**
  String get financeTransferRateRequired;

  /// No description provided for @financeTransferSameAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose two different accounts'**
  String get financeTransferSameAccount;

  /// No description provided for @financeTransferNoTarget.
  ///
  /// In en, this message translates to:
  /// **'Add another account to transfer between.'**
  String get financeTransferNoTarget;

  /// No description provided for @financeTransferSaved.
  ///
  /// In en, this message translates to:
  /// **'Transfer saved'**
  String get financeTransferSaved;

  /// No description provided for @financeTransferPayCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay card'**
  String get financeTransferPayCardTitle;

  /// No description provided for @financeManageRates.
  ///
  /// In en, this message translates to:
  /// **'Manage exchange rates'**
  String get financeManageRates;

  /// No description provided for @financeManageRatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Refresh, stored rates, cache and manual rates'**
  String get financeManageRatesSubtitle;

  /// No description provided for @financeRatesProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get financeRatesProvider;

  /// No description provided for @financeRatesLastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated {when}'**
  String financeRatesLastUpdated(String when);

  /// No description provided for @financeStoredRates.
  ///
  /// In en, this message translates to:
  /// **'Stored rates'**
  String get financeStoredRates;

  /// No description provided for @financeStoredRatesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No rates stored yet'**
  String get financeStoredRatesEmpty;

  /// No description provided for @financeStoredRatesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} cached'**
  String financeStoredRatesCount(String count);

  /// No description provided for @financeRefreshRatesNow.
  ///
  /// In en, this message translates to:
  /// **'Refresh rates now'**
  String get financeRefreshRatesNow;

  /// No description provided for @financeRatesRefreshing.
  ///
  /// In en, this message translates to:
  /// **'Refreshing rates…'**
  String get financeRatesRefreshing;

  /// No description provided for @financeRatesRefreshSummary.
  ///
  /// In en, this message translates to:
  /// **'{updated} updated · {failed} failed'**
  String financeRatesRefreshSummary(String updated, String failed);

  /// No description provided for @financeRateSourceProvider.
  ///
  /// In en, this message translates to:
  /// **'provider'**
  String get financeRateSourceProvider;

  /// No description provided for @financeClearRatesQuestion.
  ///
  /// In en, this message translates to:
  /// **'Clear all cached rates?'**
  String get financeClearRatesQuestion;

  /// No description provided for @financeAddMenu.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get financeAddMenu;

  /// No description provided for @financeNewInvoice.
  ///
  /// In en, this message translates to:
  /// **'New invoice'**
  String get financeNewInvoice;

  /// No description provided for @errorPeerNeedsUpdate.
  ///
  /// In en, this message translates to:
  /// **'The other device needs a Sundial update before it can pair'**
  String get errorPeerNeedsUpdate;

  /// No description provided for @errorPairingBusy.
  ///
  /// In en, this message translates to:
  /// **'The other device is already handling a pairing request'**
  String get errorPairingBusy;

  /// No description provided for @errorUsernameMismatch.
  ///
  /// In en, this message translates to:
  /// **'Both devices must use the same username'**
  String get errorUsernameMismatch;

  /// No description provided for @errorPairingNotAccepted.
  ///
  /// In en, this message translates to:
  /// **'The pairing request was not accepted'**
  String get errorPairingNotAccepted;

  /// No description provided for @errorUnexpectedResponse.
  ///
  /// In en, this message translates to:
  /// **'The device sent an unexpected response'**
  String get errorUnexpectedResponse;

  /// No description provided for @errorPairingCodeMismatch.
  ///
  /// In en, this message translates to:
  /// **'The device could not prove the pairing code'**
  String get errorPairingCodeMismatch;

  /// No description provided for @errorDeviceTimeout.
  ///
  /// In en, this message translates to:
  /// **'The device did not answer in time'**
  String get errorDeviceTimeout;

  /// No description provided for @errorDeviceUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the device on this network'**
  String get errorDeviceUnreachable;

  /// No description provided for @errorDeviceOffline.
  ///
  /// In en, this message translates to:
  /// **'The device is offline'**
  String get errorDeviceOffline;

  /// No description provided for @errorCertificateChanged.
  ///
  /// In en, this message translates to:
  /// **'The device certificate changed or did not match the pinned one'**
  String get errorCertificateChanged;

  /// No description provided for @errorNotSundialDevice.
  ///
  /// In en, this message translates to:
  /// **'That address is not a Sundial device'**
  String get errorNotSundialDevice;

  /// No description provided for @errorPairingNotApproved.
  ///
  /// In en, this message translates to:
  /// **'The pairing request was not approved'**
  String get errorPairingNotApproved;

  /// No description provided for @errorPairingInvalid.
  ///
  /// In en, this message translates to:
  /// **'The pairing is no longer valid'**
  String get errorPairingInvalid;

  /// No description provided for @errorPairingExpired.
  ///
  /// In en, this message translates to:
  /// **'The pairing request is no longer available'**
  String get errorPairingExpired;

  /// No description provided for @errorSelfPair.
  ///
  /// In en, this message translates to:
  /// **'That device is this device'**
  String get errorSelfPair;

  /// No description provided for @errorPinIncorrect.
  ///
  /// In en, this message translates to:
  /// **'The PIN is not correct'**
  String get errorPinIncorrect;

  /// No description provided for @errorPinTooShort.
  ///
  /// In en, this message translates to:
  /// **'The PIN needs at least six digits'**
  String get errorPinTooShort;

  /// No description provided for @errorPinTooLong.
  ///
  /// In en, this message translates to:
  /// **'The PIN cannot be longer than 12 digits'**
  String get errorPinTooLong;

  /// No description provided for @errorPinDigitsOnly.
  ///
  /// In en, this message translates to:
  /// **'The PIN can only contain digits'**
  String get errorPinDigitsOnly;

  /// No description provided for @errorChooseUsername.
  ///
  /// In en, this message translates to:
  /// **'Choose a username'**
  String get errorChooseUsername;

  /// No description provided for @errorNameDevice.
  ///
  /// In en, this message translates to:
  /// **'Name this device'**
  String get errorNameDevice;

  /// No description provided for @errorSetupIdentity.
  ///
  /// In en, this message translates to:
  /// **'Set a username and PIN first'**
  String get errorSetupIdentity;

  /// No description provided for @errorIdentityExists.
  ///
  /// In en, this message translates to:
  /// **'This device already has an identity'**
  String get errorIdentityExists;

  /// No description provided for @errorResponseTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The device sent an oversized response'**
  String get errorResponseTooLarge;

  /// No description provided for @errorInvalidSyncData.
  ///
  /// In en, this message translates to:
  /// **'The device sent invalid sync data'**
  String get errorInvalidSyncData;

  /// No description provided for @errorSyncRejected.
  ///
  /// In en, this message translates to:
  /// **'The device rejected the sync request'**
  String get errorSyncRejected;

  /// No description provided for @errorBackupTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The backup file is too large'**
  String get errorBackupTooLarge;

  /// No description provided for @errorNotBackup.
  ///
  /// In en, this message translates to:
  /// **'That file is not a Sundial backup'**
  String get errorNotBackup;

  /// No description provided for @errorBackupMediaTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The photos in the backup exceed the allowed size'**
  String get errorBackupMediaTooLarge;

  /// No description provided for @errorBackupUnsupportedVersion.
  ///
  /// In en, this message translates to:
  /// **'The backup version is not supported'**
  String get errorBackupUnsupportedVersion;

  /// No description provided for @errorBackupNewerVersion.
  ///
  /// In en, this message translates to:
  /// **'The backup comes from a newer version of Sundial'**
  String get errorBackupNewerVersion;

  /// No description provided for @errorImportTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The import file is too large'**
  String get errorImportTooLarge;

  /// No description provided for @errorImportTooManyRows.
  ///
  /// In en, this message translates to:
  /// **'The import file has too many rows'**
  String get errorImportTooManyRows;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
