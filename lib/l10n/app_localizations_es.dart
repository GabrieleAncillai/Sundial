// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appName => 'Sundial';

  @override
  String get today => 'Hoy';

  @override
  String get week => 'Semana';

  @override
  String get calendar => 'Calendario';

  @override
  String get settings => 'Ajustes';

  @override
  String get tags => 'Etiquetas';

  @override
  String get shifts => 'Turnos';

  @override
  String get about => 'Acerca de';

  @override
  String get close => 'Cerrar';

  @override
  String get moreActions => 'Más acciones';

  @override
  String get cancel => 'Cancelar';

  @override
  String get delete => 'Eliminar';

  @override
  String get remove => 'Quitar';

  @override
  String get save => 'Guardar';

  @override
  String get add => 'Añadir';

  @override
  String get edit => 'Editar';

  @override
  String get addEntry => 'Añadir una entrada';

  @override
  String get addSomething => 'Añadir algo';

  @override
  String get addOnThisDay => 'Añadir en este día';

  @override
  String get noPlanToday => 'No hay nada previsto para hoy.';

  @override
  String get noPlanTodayHint => 'No pasa nada. Si falta algo, añádelo ahora.';

  @override
  String get nothingPlanned => 'Nada previsto';

  @override
  String get shiftsSection => 'Turnos';

  @override
  String couldNotLoadDay(String error) {
    return 'No se pudo cargar tu día: $error';
  }

  @override
  String couldNotLoadShifts(String error) {
    return 'No se pudieron cargar los turnos: $error';
  }

  @override
  String get allDay => 'Todo el día';

  @override
  String get overnightSuffix => '(+1 día)';

  @override
  String get importedEvent => 'Evento de calendario importado';

  @override
  String get readOnlyNotice => 'Este evento viene de un calendario importado y es de solo lectura.';

  @override
  String get newEntry => 'Nueva entrada';

  @override
  String get editEntry => 'Editar entrada';

  @override
  String get titleQuestion => '¿Qué es?';

  @override
  String get titleRequired => 'Ponle un nombre';

  @override
  String get space => 'Espacio';

  @override
  String get type => 'Tipo';

  @override
  String get date => 'Fecha';

  @override
  String get starts => 'Empieza';

  @override
  String get ends => 'Termina';

  @override
  String get repeat => 'Repetir';

  @override
  String get repeatNever => 'Nunca';

  @override
  String get repeatDaily => 'Cada día';

  @override
  String get repeatWeekly => 'Cada semana';

  @override
  String get repeatMonthly => 'Cada mes';

  @override
  String get repeatYearly => 'Cada año';

  @override
  String get repeatAfterCompletion => 'Repetir al completar';

  @override
  String get repeatAfterCompletionSubtitle => 'Programa la siguiente desde el día que termines.';

  @override
  String get daysRequired => 'Usa un número de días mayor que cero.';

  @override
  String daysValue(int count) {
    return '$count días';
  }

  @override
  String get repeatAfterDaysLabel => 'Días entre tareas';

  @override
  String couldNotComplete(String error) {
    return 'No se pudo completar: $error';
  }

  @override
  String get notesOptional => 'Notas (opcional)';

  @override
  String get saveChanges => 'Guardar cambios';

  @override
  String get deleteEntryQuestion => '¿Eliminar esta entrada?';

  @override
  String get deleteEntryBody => 'Desaparecerá de tu plan.';

  @override
  String get endAfterStartError => 'La hora de fin tiene que ser posterior a la de inicio.';

  @override
  String couldNotSave(String error) {
    return 'No se pudo guardar: $error';
  }

  @override
  String couldNotDelete(String error) {
    return 'No se pudo eliminar: $error';
  }

  @override
  String timesDefinedIn(String timeZone) {
    return 'Las horas se definen en $timeZone';
  }

  @override
  String markAsDone(String title) {
    return 'Marcar $title como hecho';
  }

  @override
  String get entryKindTask => 'Tarea';

  @override
  String get entryKindEvent => 'Evento';

  @override
  String get entryKindObligation => 'Obligación';

  @override
  String get entryKindDeadline => 'Plazo';

  @override
  String get recurrenceEveryDay => 'Cada día';

  @override
  String recurrenceEveryNDays(int count) {
    return 'Cada $count días';
  }

  @override
  String get recurrenceEveryWeek => 'Cada semana';

  @override
  String recurrenceEveryNWeeks(int count) {
    return 'Cada $count semanas';
  }

  @override
  String recurrenceOnDays(String days) {
    return 'Cada semana los $days';
  }

  @override
  String recurrenceEveryNWeeksOnDays(int count, String days) {
    return 'Cada $count semanas los $days';
  }

  @override
  String get recurrenceEveryMonth => 'Cada mes';

  @override
  String recurrenceEveryNMonths(int count) {
    return 'Cada $count meses';
  }

  @override
  String recurrenceEveryNMonthsOnDay(int count, int day) {
    return 'Cada $count meses el día $day';
  }

  @override
  String recurrenceOnDayOfMonth(int day) {
    return 'Cada mes el día $day';
  }

  @override
  String get recurrenceEveryYear => 'Cada año';

  @override
  String recurrenceEveryNYears(int count) {
    return 'Cada $count años';
  }

  @override
  String get previousMonth => 'Mes anterior';

  @override
  String get nextMonth => 'Mes siguiente';

  @override
  String get previousWeek => 'Semana anterior';

  @override
  String get nextWeek => 'Semana siguiente';

  @override
  String get previousDay => 'Día anterior';

  @override
  String get nextDay => 'Día siguiente';

  @override
  String get jumpToToday => 'Ir a hoy';

  @override
  String get monthView => 'Mes';

  @override
  String get weekView => 'Semana';

  @override
  String get selectedDay => 'Día seleccionado';

  @override
  String get noEntriesOnDay => 'No hay nada previsto este día.';

  @override
  String calendarDaySemantics(String date, int count) {
    return '$date, $count elementos';
  }

  @override
  String get theme => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get style => 'Estilo';

  @override
  String get styleClassic => 'Clásico';

  @override
  String get styleAero => 'Aero';

  @override
  String get styleLiquid => 'Liquid';

  @override
  String get appIcon => 'Icono de la app';

  @override
  String get appIconSubtitle => 'Elige el icono del lanzador para este dispositivo.';

  @override
  String get appIconAzureNoon => 'Mediodía azul';

  @override
  String get appIconMidnightMeridian => 'Meridiano de medianoche';

  @override
  String get appIconHint => 'Algunos lanzadores necesitan reiniciarse para mostrar el icono nuevo.';

  @override
  String get appIconHintLinux =>
      'Cierra la sesión y vuelve a entrar para actualizar el icono del escritorio.';

  @override
  String get appIconApplyFailed => 'No se pudo actualizar el icono de la app.';

  @override
  String get brightness => 'Brillo';

  @override
  String get language => 'Idioma';

  @override
  String get languageSystem => 'Idioma del sistema';

  @override
  String get languageEnglish => 'Inglés';

  @override
  String get languageSpanish => 'Español';

  @override
  String get weekStartsOn => 'La semana empieza en';

  @override
  String get weekStartMonday => 'Lunes';

  @override
  String get weekStartSaturday => 'Sábado';

  @override
  String get weekStartSunday => 'Domingo';

  @override
  String get hideWorkSpace => 'Ocultar el espacio Trabajo';

  @override
  String get hideWorkSpaceSubtitle => 'Mantén el trabajo fuera de Hoy, Semana y Calendario.';

  @override
  String get defaultReminders => 'Recordatorios por defecto';

  @override
  String get defaultRemindersSubtitle => 'Se marcan al añadir una entrada.';

  @override
  String get reminderAtTime => 'A la hora de inicio';

  @override
  String reminderMinutesBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutos antes',
      one: '1 minuto antes',
    );
    return '$_temp0';
  }

  @override
  String reminderHoursBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count horas antes',
      one: '1 hora antes',
    );
    return '$_temp0';
  }

  @override
  String reminderDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días antes',
      one: '1 día antes',
    );
    return '$_temp0';
  }

  @override
  String get reminders => 'Recordatorios';

  @override
  String get addReminder => 'Añadir un recordatorio';

  @override
  String get removeReminder => 'Quitar recordatorio';

  @override
  String get remindersOff => 'Sin recordatorios';

  @override
  String get notificationPermissionDenied =>
      'Las notificaciones están desactivadas. Actívalas en los ajustes del sistema para que te lleguen los recordatorios.';

  @override
  String get notificationChannelName => 'Recordatorios de Sundial';

  @override
  String get notificationChannelDescription => 'Recordatorios de entradas y de todo el día';

  @override
  String get notificationSnoozeAction => 'Posponer 10 minutos';

  @override
  String get notificationCompleteAction => 'Marcar como completada';

  @override
  String couldNotLoadReminders(String error) {
    return 'No se pudieron cargar los recordatorios: $error';
  }

  @override
  String get remindersUnavailable => 'No se pudieron leer los recordatorios, así que se dejaron sin cambios.';

  @override
  String get dataAndBackup => 'Datos y copia de seguridad';

  @override
  String get exportBackup => 'Exportar una copia';

  @override
  String get exportBackupSubtitle => 'Guarda un archivo JSON con todos tus datos.';

  @override
  String get importBackup => 'Importar una copia';

  @override
  String get importBackupSubtitle => 'Sustituye tus datos con una copia validada.';

  @override
  String get importCalendar => 'Importar un calendario';

  @override
  String get importCalendarSubtitle =>
      'Lee un archivo .ics local. Los eventos importados son de solo lectura.';

  @override
  String get importCalendarSpace => 'Importar en';

  @override
  String importCalendarDone(int imported, int updated, int skipped) {
    return '$imported importados, $updated actualizados y $skipped duplicados o no compatibles omitidos.';
  }

  @override
  String get importCalendarEmpty => 'No se han encontrado eventos en este archivo.';

  @override
  String importCalendarFailed(String error) {
    return 'La importación del calendario ha fallado: $error';
  }

  @override
  String get importCompanion => 'Importar una exportación de una app compañera';

  @override
  String get importCompanionSubtitle => 'Lee un horario JSON local exportado por otra app.';

  @override
  String importCompanionDone(int imported, int skipped) {
    return '$imported eventos importados. $skipped duplicados o filas no válidas omitidos.';
  }

  @override
  String get importCompanionEmpty => 'No se han encontrado eventos en este archivo.';

  @override
  String importCompanionFailed(String error) {
    return 'La importación de la app compañera ha fallado: $error';
  }

  @override
  String backupExported(String path) {
    return 'Copia guardada en $path';
  }

  @override
  String get backupImported => 'Copia restaurada.';

  @override
  String backupFailed(String error) {
    return 'Error de copia: $error';
  }

  @override
  String get backupInvalid => 'Este archivo no es una copia válida de Sundial.';

  @override
  String get backupFuture => 'Esta copia viene de una versión más reciente de Sundial.';

  @override
  String get importConfirmTitle => '¿Sustituir tus datos?';

  @override
  String get importConfirmBody =>
      'La copia sustituye todas las entradas, turnos, etiquetas y ajustes de este dispositivo.';

  @override
  String get syncAndAgent => 'Sincronización y agente local';

  @override
  String get syncEnabled => 'Sincronización LAN';

  @override
  String get syncEnabledSubtitle => 'Replica los cambios con los dispositivos emparejados en esta red.';

  @override
  String get syncOffInfo =>
      'Desactivada por defecto. Solo automática entre dispositivos vinculados en la misma red.';

  @override
  String get on => 'Activado';

  @override
  String get off => 'Desactivado';

  @override
  String get mcpEnabled => 'Endpoint MCP local';

  @override
  String get mcpOffInfo =>
      'Desactivado por defecto. Permite que un agente de escritorio lea el plan por loopback.';

  @override
  String get aboutSubtitle => 'Licencia, créditos y versión';

  @override
  String get glassSection => 'Cristal';

  @override
  String get glassPresetLabel => 'Material';

  @override
  String get glassPresetClear => 'Transparente';

  @override
  String get glassPresetFrosted => 'Esmerilado';

  @override
  String get glassPresetCrystal => 'Cristal';

  @override
  String get glassPresetLite => 'Ligero';

  @override
  String get glassPresetSubtitle => 'Grosor del cristal sobre la aurora.';

  @override
  String get reduceTransparencyLabel => 'Reducir transparencia';

  @override
  String get reduceTransparencySubtitle => 'Dibuja el cristal opaco, sin desenfoque.';

  @override
  String get appearanceSection => 'Apariencia';

  @override
  String get plannerSection => 'Planificador';

  @override
  String get librarySection => 'Biblioteca';

  @override
  String get privacySection => 'Privacidad';

  @override
  String get notSet => 'Ninguno';

  @override
  String selectedCount(int count) {
    return '$count seleccionados';
  }

  @override
  String get basedOnSundial => 'Basado en Sundial por Gabriele Ancillai';

  @override
  String get inspiredBy => 'Inspirado en GymMane y Streak de InlitX';

  @override
  String get linuxPackagingCredit =>
      'El empaquetado AppImage para Linux adapta Streak de InlitX (GPL-3.0-only).';

  @override
  String version(String version) {
    return 'Versión $version';
  }

  @override
  String get license => 'Licencia';

  @override
  String get licenseBody =>
      'Sundial es software libre bajo GPL-3.0-only. Se ofrece sin garantía. Consulta LICENSE y ADDITIONAL_TERMS.md en el repositorio.';

  @override
  String get credits => 'Créditos';

  @override
  String get creditsBody => 'Un proyecto independiente de Gabriele Ancillai.';

  @override
  String get tagsManager => 'Etiquetas';

  @override
  String get homeInventory => 'Inventario del hogar';

  @override
  String get homeInventorySubtitle => 'Todo lo que guardas en casa, con niveles de stock útiles.';

  @override
  String get shoppingList => 'Lista de la compra';

  @override
  String get shoppingListSubtitle => 'Repón lo que necesita la casa y añade compras puntuales.';

  @override
  String get addHomeItem => 'Añadir un artículo';

  @override
  String get editHomeItem => 'Editar artículo';

  @override
  String get itemName => 'Artículo';

  @override
  String get category => 'Categoría';

  @override
  String get location => 'Lugar';

  @override
  String get quantity => 'Cantidad';

  @override
  String get unit => 'Unidad';

  @override
  String get reorderLevel => 'Reponer en';

  @override
  String get lowStock => 'Queda poco';

  @override
  String get inStock => 'Hay existencias';

  @override
  String get addToShoppingList => 'Añadir a la compra';

  @override
  String get addLowStockItems => 'Añadir artículos bajos';

  @override
  String get noLowStock => 'Nada está por debajo de su stock mínimo.';

  @override
  String get homeInventoryEmpty => 'Tu inventario del hogar está vacío.';

  @override
  String get shoppingListEmpty => 'Todavía no hay nada que comprar.';

  @override
  String get addShoppingItem => 'Añadir a la lista';

  @override
  String get editShoppingItem => 'Editar artículo de la lista';

  @override
  String get linkedItem => 'Artículo del inventario';

  @override
  String get noLink => 'Ninguno';

  @override
  String get note => 'Nota';

  @override
  String get archiveItemQuestion => '¿Archivar este artículo?';

  @override
  String get archiveItemBody => 'Desaparece del inventario pero se conserva en las copias.';

  @override
  String shoppingProgress(int done, int total) {
    return '$done de $total comprados';
  }

  @override
  String get sleepWindow => 'Ventana de sueño';

  @override
  String get sleepWindowSubtitle =>
      'Un bloque suave desde el último compromiso de hoy hasta el primero de mañana.';

  @override
  String get sleepBuffers => 'Márgenes de sueño';

  @override
  String sleepBuffersSummary(int commute, int windDown, int wake) {
    return '$commute desplazamiento · $windDown relax · $wake despertar';
  }

  @override
  String get commute => 'Desplazamiento (minutos)';

  @override
  String get windDown => 'Relax (minutos)';

  @override
  String get wakeBuffer => 'Margen al despertar (minutos)';

  @override
  String sleepBedtime(String time) {
    return 'Acostarse sobre las $time';
  }

  @override
  String sleepWake(String time) {
    return 'Despertar sobre las $time';
  }

  @override
  String get sleepWarning => 'Este plan deja poco margen para dormir.';

  @override
  String get sleepNoEarlyStart => 'Mañana no hay un inicio temprano.';

  @override
  String minutesValue(int count) {
    return '$count min';
  }

  @override
  String get tagsManagerSubtitle => 'Separa trabajos en Trabajo y personas o grupos en Personal.';

  @override
  String get shiftPatterns => 'Patrones de turnos';

  @override
  String get shiftPatternsSubtitle => 'Ciclos, tramos por día y excepciones de fecha.';

  @override
  String get addTag => 'Añadir una etiqueta';

  @override
  String get editTag => 'Editar etiqueta';

  @override
  String get tagName => 'Nombre';

  @override
  String get tagColor => 'Color';

  @override
  String get tagSpace => 'Espacio';

  @override
  String get tagSpaceAny => 'Cualquier espacio';

  @override
  String get noTags => 'Todavía no hay etiquetas.';

  @override
  String get deleteTagQuestion => '¿Eliminar esta etiqueta?';

  @override
  String get deleteTagBody => 'Se quitará de todas las entradas que la usen.';

  @override
  String get tagNameRequired => 'Ponle un nombre a la etiqueta.';

  @override
  String get manageTags => 'Gestionar etiquetas';

  @override
  String get filterByTag => 'Filtrar por etiqueta';

  @override
  String get clearFilters => 'Quitar filtros';

  @override
  String get newShiftPattern => 'Nuevo patrón de turnos';

  @override
  String get editShiftPattern => 'Editar patrón de turnos';

  @override
  String get patternName => 'Nombre del patrón';

  @override
  String get cycleLength => 'Duración del ciclo';

  @override
  String cycleLengthValue(int count) {
    return '$count días';
  }

  @override
  String get anchorDate => 'Fecha de inicio';

  @override
  String get timeZone => 'Zona horaria';

  @override
  String cycleDay(int index) {
    return 'Día $index';
  }

  @override
  String get addSlot => 'Añadir un tramo';

  @override
  String get removeSlot => 'Quitar tramo';

  @override
  String get slotLabel => 'Etiqueta';

  @override
  String get startTime => 'Hora de inicio';

  @override
  String get endTime => 'Hora de fin';

  @override
  String get exceptions => 'Excepciones de fecha';

  @override
  String get addException => 'Añadir excepción';

  @override
  String get exceptionFree => 'Día libre';

  @override
  String get exceptionOverride => 'Sustituir turnos';

  @override
  String get exceptionExtra => 'Turno extra';

  @override
  String get exceptionNote => 'Nota';

  @override
  String get exceptionDate => 'Fecha';

  @override
  String get preview => 'Próximos 28 días';

  @override
  String get conflictsFound => 'Algunos turnos se solapan. Corrígelos antes de guardar.';

  @override
  String get noConflicts => 'No hay turnos solapados.';

  @override
  String get savePattern => 'Guardar patrón';

  @override
  String get deletePatternQuestion => '¿Eliminar este patrón de turnos?';

  @override
  String get deletePatternBody => 'Sus turnos desaparecerán del calendario.';

  @override
  String get discardChangesQuestion => '¿Descartar los cambios?';

  @override
  String get discardChangesBody =>
      'Este patrón de turnos tiene cambios sin guardar. Si sales ahora, no se guardarán.';

  @override
  String get keepEditing => 'Seguir editando';

  @override
  String get discardChanges => 'Descartar';

  @override
  String get invalidTimeZone => 'Usa una zona IANA como Europe/Madrid.';

  @override
  String get patternNameRequired => 'Ponle un nombre al patrón.';

  @override
  String get noShiftPatterns => 'Todavía no hay patrones de turnos.';

  @override
  String get noSlots => 'No hay tramos en este día.';

  @override
  String get noExceptions => 'Sin excepciones.';

  @override
  String get adjustShifts => 'Ajustar turnos';

  @override
  String get shiftDayTitle => 'Turnos del día';

  @override
  String get shiftDayUsual => 'Habitual';

  @override
  String get shiftDayWorking => 'Trabajo';

  @override
  String get shiftDayFree => 'Libre';

  @override
  String get shiftDayFreeAllDay => 'Libre todo el día';

  @override
  String shiftDayShiftCount(int count) {
    return '$count turnos';
  }

  @override
  String get shiftDayMultipleHint => 'Este día tiene más de un turno. Edita el patrón para cambiarlos.';

  @override
  String get shiftTimes => 'Horario del turno';

  @override
  String get shiftChecklist => 'Lista del turno';

  @override
  String get shiftChecklistSubtitle => 'Tareas para marcar en cada turno de este patrón.';

  @override
  String get addChecklistItem => 'Añadir elemento';

  @override
  String get checklistItemLabel => 'Tarea de la lista';

  @override
  String get checklistAppliesTo => 'Se aplica a';

  @override
  String get noChecklistItems => 'Todavía no hay tareas.';

  @override
  String checklistDone(int done, int total) {
    return '$done de $total hechas';
  }

  @override
  String get devices => 'Dispositivos';

  @override
  String get devicesSubtitle => 'Empareja tus propios dispositivos por la red local.';

  @override
  String get thisDevice => 'Este dispositivo';

  @override
  String get pairingIdentity => 'Identidad de emparejamiento';

  @override
  String get pairingIdentitySubtitle => 'Un usuario y PIN locales. Nunca salen de aquí.';

  @override
  String get username => 'Usuario';

  @override
  String get deviceName => 'Nombre del dispositivo';

  @override
  String get pin => 'PIN';

  @override
  String get pinHint => 'Entre 6 y 12 dígitos.';

  @override
  String get createIdentity => 'Crear identidad';

  @override
  String get identityCreated => 'Identidad de emparejamiento creada.';

  @override
  String get editIdentity => 'Editar identidad';

  @override
  String get changePin => 'Cambiar PIN';

  @override
  String get currentPin => 'PIN actual';

  @override
  String get newPin => 'PIN nuevo';

  @override
  String get identityRequired => 'Configura un usuario y un PIN antes de emparejar.';

  @override
  String get pairDevice => 'Emparejar un dispositivo';

  @override
  String get showPairingCode => 'Mostrar un código en este dispositivo';

  @override
  String get enterPairingCode => 'Introducir un código de otro dispositivo';

  @override
  String get pairingCode => 'Código de emparejamiento';

  @override
  String get pairingCodeHint => 'En el otro dispositivo, elige «Introducir un código» y escribe este código.';

  @override
  String get pairingExpires => 'Válido durante cinco minutos.';

  @override
  String get newCode => 'Código nuevo';

  @override
  String pairingSucceeded(String name) {
    return 'Emparejado con $name.';
  }

  @override
  String pairingFailed(String error) {
    return 'El emparejamiento ha fallado: $error';
  }

  @override
  String get discoveredOnNetwork => 'Encontrados en esta red';

  @override
  String get noDiscoveredDevices => 'Todavía no se han encontrado otros dispositivos Sundial.';

  @override
  String get address => 'Dirección';

  @override
  String get port => 'Puerto';

  @override
  String get code => 'Código';

  @override
  String get pair => 'Emparejar';

  @override
  String get pairedDevices => 'Dispositivos emparejados';

  @override
  String get noPairedDevices => 'Todavía no hay dispositivos emparejados.';

  @override
  String get noPairedDevicesHint => 'Empareja un teléfono u ordenador para sincronizar tu plan aquí.';

  @override
  String get unpair => 'Desemparejar';

  @override
  String get unpairQuestion => '¿Desemparejar este dispositivo?';

  @override
  String get unpairBody => 'Desaparece de este dispositivo. El otro conserva su propia copia.';

  @override
  String lastSeen(String time) {
    return 'Visto por última vez $time';
  }

  @override
  String get neverReached => 'Todavía sin conexión';

  @override
  String get refreshDevices => 'Actualizar dispositivos';

  @override
  String remoteToday(int entries, int shifts) {
    return '$entries entradas y $shifts turnos hoy';
  }

  @override
  String remoteNextShift(String label) {
    return 'Próximo turno: $label';
  }

  @override
  String remoteShopping(int count) {
    return '$count artículos de compra pendientes';
  }

  @override
  String remoteContexts(int count) {
    return '$count trabajos, hogares o personas';
  }

  @override
  String remoteInventory(int count) {
    return '$count artículos de inventario';
  }

  @override
  String get syncStatusNever => 'Aún no sincronizado';

  @override
  String get syncStatusPulling => 'Sincronizando…';

  @override
  String syncStatusLast(String time) {
    return 'Última sincronización: $time';
  }

  @override
  String syncStatusError(String error) {
    return 'Error de sincronización: $error';
  }

  @override
  String get syncStatusReplacing => 'Reemplazando el plan de este dispositivo…';

  @override
  String get syncOnline => 'En línea';

  @override
  String get syncOffline => 'Sin conexión';

  @override
  String get syncUnknownStatus => 'No detectado';

  @override
  String get syncChecking => 'Comprobando…';

  @override
  String get syncNearby => 'Encontrado en esta red';

  @override
  String get syncConnectionDetails => 'Detalles de conexión';

  @override
  String get syncDetailStatus => 'Estado';

  @override
  String get syncDetailAddress => 'Dirección';

  @override
  String get syncDetailDiscovered => 'Visto por última vez en esta red';

  @override
  String get syncDetailContact => 'Último contacto correcto';

  @override
  String get syncDetailProbe => 'Última comprobación';

  @override
  String get syncDetailSync => 'Última sincronización';

  @override
  String get syncDetailError => 'Último error de sincronización';

  @override
  String get syncDiscoveryState => 'Descubrimiento en red';

  @override
  String get syncDiscoveryAvailable => 'Disponible';

  @override
  String get syncDiscoveryUnavailable => 'No disponible';

  @override
  String get syncNever => 'Nunca';

  @override
  String get syncNone => 'Ninguno';

  @override
  String get syncCheckNow => 'Comprobar ahora';

  @override
  String get differentPlanTitle => 'Plan distinto';

  @override
  String differentPlanBody(String name) {
    return '$name mantiene su propio plan. Elige qué plan debe usar este dispositivo.';
  }

  @override
  String usePeerPlan(String name) {
    return 'Usar el plan de $name';
  }

  @override
  String get keepThisPlan => 'Mantener este plan';

  @override
  String keepThisPlanNote(String name) {
    return 'Para adoptar este plan, abre Sundial en $name y elige «Reemplazar este dispositivo desde…».';
  }

  @override
  String replaceFromDevice(String name) {
    return 'Reemplazar este dispositivo desde $name';
  }

  @override
  String get replaceWarningTitle => '¿Reemplazar el plan de este dispositivo?';

  @override
  String replaceWarningBody(String name) {
    return 'El plan de $name reemplazará el plan de este dispositivo. La identidad, el emparejamiento y los ajustes locales se mantienen. Antes se crea una copia de seguridad si este dispositivo tiene datos.';
  }

  @override
  String get replacePinLabel => 'PIN de este dispositivo';

  @override
  String get replaceAction => 'Reemplazar';

  @override
  String get replaceDone => 'El plan se reemplazó.';

  @override
  String replaceFailed(String error) {
    return 'No se pudo reemplazar el plan: $error';
  }

  @override
  String get knownDevicesTitle => 'Conocidos por tus otros dispositivos';

  @override
  String get knownDevicesBody =>
      'Estos dispositivos comparten un plan con un dispositivo emparejado. Empareja cada uno directamente para recibir sus cambios.';

  @override
  String knownDeviceFingerprint(String fingerprint) {
    return 'Huella $fingerprint';
  }

  @override
  String serverOnPort(int port) {
    return 'Servidor en el puerto $port';
  }

  @override
  String get serverOff => 'Servidor apagado';

  @override
  String syncLocalOnline(String address, int port) {
    return 'En línea · $address:$port';
  }

  @override
  String get syncLocalWaiting => 'Esperando una dirección de red local';

  @override
  String get syncLocalOffline => 'Sin conexión';

  @override
  String get syncReconnecting => 'Reconectando tras un cambio de red…';

  @override
  String get discoveryUnavailable =>
      'El descubrimiento en red no está disponible. Usa la dirección manualmente.';

  @override
  String get identityFingerprint => 'Huella del certificado';

  @override
  String get manualAddress => 'Dirección del dispositivo';

  @override
  String get manualAddressHint =>
      'Introduce la dirección y el puerto que muestra el otro dispositivo. Úsalo cuando el descubrimiento en red esté bloqueado.';

  @override
  String get hostHint => '192.168.1.100';

  @override
  String get mcpEndpoint => 'Endpoint MCP local';

  @override
  String get mcpEndpointSubtitle => 'Solo lectura por defecto, solo loopback y apagado salvo que lo actives.';

  @override
  String mcpStartFailed(String error) {
    return 'No se pudo iniciar el servidor MCP: $error';
  }

  @override
  String get mcpWriteTools => 'Permitir herramientas de escritura';

  @override
  String get mcpWriteToolsSubtitle => 'Deja que el agente local cree y complete entradas.';

  @override
  String get mcpToken => 'Token de acceso';

  @override
  String get mcpTokenHint => 'Úsalo como Bearer token. Al rotarlo se desconectan los agentes existentes.';

  @override
  String get rotateToken => 'Rotar token';

  @override
  String get copy => 'Copiar';

  @override
  String get copied => 'Copiado.';

  @override
  String get mcpLoopbackHint => 'Escucha solo en 127.0.0.1. El agente debe ejecutarse en esta máquina.';

  @override
  String mcpRunning(int port) {
    return 'Escuchando en 127.0.0.1:$port';
  }

  @override
  String get mcpStopped => 'El endpoint MCP está apagado.';

  @override
  String get search => 'Buscar';

  @override
  String get searchHint => 'Busca entradas, etiquetas';

  @override
  String get searchPrompt => 'Escribe un título, una nota, una etiqueta o un artículo del hogar.';

  @override
  String searchNoResults(String query) {
    return 'Nada coincide con «$query».';
  }

  @override
  String get searchEntries => 'Entradas';

  @override
  String get searchHomeItems => 'Artículos del hogar';

  @override
  String get nextShiftPrefix => 'Próximo: ';

  @override
  String get backupRestoredReminders => 'Los recordatorios se han vuelto a programar.';

  @override
  String get dayView => 'Día';

  @override
  String get shiftTags => 'Etiquetas del trabajo';

  @override
  String get commuteOverride => 'Tiempo de viaje propio';

  @override
  String get windDownOverride => 'Desconexión propia';

  @override
  String get inheritSleepBuffers => 'Déjalo vacío para usar los ajustes de sueño.';

  @override
  String get endDate => 'Termina el';

  @override
  String get multiDayHint => 'Deja la fecha final vacía para un solo día.';

  @override
  String get skipThisOccurrence => 'Omitir esta repetición';

  @override
  String get skippedOccurrences => 'Fechas omitidas';

  @override
  String get recurrenceExceptions => 'Excepciones';

  @override
  String get exportCalendar => 'Exportar calendario (.ics)';

  @override
  String get exportCalendarSubtitle => 'Comparte un archivo de solo lectura. Sin cuenta ni red.';

  @override
  String calendarExported(String path) {
    return 'Calendario exportado a $path';
  }

  @override
  String calendarExportFailed(String error) {
    return 'No se pudo exportar el calendario: $error';
  }

  @override
  String icsUpdated(int count) {
    return '$count actualizadas';
  }

  @override
  String get onlyThisOccurrence => 'Solo esta repetición';

  @override
  String get onlyThisOccurrenceSubtitle => 'Mantén la serie y cambia solo esta fecha.';

  @override
  String get singleDay => 'Un solo día';

  @override
  String get automaticBackups => 'Copias de seguridad locales automáticas';

  @override
  String get automaticBackupsSubtitle =>
      'Una copia JSON diaria en la carpeta de la app. Las copias antiguas se rotan.';

  @override
  String get keepBackups => 'Copias que conservar';

  @override
  String get exportCsv => 'Exportar CSV';

  @override
  String get exportCsvSubtitle => 'Entradas, compras o inventario.';

  @override
  String get importCsv => 'Importar CSV';

  @override
  String get importCsvSubtitle => 'Entradas, compras o inventario.';

  @override
  String get csvEntries => 'Entradas';

  @override
  String get csvShopping => 'Compras';

  @override
  String get csvInventory => 'Inventario';

  @override
  String csvExported(String path) {
    return 'CSV exportado a $path';
  }

  @override
  String csvExportFailed(String error) {
    return 'No se pudo exportar el CSV: $error';
  }

  @override
  String csvImportDone(int imported, int duplicates, int skipped) {
    return '$imported importadas, $duplicates duplicadas, $skipped omitidas';
  }

  @override
  String get csvImportEmpty => 'No hay filas que importar.';

  @override
  String get gymmaneImport => 'Horario de GymMane';

  @override
  String get gymmaneImportSubtitle =>
      'Bloques semanales de gimnasio de solo lectura desde un respaldo JSON de GymMane.';

  @override
  String gymmaneImportDone(int imported, int timed, int allDay, int skipped) {
    return '$imported bloques importados ($timed con hora, $allDay de todo el día), $skipped omitidos.';
  }

  @override
  String gymmaneImportFailed(String error) {
    return 'No se pudo importar GymMane: $error';
  }

  @override
  String get gymmaneImportEmpty => 'El respaldo no contiene un plan semanal.';

  @override
  String get purchaseHistory => 'Historial de compras';

  @override
  String get purchaseHistoryEmpty => 'Aún no hay compras registradas.';

  @override
  String get increaseQuantity => 'Aumentar cantidad';

  @override
  String get decreaseQuantity => 'Reducir cantidad';

  @override
  String lowStockCount(int count) {
    return '$count artículos por debajo de su stock mínimo';
  }

  @override
  String get maintenance => 'Aparatos';

  @override
  String get maintenanceSubtitle => 'Mantenimientos de electrodomésticos, filtros y vehículos.';

  @override
  String get maintenanceDue => 'Vence ahora';

  @override
  String get maintenanceUpcoming => 'Próximas';

  @override
  String get maintenanceNone => 'No hay tareas de mantenimiento.';

  @override
  String maintenanceDone(String date) {
    return 'Hecho. Próxima fecha: $date.';
  }

  @override
  String get clearChecked => 'Vaciar comprados';

  @override
  String get clearCheckedBody => '¿Eliminar todas las líneas compradas? No se puede deshacer.';

  @override
  String get shoppingToBuy => 'Por comprar';

  @override
  String get shoppingBought => 'Comprados';

  @override
  String get shoppingOther => 'Otros';

  @override
  String get moveUp => 'Subir';

  @override
  String get moveDown => 'Bajar';

  @override
  String get complete => 'Completar';

  @override
  String get beforeStart => 'Antes del inicio';

  @override
  String get atTimeSection => 'A una hora';

  @override
  String get addTime => 'Añadir hora';

  @override
  String get customReminderHint =>
      'Una hora personalizada se envía el día de la repetición en la zona horaria del dispositivo.';

  @override
  String get workHours => 'Horario laboral';

  @override
  String get workHoursSubtitle =>
      'Oculta las tareas de Trabajo fuera de este horario. Las fechas límite siguen visibles.';

  @override
  String get quietHours => 'Horas de silencio';

  @override
  String get quietHoursSubtitle => 'Pausa las notificaciones durante esta franja.';

  @override
  String get mcpTools => 'Herramientas MCP';

  @override
  String get mcpToolsHint =>
      'Solo loopback. Initialize devuelve un Mcp-Session-Id; las llamadas posteriores necesitan esa sesión y MCP-Protocol-Version 2025-06-18. Los resultados son JSON. Las escrituras siguen limitadas por el interruptor de arriba.';

  @override
  String get hoursWindow => 'Configurar franja';

  @override
  String get todayTab => 'Hoy';

  @override
  String get planTab => 'Plan';

  @override
  String get statsTab => 'Datos';

  @override
  String get workTab => 'Trabajo';

  @override
  String get homeTab => 'Casa';

  @override
  String get personalTab => 'Personal';

  @override
  String get spacesTab => 'Espacios';

  @override
  String get workSpace => 'Trabajo';

  @override
  String get homeSpace => 'Casa';

  @override
  String get personalSpace => 'Personal';

  @override
  String get jobs => 'Trabajos';

  @override
  String get homes => 'Casas';

  @override
  String get chooseHome => 'Elige una casa';

  @override
  String get peopleAndGroups => 'Personas y grupos';

  @override
  String get projectsSection => 'Proyectos';

  @override
  String get householdSection => 'Hogar';

  @override
  String get tasksSection => 'Tareas';

  @override
  String get habitsSection => 'Hábitos';

  @override
  String get gadgetsSection => 'Aparatos';

  @override
  String get inventorySection => 'Inventario';

  @override
  String get shoppingSection => 'Compra';

  @override
  String get newJob => 'Nuevo trabajo';

  @override
  String get editJob => 'Editar trabajo';

  @override
  String get newHome => 'Nueva casa';

  @override
  String get editHome => 'Editar casa';

  @override
  String get newPerson => 'Nueva persona o grupo';

  @override
  String get editPerson => 'Editar persona o grupo';

  @override
  String get newProject => 'Nuevo proyecto';

  @override
  String get editProject => 'Editar proyecto';

  @override
  String get jobName => 'Nombre del trabajo';

  @override
  String get homeName => 'Nombre de la casa';

  @override
  String get personName => 'Nombre';

  @override
  String get projectName => 'Nombre del proyecto';

  @override
  String get projectDescription => 'Descripción (opcional)';

  @override
  String get name => 'Nombre';

  @override
  String get descriptionOptional => 'Descripción (opcional)';

  @override
  String get icon => 'Icono';

  @override
  String get color => 'Color';

  @override
  String get image => 'Imagen';

  @override
  String get chooseIcon => 'Elegir un icono';

  @override
  String get searchIcons => 'Buscar iconos';

  @override
  String get noIconsFound => 'Ningún icono coincide con la búsqueda.';

  @override
  String get recommendedIcons => 'Sugeridos';

  @override
  String get allIcons => 'Todos los iconos';

  @override
  String get chooseImage => 'Elegir imagen';

  @override
  String get changeImage => 'Cambiar imagen';

  @override
  String get removeImage => 'Quitar imagen';

  @override
  String get imageHintEmpty => 'Añade una foto o mantén el icono.';

  @override
  String get imageHintSet => 'Cambia la foto o quítala.';

  @override
  String get createJob => 'Crear trabajo';

  @override
  String get createHome => 'Crear casa';

  @override
  String get createPerson => 'Crear persona o grupo';

  @override
  String get createProject => 'Crear proyecto';

  @override
  String get noJobs => 'Todavía no hay trabajos.';

  @override
  String get noJobsHint => 'Añade un trabajo para agrupar sus turnos, proyectos y tareas.';

  @override
  String get noHomes => 'Todavía no hay casas.';

  @override
  String get noHomesHint =>
      'Las casas agrupan proyectos y tareas del hogar. El inventario y la compra funcionan sin una.';

  @override
  String get noPeople => 'Todavía no hay personas o grupos.';

  @override
  String get noPeopleHint => 'Usa proyectos para separar el tiempo con cada persona.';

  @override
  String get noProjects => 'Todavía no hay proyectos.';

  @override
  String get noProjectsHint => 'Los proyectos agrupan tareas afines sin crear otro espacio.';

  @override
  String get noHabits => 'Todavía no hay hábitos.';

  @override
  String get noHabitsHint => 'Añade un hábito para seguir una rutina personal.';

  @override
  String get noTasks => 'Aquí todavía no hay nada.';

  @override
  String get noTasksHint => 'Añade una tarea desde esta pantalla o desde Hoy.';

  @override
  String get upcomingTasks => 'Próximas';

  @override
  String get openTasks => 'Tareas abiertas';

  @override
  String get overdueTasks => 'Atrasadas';

  @override
  String get unscheduledTasks => 'Cuando quieras';

  @override
  String taskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tareas',
      one: '1 tarea',
      zero: 'Sin tareas',
    );
    return '$_temp0';
  }

  @override
  String projectCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count proyectos',
      one: '1 proyecto',
      zero: 'Sin proyectos',
    );
    return '$_temp0';
  }

  @override
  String habitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hábitos',
      one: '1 hábito',
      zero: 'Sin hábitos',
    );
    return '$_temp0';
  }

  @override
  String get addTask => 'Añadir una tarea';

  @override
  String addTaskFor(String name) {
    return 'Añadir una tarea para $name';
  }

  @override
  String get jobSummary => 'Turnos, listas y proyectos de trabajo';

  @override
  String get homeSummary => 'Inventario, aparatos y proyectos del hogar';

  @override
  String get personalSummary => 'Proyectos, hábitos y gestiones personales';

  @override
  String get manageJobs => 'Gestionar trabajos';

  @override
  String get manageHomes => 'Gestionar casas';

  @override
  String get managePeople => 'Gestionar personas y grupos';

  @override
  String get noContextsYet => 'Crea uno para empezar.';

  @override
  String get addFirstContext => 'Crear el primero';

  @override
  String get shiftChecklists => 'Listas de turno';

  @override
  String checklistForDay(int day) {
    return 'Lista del día $day';
  }

  @override
  String get allDays => 'Todos los días';

  @override
  String get checklistItemHint => '¿Qué hay que hacer?';

  @override
  String get reorderChecklistHint => 'Arrastra para ordenar. Cada día puede tener una lista distinta.';

  @override
  String get addProject => 'Añadir proyecto';

  @override
  String get addHabit => 'Añadir hábito';

  @override
  String get editHabit => 'Editar hábito';

  @override
  String get deleteHabitQuestion => '¿Eliminar este hábito?';

  @override
  String get deleteHabitBody => 'El hábito y su historial de registros desaparecerán de tu plan.';

  @override
  String get habitName => 'Nombre del hábito';

  @override
  String get habitTargetPeriod => 'Periodo del objetivo';

  @override
  String get targetPerWeek => 'Objetivo semanal';

  @override
  String get targetPerMonth => 'Objetivo mensual';

  @override
  String timesPerWeek(int count) {
    return '$count× por semana';
  }

  @override
  String timesPerMonth(int count) {
    return '$count× al mes';
  }

  @override
  String get increaseTarget => 'Aumentar objetivo';

  @override
  String get decreaseTarget => 'Reducir objetivo';

  @override
  String streakDays(int count) {
    return 'Racha de $count días';
  }

  @override
  String streakWeeks(int count) {
    return 'Racha de $count semanas';
  }

  @override
  String streakMonths(int count) {
    return 'Racha de $count meses';
  }

  @override
  String get thisWeek => 'Esta semana';

  @override
  String get thisMonth => 'Este mes';

  @override
  String get habitHistory => 'Historial';

  @override
  String get habitActiveDays => 'Días activos';

  @override
  String get habitCheckIns => 'Registros';

  @override
  String get habitHistoryHint => 'Los días rellenos están hechos. Los días con borde están programados.';

  @override
  String get habitMonthHistoryHint =>
      'Cada barra es un mes. El número muestra los registros frente al objetivo.';

  @override
  String get markHabitDone => 'Marcar hecho';

  @override
  String get habitDone => 'Hecho hoy';

  @override
  String get logHabitOne => 'Registrar uno';

  @override
  String get undoHabitOne => 'Deshacer uno';

  @override
  String get addGadget => 'Añadir aparato';

  @override
  String get gadgetEdit => 'Editar aparato';

  @override
  String get gadgetIcon => 'Icono';

  @override
  String get gadgetIntervalDays => 'Intervalo (días)';

  @override
  String get gadgetLastServiced => 'Último mantenimiento';

  @override
  String get gadgetNeverServiced => 'Sin mantenimientos';

  @override
  String gadgetLastServicedOn(String date) {
    return 'Último mantenimiento: $date';
  }

  @override
  String gadgetNextDue(String date) {
    return 'Próximo vencimiento: $date';
  }

  @override
  String get clearDate => 'Quitar la fecha';

  @override
  String get clearText => 'Borrar texto';

  @override
  String get gadgetName => 'Nombre del aparato';

  @override
  String get maintenanceIntervalDays => 'Días entre revisiones';

  @override
  String nextDue(String date) {
    return 'Próxima: $date';
  }

  @override
  String deleteContextQuestion(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String get deleteContextBody =>
      'Sus tareas siguen en tu plan pero pierden esta agrupación. Sus turnos, hábitos y vínculos del hogar se eliminan.';

  @override
  String get deleteProjectQuestion => '¿Eliminar este proyecto?';

  @override
  String get deleteProjectBody => 'Las tareas pierden este proyecto pero conservan su espacio y contexto.';

  @override
  String get listView => 'Lista';

  @override
  String get timelineView => 'Horario';

  @override
  String get progressToday => 'Progreso de hoy';

  @override
  String doneOfTotal(int done, int total) {
    return '$done de $total hechas';
  }

  @override
  String get allDone => 'Todo lo de hoy está hecho.';

  @override
  String tasksLeft(int count) {
    return 'Quedan $count para hoy';
  }

  @override
  String get clockIn => 'Fichar entrada';

  @override
  String get clockOut => 'Fichar salida';

  @override
  String get clockedIn => 'En marcha';

  @override
  String get trackedTime => 'Registrado';

  @override
  String trackedTimeValue(String duration) {
    return '$duration registrado';
  }

  @override
  String get deadline => 'Fecha límite';

  @override
  String dueIn(String time) {
    return 'Vence en $time';
  }

  @override
  String get overdue => 'Atrasada';

  @override
  String get anytime => 'Cuando sea';

  @override
  String get dueDate => 'Fecha límite';

  @override
  String get noDueDate => 'Sin fecha límite';

  @override
  String get dueDateHint => 'Opcional. La fecha de arriba es cuándo quieres verla; esta es cuándo vence.';

  @override
  String get dueToday => 'Vence hoy';

  @override
  String get dueTomorrow => 'Vence mañana';

  @override
  String dueOnDate(String date) {
    return 'Vence el $date';
  }

  @override
  String get endsToday => 'Termina hoy';

  @override
  String endsOnDate(String date) {
    return 'Termina el $date';
  }

  @override
  String dueAtTime(String time) {
    return 'Vence a las $time';
  }

  @override
  String dueTodayCount(int count) {
    return 'Para hoy: $count';
  }

  @override
  String get priority => 'Prioridad';

  @override
  String get priorityNone => 'Sin prioridad';

  @override
  String get priorityLow => 'Baja';

  @override
  String get priorityMedium => 'Media';

  @override
  String get priorityHigh => 'Alta';

  @override
  String get completeTask => 'Completar tarea';

  @override
  String get reopenTask => 'Reabrir';

  @override
  String get plan => 'Plan';

  @override
  String get month => 'Mes';

  @override
  String get day => 'Día';

  @override
  String get collapseCalendar => 'Contraer calendario';

  @override
  String get expandCalendar => 'Expandir calendario';

  @override
  String get desktopWeekHint =>
      'Arrastra los bloques para moverlos, el borde inferior para cambiar la duración o un hueco vacío para crear.';

  @override
  String createEntryAt(String time) {
    return 'Crear a las $time';
  }

  @override
  String get entryMoved => 'Entrada movida.';

  @override
  String couldNotMoveEntry(String error) {
    return 'No se pudo mover la entrada: $error';
  }

  @override
  String get stats => 'Estadísticas';

  @override
  String get overview => 'Resumen';

  @override
  String get completionRate => 'Tasa de finalización';

  @override
  String get tasksCompleted => 'Tareas completadas';

  @override
  String get overdueDeadlines => 'Fechas límite atrasadas';

  @override
  String get byGroup => 'Por grupo';

  @override
  String get bySpace => 'Por espacio';

  @override
  String get byProject => 'Por proyecto';

  @override
  String get byDay => 'Por día';

  @override
  String get noDataInRange => 'No hay datos en este periodo.';

  @override
  String get habitConsistency => 'Constancia de hábitos';

  @override
  String get rangeWeek => 'Semana';

  @override
  String get rangeMonth => 'Mes';

  @override
  String get rangeQuarter => 'Trimestre';

  @override
  String get rangeYear => 'Año';

  @override
  String get previousPeriod => 'Periodo anterior';

  @override
  String get nextPeriod => 'Periodo siguiente';

  @override
  String get allActivities => 'Todas las actividades';

  @override
  String get activities => 'Actividades';

  @override
  String get noActivitiesInRange => 'No hay actividades en este rango.';

  @override
  String get reportFilters => 'Filtros del informe';

  @override
  String get reportFiltersSubtitle =>
      'Limita actividades, tiempo registrado y exportaciones a los grupos que elijas.';

  @override
  String get filterSpaces => 'Espacios';

  @override
  String get filterJobs => 'Trabajos';

  @override
  String get filterPeople => 'Personas';

  @override
  String get filterHome => 'Casa';

  @override
  String get filterProjects => 'Proyectos';

  @override
  String get filterClearAll => 'Limpiar todo';

  @override
  String get filterApply => 'Aplicar filtros';

  @override
  String get statsOpen => 'Abrir estadísticas';

  @override
  String get statsOpenSubtitle => 'Gráficas, desgloses y exportación de informes';

  @override
  String get statsInMobileTabs => 'Mostrar Estadísticas en la barra inferior móvil';

  @override
  String get statsInMobileTabsSubtitle =>
      'Añade la pestaña Estadísticas al diseño móvil en cualquier dispositivo.';

  @override
  String get statsSectionSubtitle => 'Estadísticas, informes y pestaña móvil';

  @override
  String get exportReport => 'Exportar informe';

  @override
  String get exportSummaryReport => 'Informe resumido (PDF)';

  @override
  String get exportSummaryCsv => 'Resumen (CSV)';

  @override
  String get exportDetailedCsv => 'Detalle (CSV)';

  @override
  String get exportDetailedReport => 'Informe detallado (PDF)';

  @override
  String get exportReportCsv => 'Informe (CSV)';

  @override
  String get reportExported => 'Informe guardado.';

  @override
  String reportFailed(String error) {
    return 'No se pudo exportar el informe: $error';
  }

  @override
  String get totalTracked => 'Total registrado';

  @override
  String get shiftHours => 'Horas de turno';

  @override
  String get shiftHoursHint => 'Turnos programados en este rango. No cuentan como tiempo registrado.';

  @override
  String get shareOfTotal => 'Porcentaje';

  @override
  String get noTrackedTime => 'No hay tiempo registrado en este rango.';

  @override
  String get completed => 'Completadas';

  @override
  String get openLabel => 'Abiertas';

  @override
  String get deadlineLoad => 'Fechas límite';

  @override
  String get settingsSearch => 'Buscar ajustes';

  @override
  String get generalSection => 'General';

  @override
  String get noSettingsFound => 'Ningún ajuste coincide con la búsqueda.';

  @override
  String get appearanceSubtitle => 'Tema, color, fondo y tamaño del texto';

  @override
  String get preferencesSubtitle => 'Idioma, fechas, horarios y recordatorios';

  @override
  String get dataSubtitle => 'Copias, calendarios, CSV y datos locales';

  @override
  String get onlineSubtitle => 'Emparejar dispositivos y ejecutar el MCP local';

  @override
  String get themeAero => 'Aero';

  @override
  String get colorScheme => 'Esquema de color';

  @override
  String get schemeSage => 'Salvia';

  @override
  String get schemeOcean => 'Océano';

  @override
  String get schemeSunset => 'Atardecer';

  @override
  String get schemeViolet => 'Violeta';

  @override
  String get schemeMono => 'Monocromo';

  @override
  String get background => 'Fondo';

  @override
  String get backgroundDots => 'Puntos';

  @override
  String get backgroundGrid => 'Cuadrícula';

  @override
  String get backgroundOled => 'Negro OLED';

  @override
  String get backgroundPlain => 'Liso';

  @override
  String get backgroundCustom => 'Personalizado';

  @override
  String get customBackgroundColor => 'Color personalizado';

  @override
  String get textSize => 'Tamaño del texto';

  @override
  String get textSmall => 'Pequeño';

  @override
  String get textDefault => 'Predeterminado';

  @override
  String get textLarge => 'Grande';

  @override
  String get textExtraLarge => 'Muy grande';

  @override
  String get navigationSide => 'Lado de la navegación';

  @override
  String get navLeft => 'Izquierda';

  @override
  String get navRight => 'Derecha';

  @override
  String get dateFormatLabel => 'Formato de fecha';

  @override
  String get dateFormatSystem => 'Sistema';

  @override
  String get dateFormatDmy => 'Día / mes / año';

  @override
  String get dateFormatMdy => 'Mes / día / año';

  @override
  String get dateFormatYmd => 'Año / mes / día';

  @override
  String get performanceMode => 'Modo rendimiento';

  @override
  String get performanceModeSubtitle => 'Reduce desenfoque, sombras y animaciones largas.';

  @override
  String get preferencesSection => 'Preferencias';

  @override
  String get dataSection => 'Datos y copias';

  @override
  String get onlineSection => 'Funciones en línea';

  @override
  String get onlineEnable => 'Activar funciones en línea';

  @override
  String get onlineEnableSubtitle =>
      'Interruptor principal de la sincronización LAN, el MCP local y las cotizaciones. Desactivado por defecto; el planificador funciona sin ellas.';

  @override
  String get devicesAndSync => 'Dispositivos y sincronización';

  @override
  String get devicesAndSyncSubtitle => 'Busca dispositivos en esta red y empareja.';

  @override
  String get mcpServer => 'Servidor MCP';

  @override
  String get mcpPort => 'Puerto';

  @override
  String get mcpPortHint => 'Puerto local entre 1024 y 65535.';

  @override
  String get applyPort => 'Aplicar puerto';

  @override
  String portSaved(int port) {
    return 'El endpoint MCP ahora usa el puerto $port.';
  }

  @override
  String mcpPortUnavailable(int port) {
    return 'No se pudo usar el puerto $port. Puede que ya esté en uso.';
  }

  @override
  String get deleteAllData => 'Eliminar todos los datos';

  @override
  String get deleteAllDataSubtitle =>
      'Quita el plan, dispositivos, enlaces de copia y ajustes de este dispositivo.';

  @override
  String get deleteAllDataQuestion => '¿Eliminar todos los datos locales?';

  @override
  String get deleteAllDataBody => 'No se puede deshacer. Los archivos exportados no se borran.';

  @override
  String get dataDeleted => 'Datos locales eliminados.';

  @override
  String get dataDeleteFailed => 'No se pudieron eliminar los datos locales. No se borró nada.';

  @override
  String get dataDeleteIncomplete =>
      'Se eliminó el plan, pero algunos archivos multimedia o copias automáticas no se pudieron borrar. Revisa los permisos de almacenamiento y bórralos desde la carpeta de datos de la app.';

  @override
  String get nearbyDevices => 'Dispositivos cercanos';

  @override
  String get scanningDevices => 'Buscando dispositivos Sundial en esta red…';

  @override
  String get searchingNearbyHint =>
      'Mantén ambos dispositivos en la misma red. También puedes introducir la dirección manualmente.';

  @override
  String get noNearbyDevices =>
      'No se han encontrado dispositivos Sundial. Asegúrate de que el otro dispositivo tiene las funciones en línea activadas.';

  @override
  String pairWithDevice(String name) {
    return 'Emparejar con $name';
  }

  @override
  String get pairCode => 'Código de emparejamiento';

  @override
  String get pairCodeHint => 'Introduce el código de seis dígitos del otro dispositivo.';

  @override
  String pairingWith(String name) {
    return 'Emparejando con $name';
  }

  @override
  String get sendPairingRequest => 'Enviar solicitud de emparejamiento';

  @override
  String get sendPairingRequestHint =>
      'El otro dispositivo muestra una tarjeta de aprobación. Apruébala allí con el PIN de ese dispositivo.';

  @override
  String waitingForApproval(String name) {
    return 'Esperando aprobación en $name…';
  }

  @override
  String get pairingRequestTitle => 'Solicitud de emparejamiento';

  @override
  String pairingRequestBody(String name, String username) {
    return '$name ($username) quiere emparejarse con este dispositivo.';
  }

  @override
  String get pairingRequestCode => 'Compara este código de verificación en ambos dispositivos';

  @override
  String get pairingRequestCodeHint =>
      'Ambos dispositivos deben mostrar el mismo código. Solo aprueba si empezaste el emparejamiento aquí. El PIN nunca se envía.';

  @override
  String get pairingRequestFingerprint => 'Huella del certificado';

  @override
  String get pairingLocalFingerprint => 'Huella del certificado de este dispositivo';

  @override
  String get pairingOtherFingerprint => 'Huella del certificado del otro dispositivo';

  @override
  String get pairingPlanSame => 'Ambos dispositivos usan el mismo plan.';

  @override
  String get pairingPlanDifferent =>
      'Estos dispositivos tienen planes distintos. El emparejamiento guarda el vínculo; la sincronización completa pedirá qué plan conservar.';

  @override
  String get pairingApproved => 'Emparejamiento aprobado';

  @override
  String pairingApprovedHint(String name) {
    return 'Termina la solicitud en $name. Se conectará por su cuenta.';
  }

  @override
  String get pairingApprovePinHint => 'Tu PIN aprueba esta solicitud localmente.';

  @override
  String get pairingRequestRejected => 'El otro dispositivo rechazó la solicitud.';

  @override
  String get pairingRequestExpired =>
      'La solicitud ha caducado. Abre Sundial en el otro dispositivo y envíala otra vez.';

  @override
  String get pairingFailedGeneric => 'El emparejamiento no terminó. Inténtalo de nuevo.';

  @override
  String get invalidHostPort => 'Introduce una dirección y un puerto válidos.';

  @override
  String get approve => 'Aprobar';

  @override
  String get reject => 'Rechazar';

  @override
  String get back => 'Atrás';

  @override
  String get tryAgain => 'Reintentar';

  @override
  String get syncExplainer =>
      'Sundial encuentra tus otros dispositivos en la red local. El emparejamiento guarda una clave compartida una sola vez, así que cambiar de red o de IP no rompe el vínculo. Los cambios se replican directamente por la LAN; al emparejar por primera vez eliges qué plan se conserva.';

  @override
  String get pairSuccess => 'Dispositivo emparejado.';

  @override
  String pairFailed(String error) {
    return 'No se pudo emparejar: $error';
  }

  @override
  String get timing => 'Horario';

  @override
  String get timingScheduled => 'Programada';

  @override
  String get timingClockIn => 'Fichar';

  @override
  String get timingDeadline => 'Fecha límite';

  @override
  String get timingAnytime => 'Cuando sea';

  @override
  String get timingScheduledHint => 'Empieza y termina a una hora fija.';

  @override
  String get timingClockInHint => 'Ficha al empezar; fichar salida pausa y conserva el tiempo registrado.';

  @override
  String get timingDeadlineHint => 'Puede hacerse en cualquier momento hasta la fecha límite.';

  @override
  String get timingAnytimeHint => 'Sin hora fija. Complétala cuando esté.';

  @override
  String get context => 'Trabajo, casa o persona';

  @override
  String get noContext => 'Sin trabajo, casa o persona';

  @override
  String get noProject => 'Sin proyecto';

  @override
  String get project => 'Proyecto';

  @override
  String get categories => 'Categorías';

  @override
  String get addCategory => 'Añadir categoría';

  @override
  String get editCategory => 'Editar categoría';

  @override
  String get categoryName => 'Nombre de la categoría';

  @override
  String get noCategories => 'Todavía no hay categorías.';

  @override
  String get stickerImage => 'Imagen';

  @override
  String get pickImage => 'Elegir una imagen';

  @override
  String get zoomHint => 'Pellizca o desplaza para ampliar y arrastra para encuadrar el cuadrado.';

  @override
  String get tolerance => 'Tolerancia del fondo';

  @override
  String get outline => 'Borde blanco de pegatina';

  @override
  String get outlineWidth => 'Grosor del borde';

  @override
  String get reset => 'Restablecer';

  @override
  String get useImage => 'Usar imagen';

  @override
  String get noImage => 'No hay imagen seleccionada.';

  @override
  String get imageError => 'No se pudo cargar la imagen.';

  @override
  String get choosePhotoOrIcon => 'Elige una foto o usa un icono';

  @override
  String get mediaHint => 'Recorta la imagen, quita un fondo liso y añade un borde blanco de pegatina.';

  @override
  String get soundSection => 'Sonido';

  @override
  String get interactionSounds => 'Sonidos de interacción';

  @override
  String get interactionSoundsSubtitle =>
      'Tonos breves y suaves al tocar, cambiar de pestaña, completar, marcar listas y usar temporizadores. Apagados por defecto.';

  @override
  String get soundPackLabel => 'Paquete de sonidos';

  @override
  String get soundPackSoft => 'Suave';

  @override
  String get soundPackAero => 'Aero';

  @override
  String get soundPackLiquid => 'Liquid';

  @override
  String get previewSound => 'Escuchar';

  @override
  String get soundLibrary => 'Biblioteca de sonidos';

  @override
  String get soundLibrarySubtitle => 'Escucha cada sonido del paquete actual.';

  @override
  String get soundGroupNavigation => 'Navegación';

  @override
  String get soundGroupToggles => 'Interruptores';

  @override
  String get soundGroupCompletion => 'Completar';

  @override
  String get soundGroupTimers => 'Temporizadores';

  @override
  String get soundGroupSystem => 'Avisos';

  @override
  String get soundTap => 'Toque';

  @override
  String get soundNavigate => 'Cambio de pestaña';

  @override
  String get soundOpen => 'Abrir';

  @override
  String get soundBack => 'Atrás';

  @override
  String get soundSelect => 'Elegir';

  @override
  String get soundToggleOn => 'Activar';

  @override
  String get soundToggleOff => 'Desactivar';

  @override
  String get soundComplete => 'Tarea completada';

  @override
  String get soundUncomplete => 'Reabrir tarea';

  @override
  String get soundCheck => 'Marcar';

  @override
  String get soundUncheck => 'Desmarcar';

  @override
  String get soundConfirm => 'Guardar';

  @override
  String get soundRemove => 'Eliminar';

  @override
  String get soundStart => 'Iniciar temporizador';

  @override
  String get soundPause => 'Pausar temporizador';

  @override
  String get soundFinish => 'Terminar temporizador';

  @override
  String get soundError => 'Error';

  @override
  String get alarmSounds => 'Sonidos de alarma';

  @override
  String get alarmSoundsSubtitle => 'Se usan en los recordatorios programados.';

  @override
  String get alarmSoundSoft => 'Suave';

  @override
  String get alarmSoundChime => 'Campana';

  @override
  String get alarmSoundBright => 'Brillante';

  @override
  String get timezoneSubtitle => 'Zona de las nuevas entradas con hora. Se muestra en la del dispositivo.';

  @override
  String get timezoneDevice => 'Zona del dispositivo';

  @override
  String get timezoneSearch => 'Buscar ciudad o región';

  @override
  String get timezoneUseDevice => 'Usar la zona del dispositivo';

  @override
  String get planningTimeZone => 'Zona de planificación';

  @override
  String get repeatEnds => 'Termina';

  @override
  String get repeatEndsNever => 'Nunca';

  @override
  String get repeatEndsOnDate => 'En una fecha';

  @override
  String get repeatEndsAfter => 'Después de';

  @override
  String repeatOccurrences(int count) {
    return '$count veces';
  }

  @override
  String get repeatEvery => 'Cada';

  @override
  String get repeatUnitDays => 'días';

  @override
  String get repeatUnitWeeks => 'semanas';

  @override
  String get repeatUnitMonths => 'meses';

  @override
  String get repeatUnitYears => 'años';

  @override
  String get repeatOnDays => 'Repetir los días';

  @override
  String get repeatMonthlyMode => 'Patrón mensual';

  @override
  String get repeatMonthlyDay => 'Día del mes';

  @override
  String get repeatMonthlyOrdinal => 'Posición del día';

  @override
  String get repeatOrdinalFirst => 'Primer';

  @override
  String get repeatOrdinalSecond => 'Segundo';

  @override
  String get repeatOrdinalThird => 'Tercer';

  @override
  String get repeatOrdinalFourth => 'Cuarto';

  @override
  String get repeatOrdinalLast => 'Último';

  @override
  String get repeatEndDate => 'Fecha de fin';

  @override
  String get repeatSummaryNever => 'No se repite';

  @override
  String get clearStart => 'Quitar la hora de inicio';

  @override
  String get clearEnd => 'Quitar la hora de fin';

  @override
  String get clearTime => 'Quitar la hora';

  @override
  String get time => 'Hora';

  @override
  String get setTime => 'Establecer';

  @override
  String get timeFieldInvalid => 'Escribe una hora como 9:30 o 21:30.';

  @override
  String get noTime => 'Sin hora';

  @override
  String get pauseTask => 'Pausar';

  @override
  String get resumeTask => 'Reanudar';

  @override
  String get finishTask => 'Terminar';

  @override
  String get paused => 'En pausa';

  @override
  String sessionsTracked(int count) {
    return '$count sesiones';
  }

  @override
  String get sessionsTrackedOne => '1 sesión';

  @override
  String get trackedSessions => 'Sesiones registradas';

  @override
  String get noTrackedSessions => 'Aún no hay sesiones registradas.';

  @override
  String get editSession => 'Editar sesión';

  @override
  String get deleteSession => 'Eliminar sesión';

  @override
  String get sessionDeleted => 'Sesión eliminada.';

  @override
  String get sessionRunning => 'En curso';

  @override
  String get sessionEdited => 'Editada';

  @override
  String get sessionEndBeforeStart => 'El fin debe ser posterior al inicio.';

  @override
  String get sessionStartInFuture => 'El inicio no puede estar en el futuro.';

  @override
  String get sessionEndInFuture => 'El fin no puede estar en el futuro.';

  @override
  String get sessionSaveFailed => 'No se pudo guardar la sesión.';

  @override
  String finishDecisionTitle(String title) {
    return '¿Completar \"$title\"?';
  }

  @override
  String get finishDecisionBody => 'El cronómetro sigue hasta que elijas.';

  @override
  String get finishAndComplete => 'Terminar y completar';

  @override
  String get finishKeepOpen => 'Terminar y dejarla abierta';

  @override
  String get finishRemember => 'Recordar mi elección';

  @override
  String get finishCompleted => 'Terminada y completada.';

  @override
  String get finishKeptOpen => 'Terminada. La tarea sigue abierta.';

  @override
  String get doneToday => 'Hechas hoy';

  @override
  String completedAt(String date) {
    return 'Completada $date';
  }

  @override
  String get timeTrackingSection => 'Registro de tiempo';

  @override
  String get settingsTimerFinish => 'Terminar un cronómetro';

  @override
  String get settingsTimerFinishHint => 'Preguntar cada vez, completar la tarea o dejarla abierta.';

  @override
  String get finishBehaviorAsk => 'Preguntar';

  @override
  String get finishBehaviorComplete => 'Completar';

  @override
  String get finishBehaviorKeepOpen => 'Dejar abierta';

  @override
  String get settingsTimerGuard => 'Aviso de cronómetro largo';

  @override
  String get settingsTimerGuardHint =>
      'Avisa cuando una sesión en marcha pase de este límite. 0 lo desactiva.';

  @override
  String settingsRunawayHours(int hours) {
    return 'Avisar a las $hours h';
  }

  @override
  String get settingsAutoPause => 'Pausar a medianoche';

  @override
  String get settingsAutoPauseHint =>
      'Detiene las sesiones en marcha al cambiar el día para que un cronómetro olvidado no sume un día entero.';

  @override
  String runawayTimerTitle(String title) {
    return '¿Sigues con $title?';
  }

  @override
  String runawayTimerBody(int hours) {
    return 'El cronómetro lleva $hours horas funcionando.';
  }

  @override
  String recurrenceUntil(Object date) {
    return 'hasta el $date';
  }

  @override
  String get homeInventoryEmptyBody => 'Empieza con el catálogo del hogar o crea algo personalizado.';

  @override
  String get addInventoryItem => 'Añadir al inventario';

  @override
  String get browseHouseholdCatalog => 'Ver el catálogo del hogar';

  @override
  String get householdCatalog => 'Catálogo del hogar';

  @override
  String get catalogSubtitle => 'Artículos comunes con valores sensatos por defecto.';

  @override
  String get catalogSearchHint => 'Busca aceite de oliva, papel higiénico, café…';

  @override
  String get catalogNoResults => 'Ningún artículo del catálogo coincide.';

  @override
  String get catalogInInventory => 'En el inventario';

  @override
  String get catalogAddItem => 'Añadir';

  @override
  String get createCustomItem => 'Crear un artículo personalizado';

  @override
  String get createCustomHint => 'Algo que no está en el catálogo.';

  @override
  String get inventorySearch => 'Buscar en el inventario';

  @override
  String get inventoryFilterAll => 'Todo';

  @override
  String get inventoryFilterLow => 'Stock bajo';

  @override
  String get inventoryFilterExpiring => 'Caduca pronto';

  @override
  String get inventoryNoMatches => 'Ningún artículo coincide con estos filtros.';

  @override
  String get uncategorized => 'Sin categoría';

  @override
  String productsCount(int count) {
    return '$count productos';
  }

  @override
  String get productsCountOne => '1 producto';

  @override
  String showMoreCount(int count) {
    return 'Mostrar $count más';
  }

  @override
  String variantsCount(int count) {
    return '$count tamaños';
  }

  @override
  String get variantsCountOne => '1 tamaño';

  @override
  String get lowStockItems => 'Stock bajo';

  @override
  String get expiringItems => 'Caduca pronto';

  @override
  String get expiredItems => 'Caducado';

  @override
  String expiresOn(String date) {
    return 'Caduca el $date';
  }

  @override
  String get expiresAtLabel => 'Fecha de caducidad';

  @override
  String get noExpiry => 'Sin caducidad';

  @override
  String get expiresToday => 'Caduca hoy';

  @override
  String expiredOn(String date) {
    return 'Caducó el $date';
  }

  @override
  String get minimumStock => 'Stock mínimo';

  @override
  String minStockValue(String quantity) {
    return 'Mín. $quantity';
  }

  @override
  String get packSize => 'Tamaño / formato';

  @override
  String get packSizeHint => 'p. ej. botella de 20 L, bolsa de 1 kg';

  @override
  String get packSizeRequired => 'Dale un formato a este tamaño, por ejemplo 20 L o 1 kg.';

  @override
  String get description => 'Descripción';

  @override
  String get locations => 'Ubicaciones';

  @override
  String get addAnotherSize => 'Añadir otro tamaño';

  @override
  String get editProduct => 'Editar producto';

  @override
  String get variantEditHint =>
      'Los cambios se aplican solo a este tamaño. Abre el producto para renombrar todos los tamaños.';

  @override
  String get archiveProductQuestion => '¿Quitar este producto?';

  @override
  String get archiveProductBody =>
      'Todos los tamaños salen del inventario, pero siguen en las copias de seguridad.';

  @override
  String get archiveVariantQuestion => '¿Quitar este tamaño?';

  @override
  String get archiveVariantBody => 'Este tamaño sale del inventario. Los demás se quedan.';

  @override
  String get inventorySetup => 'Configuración del inventario';

  @override
  String get inventorySetupSubtitle => 'Categorías, ubicaciones y unidades';

  @override
  String get manageInventorySetup => 'Gestionar categorías, ubicaciones y unidades';

  @override
  String get manageCategories => 'Categorías';

  @override
  String get manageLocations => 'Ubicaciones';

  @override
  String get manageUnits => 'Unidades';

  @override
  String get newCategory => 'Nueva categoría';

  @override
  String get newLocation => 'Nueva ubicación';

  @override
  String get editLocation => 'Editar ubicación';

  @override
  String get newUnit => 'Nueva unidad';

  @override
  String get editUnit => 'Editar unidad';

  @override
  String get noLocations => 'Todavía no hay ubicaciones.';

  @override
  String get noUnits => 'Todavía no hay unidades.';

  @override
  String get duplicateName => 'Ese nombre ya está en uso.';

  @override
  String get categoryManagerSubtitle => 'Dale a cada tipo de artículo un color y un icono.';

  @override
  String get locationManagerSubtitle => 'Dónde viven las cosas dentro y fuera de casa.';

  @override
  String get unitManagerSubtitle => 'Cómo cuentas, pesas o mides el stock.';

  @override
  String get categoryNameLabel => 'Nombre de la categoría';

  @override
  String get locationName => 'Nombre de la ubicación';

  @override
  String get unitName => 'Nombre de la unidad';

  @override
  String get unitSymbol => 'Forma corta';

  @override
  String get unitKind => 'Tipo de unidad';

  @override
  String get unitKindCount => 'Cuenta';

  @override
  String get unitKindWeight => 'Peso';

  @override
  String get unitKindVolume => 'Volumen';

  @override
  String get unitKindLength => 'Longitud';

  @override
  String get unitKindOther => 'Otro';

  @override
  String get deleteCategoryQuestion => '¿Eliminar esta categoría?';

  @override
  String get deleteCategoryBody => 'Los artículos conservan su categoría de texto hasta que los edites.';

  @override
  String get deleteLocationQuestion => '¿Eliminar esta ubicación?';

  @override
  String get deleteLocationBody => 'Se quita de todos los artículos que la usan.';

  @override
  String get deleteUnitQuestion => '¿Eliminar esta unidad?';

  @override
  String get deleteUnitBody => 'Los artículos conservan el texto de la unidad hasta que los edites.';

  @override
  String inStockCount(String count) {
    return '$count en stock';
  }

  @override
  String get shoppingListEmptyBody => 'Añade un artículo o deja que el inventario sugiera lo que falta.';

  @override
  String couldNotLoadHome(Object error) {
    return 'No se pudieron cargar los datos del hogar: $error';
  }

  @override
  String get stockSuggestions => 'Sugerencias de stock';

  @override
  String get stockSuggestionsBody => 'Desde tu inventario, listas para añadir.';

  @override
  String get addAllSuggestions => 'Añadir todo';

  @override
  String suggestionLowStock(String quantity) {
    return 'Stock bajo · comprar $quantity';
  }

  @override
  String get suggestionOutOfStock => 'Sin stock';

  @override
  String get suggestionExpired => 'Caducado · reponer';

  @override
  String get suggestionAlreadyListed => 'En la lista';

  @override
  String get addSuggestion => 'Añadir';

  @override
  String get shoppingSearch => 'Buscar en la lista';

  @override
  String get shoppingOneOff => 'Compra puntual';

  @override
  String get shoppingOneOffHint => 'Algo que no guardas en el inventario.';

  @override
  String get shoppingAddHint => '¿Qué necesitas comprar?';

  @override
  String get linkedInventory => 'Inventario';

  @override
  String linkedTo(String name) {
    return 'Vinculado a $name';
  }

  @override
  String get restocksInventory => 'Repone inventario';

  @override
  String addedToInventory(String quantity, String name) {
    return 'Se añadieron $quantity a $name.';
  }

  @override
  String get shoppingItemCategory => 'Categoría';

  @override
  String get shoppingItemQuantity => 'Cantidad';

  @override
  String get shoppingItemUnit => 'Unidad';

  @override
  String get shoppingItemPack => 'Tamaño / formato';

  @override
  String shoppingItemsCount(int count) {
    return '$count artículos';
  }

  @override
  String get shoppingItemsCountOne => '1 artículo';

  @override
  String get noShoppingSuggestions => 'No hay nada que reponer.';

  @override
  String get markBought => 'Marcar comprado';

  @override
  String get markNotBought => 'Marcar no comprado';

  @override
  String get gadgetsEmpty => 'Todavía no hay aparatos.';

  @override
  String get gadgetsEmptyBody =>
      'Controla el aire acondicionado, el depósito de agua, la caldera, el coche y todo lo que necesite servicio.';

  @override
  String get gadgetAll => 'Todos los aparatos';

  @override
  String gadgetEveryDays(int count) {
    return 'Cada $count días';
  }

  @override
  String get gadgetDueToday => 'Toca hoy';

  @override
  String gadgetDueIn(int count) {
    return 'Toca en $count días';
  }

  @override
  String gadgetOverdueBy(int count) {
    return 'Atrasado $count días';
  }

  @override
  String get gadgetNoTime => 'Todo el día';

  @override
  String gadgetTimeRange(String start, String end) {
    return '$start–$end';
  }

  @override
  String get logService => 'Registrar servicio';

  @override
  String get logServiceTitle => 'Registrar servicio';

  @override
  String get serviceDate => 'Fecha del servicio';

  @override
  String get serviceNote => '¿Qué se hizo?';

  @override
  String get serviceNoteHint => 'Notas opcionales para el historial';

  @override
  String serviceLogged(String date) {
    return 'Servicio registrado. Próximo: $date.';
  }

  @override
  String get couldNotLogService =>
      'No se pudo registrar el servicio. Revisa el aparato e inténtalo de nuevo.';

  @override
  String get couldNotReschedule => 'No se pudo reprogramar. Puede que el aparato haya cambiado.';

  @override
  String get serviceHistory => 'Historial de servicios';

  @override
  String get serviceHistoryEmpty => 'Todavía no hay servicios registrados.';

  @override
  String serviceHistoryNext(String date) {
    return 'Próximo: $date';
  }

  @override
  String get reschedule => 'Reprogramar';

  @override
  String get rescheduleMaintenance => 'Reprogramar mantenimiento';

  @override
  String get rescheduleBody => 'Mueve la próxima fecha sin registrar un servicio.';

  @override
  String get newDueDate => 'Nueva fecha';

  @override
  String rescheduled(String date) {
    return 'Próximo: $date.';
  }

  @override
  String get addCalendarEvent => 'Añadir al calendario';

  @override
  String get addCalendarEventBody =>
      'Registra el servicio como un evento completado con un bloque de tiempo.';

  @override
  String get serviceAt => 'Hora del servicio';

  @override
  String get duration => 'Duración';

  @override
  String durationMinutes(int count) {
    return '$count min';
  }

  @override
  String durationHours(int count) {
    return '$count h';
  }

  @override
  String get durationCustom => 'Personalizada';

  @override
  String get durationMinutesLabel => 'Minutos';

  @override
  String get blockCalendar => 'Mostrar en el calendario';

  @override
  String get blockCalendarBody => 'Reserva un bloque de tiempo en la fecha de vencimiento.';

  @override
  String serviceEventTitle(String name) {
    return 'Servicio de $name';
  }

  @override
  String get developerSection => 'Desarrollador';

  @override
  String get developerSubtitle => 'Herramientas de diagnóstico y registros locales';

  @override
  String get developerOptions => 'Activar opciones de desarrollador';

  @override
  String get developerOptionsSubtitle =>
      'Muestra herramientas de diagnóstico como el registro de sincronización.';

  @override
  String get syncDebugLog => 'Registro de sincronización';

  @override
  String get syncDebugLogSubtitle => 'Inspecciona cambios HLC por campo, versiones y cursores de pares.';

  @override
  String get syncDebugTitle => 'Depuración de sincronización';

  @override
  String get syncDebugSubtitle => 'Registro local de fusiones HLC de este dispositivo.';

  @override
  String get syncDebugExplainer =>
      'Cada edición local añade un cambio con el HLC de cada grupo de campos modificado. Las aplicaciones remotas actualizan las versiones de campos, pero nunca añaden cambios aquí.';

  @override
  String get syncDebugLocalState => 'Estado de sincronización local';

  @override
  String get syncDebugChanges => 'Cambios';

  @override
  String get syncDebugFields => 'Campos';

  @override
  String get syncDebugFieldVersions => 'Versiones de campos';

  @override
  String get syncDebugTombstones => 'Borrados';

  @override
  String get syncDebugPeers => 'Pares';

  @override
  String get syncDebugRefresh => 'Actualizar registro';

  @override
  String get syncDebugCopy => 'Copiar registro';

  @override
  String get syncDebugCopied => 'Registro de sincronización copiado.';

  @override
  String get syncDebugCopyChange => 'Copiar cambio';

  @override
  String get syncDebugCopiedChange => 'Cambio copiado.';

  @override
  String get syncDebugFilter => 'Filtrar entidad, fila, campo o valor';

  @override
  String syncDebugShowing(int shown, int total) {
    return 'Mostrando $shown de $total';
  }

  @override
  String get syncDebugNoChanges => 'Aún no hay cambios locales.';

  @override
  String get syncDebugNoFields => 'Aún no hay versiones de campos.';

  @override
  String get syncDebugNoTombstones => 'No hay marcas de borrado.';

  @override
  String get syncDebugNoPeers => 'Aún no hay cursores de pares.';

  @override
  String get syncDebugNoMatches => 'Nada coincide con ese filtro.';

  @override
  String get syncDebugNode => 'Nodo';

  @override
  String get syncDebugDataset => 'Dataset';

  @override
  String get syncDebugEpoch => 'Época';

  @override
  String get syncDebugClock => 'Reloj HLC';

  @override
  String get syncDebugUpsert => 'Upsert';

  @override
  String get syncDebugDelete => 'Borrado';

  @override
  String syncDebugFieldsChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count campos', one: '1 campo');
    return '$_temp0';
  }

  @override
  String get syncDebugTombstone => 'Marca de borrado';

  @override
  String get syncDebugRowPayload => 'Contenido de la fila';

  @override
  String get syncDebugCursor => 'Cursor';

  @override
  String get syncDebugLastSynced => 'Última sincronización';

  @override
  String get syncDebugPeerError => 'Error';

  @override
  String get syncDebugUpdated => 'Actualizado';

  @override
  String get saveSettings => 'Guardar';

  @override
  String get journalTab => 'Diario';

  @override
  String get journalHeadline => 'Recuerdos';

  @override
  String get journalSubtitle => 'Pequeñas cosas que merece la pena recordar.';

  @override
  String get journalTimeline => 'Cronología';

  @override
  String get journalInsights => 'Análisis';

  @override
  String get journalQuickHint => '¿Qué ha pasado hoy?';

  @override
  String get journalQuickAdd => 'Guardar recuerdo';

  @override
  String get journalAddMemory => 'Añadir un recuerdo';

  @override
  String get journalEditMemory => 'Editar recuerdo';

  @override
  String get journalEmptyTitle => 'Aún no hay recuerdos.';

  @override
  String get journalEmptyBody => 'Apunta algo pequeño. Tu yo del futuro lo agradecerá.';

  @override
  String get journalOnThisDay => 'Tal día como hoy';

  @override
  String get journalRandomMemory => 'Sorpréndeme';

  @override
  String get journalRandomEmpty => 'Escribe primero un recuerdo y elegiré uno por ti.';

  @override
  String get journalSearchHint => 'Buscar recuerdos';

  @override
  String get journalDate => 'Fecha';

  @override
  String get journalTodayQuick => 'Hoy';

  @override
  String get journalYesterdayQuick => 'Ayer';

  @override
  String get journalMemoryTitle => '¿Qué ha pasado?';

  @override
  String get journalTitleRequired => 'Escribe primero qué ha pasado.';

  @override
  String get journalTags => 'Etiquetas';

  @override
  String get journalPhotos => 'Fotos';

  @override
  String get journalAddPhoto => 'Añadir foto';

  @override
  String get journalRemovePhoto => 'Quitar foto';

  @override
  String get journalPhotoError => 'No se pudo adjuntar esa imagen.';

  @override
  String get journalDeleteQuestion => '¿Eliminar este recuerdo?';

  @override
  String get journalDeleteBody => 'Desaparecerá de tu diario.';

  @override
  String get journalMemorySaved => 'Recuerdo guardado.';

  @override
  String get journalMemoryDeleted => 'Recuerdo eliminado.';

  @override
  String journalCouldNotLoad(String error) {
    return 'No se pudieron cargar los recuerdos: $error';
  }

  @override
  String journalCouldNotSave(String error) {
    return 'No se pudo guardar el recuerdo: $error';
  }

  @override
  String journalCouldNotDelete(String error) {
    return 'No se pudo eliminar el recuerdo: $error';
  }

  @override
  String journalMemoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recuerdos',
      one: '1 recuerdo',
    );
    return '$_temp0';
  }

  @override
  String get journalStatsEntries => 'Recuerdos';

  @override
  String get journalStatsActiveDays => 'Días activos';

  @override
  String get journalStatsTopTags => 'Más registrados';

  @override
  String get journalStatsWeekdays => 'Por día de la semana';

  @override
  String get journalStatsMonths => 'Por mes';

  @override
  String get journalStatsEmpty => 'Añade algunos recuerdos para ver patrones aquí.';

  @override
  String get journalStatsThisMonth => 'Este mes';

  @override
  String get journalStatsThisYear => 'Este año';

  @override
  String get journalStatsAllTime => 'Todo';

  @override
  String get journalStatsNoTags => 'Etiqueta recuerdos para ver temas aquí.';

  @override
  String get journalSearchResults => 'Recuerdos';

  @override
  String get journalFilterTags => 'Filtrar por etiqueta del diario';

  @override
  String get journalMoreOptions => 'Escribir más';

  @override
  String get journalNoMatches => 'Ningún recuerdo coincide con estos filtros.';

  @override
  String get financeTab => 'Finanzas';

  @override
  String get financeAccounts => 'Cuentas';

  @override
  String financeAccountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuentas',
      one: '1 cuenta',
    );
    return '$_temp0';
  }

  @override
  String get financeEmptyTitle => 'Aún no hay cuentas.';

  @override
  String get financeEmptyMessage =>
      'Añade una cuenta bancaria, efectivo o una tarjeta para empezar a controlar tu dinero.';

  @override
  String get financeAddAccount => 'Añadir cuenta';

  @override
  String get financeEditAccount => 'Editar cuenta';

  @override
  String get financeNewAccount => 'Nueva cuenta';

  @override
  String get financeAccountName => 'Nombre';

  @override
  String get financeNameRequired => 'Ponle un nombre a la cuenta.';

  @override
  String get financeKind => 'Tipo';

  @override
  String get financeKindBank => 'Banco';

  @override
  String get financeKindCash => 'Efectivo';

  @override
  String get financeKindSavings => 'Ahorros';

  @override
  String get financeKindCard => 'Tarjeta';

  @override
  String get financeKindOther => 'Otro';

  @override
  String get financeCurrency => 'Moneda';

  @override
  String get financeCurrencySearchHint => 'Buscar monedas';

  @override
  String get financeCurrencyManual => 'O escribe un código de 3 letras';

  @override
  String get financeCurrencyManualInvalid => 'Usa tres letras, como USD.';

  @override
  String get financeCurrencyUse => 'Usar';

  @override
  String get financeCurrencyEmpty => 'Ninguna moneda coincide con esa búsqueda.';

  @override
  String get financeOpeningBalance => 'Saldo inicial';

  @override
  String get financeOpeningDate => 'Al';

  @override
  String get financeInstitution => 'Institución (opcional)';

  @override
  String get financeNotes => 'Notas (opcional)';

  @override
  String get financeAmountInvalid => 'Escribe un importe válido.';

  @override
  String get financeAmountPositive => 'Escribe un importe mayor que cero.';

  @override
  String get financeSaveAccount => 'Guardar cuenta';

  @override
  String get financeCreateAccount => 'Crear cuenta';

  @override
  String get financeSaveChanges => 'Guardar cambios';

  @override
  String get financeCancel => 'Cancelar';

  @override
  String get financeDelete => 'Eliminar';

  @override
  String get financeDeleteAccount => 'Eliminar cuenta';

  @override
  String get financeArchive => 'Archivar';

  @override
  String get financeUnarchive => 'Desarchivar';

  @override
  String financeDeleteAccountQuestion(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String get financeDeleteAccountBody => 'La cuenta desaparecerá de Finanzas.';

  @override
  String financeAccountMeta(String kind, String currency) {
    return '$kind · $currency';
  }

  @override
  String financeAccountMetaOwed(String kind, String currency) {
    return '$kind · $currency · por pagar';
  }

  @override
  String get financeOwed => 'por pagar';

  @override
  String financeTotal(String currency) {
    return 'Total · $currency';
  }

  @override
  String get financeBalanceAvailable => 'Disponible';

  @override
  String get financeBalanceOwed => 'Por pagar';

  @override
  String get financeMovements => 'Movimientos';

  @override
  String get financeAddTransaction => 'Añadir movimiento';

  @override
  String get financeSaveTransaction => 'Guardar movimiento';

  @override
  String get financeNoTransactions => 'Aún no hay movimientos.';

  @override
  String get financeNoTransactionsHint => 'Añade el primero y aparecerá aquí.';

  @override
  String get financeDirection => 'Dirección';

  @override
  String get financeDirectionExpense => 'Gasto';

  @override
  String get financeDirectionIncome => 'Ingreso';

  @override
  String get financeDate => 'Fecha';

  @override
  String get financeAmount => 'Importe';

  @override
  String get financePayee => 'Beneficiario (opcional)';

  @override
  String get financeCategory => 'Categoría';

  @override
  String get financeCategoryNone => 'Sin categoría';

  @override
  String get financeTransfer => 'Transferencia';

  @override
  String get financeMovement => 'Movimiento';

  @override
  String get financeAccountNotFound => 'Cuenta no encontrada.';

  @override
  String financeCouldNotLoad(String error) {
    return 'No se pudieron cargar las cuentas: $error';
  }

  @override
  String financeCouldNotSave(String error) {
    return 'No se pudo guardar: $error';
  }

  @override
  String financeCouldNotDelete(String error) {
    return 'No se pudo eliminar: $error';
  }

  @override
  String get financeDeleteTransactionQuestion => '¿Eliminar este movimiento?';

  @override
  String get financeDeleteTransactionBody => 'El saldo se actualizará sin él.';

  @override
  String get financeDeleteMovement => 'Eliminar movimiento';

  @override
  String get financeMoreActions => 'Más acciones';

  @override
  String financeMovementMeta(String date, String category) {
    return '$date · $category';
  }

  @override
  String get financeRecurringTitle => 'Recurrentes';

  @override
  String financeRecurringCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count plantillas',
      one: '1 plantilla',
    );
    return '$_temp0';
  }

  @override
  String get financeRecurringAdd => 'Añadir pago recurrente';

  @override
  String get financeRecurringNew => 'Nuevo pago recurrente';

  @override
  String get financeRecurringEdit => 'Editar pago recurrente';

  @override
  String get financeRecurringEmptyTitle => 'Aún no hay pagos recurrentes.';

  @override
  String get financeRecurringEmptyMessage => 'Añade un recibo o ingreso y Sundial te mostrará su ventana.';

  @override
  String get financeRecurringName => 'Nombre';

  @override
  String get financeRecurringNameRequired => 'Ponle un nombre a la plantilla.';

  @override
  String get financeAccount => 'Cuenta';

  @override
  String get financeAccountRequired => 'Elige una cuenta.';

  @override
  String get financeRecurringNoAccounts => 'Añade una cuenta antes de crear pagos recurrentes.';

  @override
  String get financeAmountType => 'Tipo de importe';

  @override
  String get financeFixed => 'Fijo';

  @override
  String get financeVariable => 'Variable';

  @override
  String get financeVariableHint => 'Escribes el importe al registrar cada pago.';

  @override
  String get financeRepeat => 'Repetición';

  @override
  String get financeRepeatMonthly => 'Mensual';

  @override
  String get financeRepeatWeekly => 'Semanal';

  @override
  String get financeMonthDay => 'Día del mes';

  @override
  String get financeMonthDayInvalid => 'Usa un día del 1 al 31.';

  @override
  String get financeWeekday => 'Día de la semana';

  @override
  String get financeClampHint => 'Los meses cortos se ajustan al último día.';

  @override
  String financeScheduleMonthly(int day) {
    return 'Mensual · día $day';
  }

  @override
  String get financeScheduleMonthlyLastDay => 'Mensual · último día';

  @override
  String financeScheduleWeekly(String weekday) {
    return 'Semanal · $weekday';
  }

  @override
  String get financeScheduleDaily => 'Diario';

  @override
  String get financeScheduleYearly => 'Anual';

  @override
  String get financeScheduleNoWindow => 'sin ventana';

  @override
  String get financeScheduleSameDay => 'mismo día';

  @override
  String financeScheduleWindowRange(int start, int end) {
    return 'ventana $start → $end';
  }

  @override
  String get financePosting => 'Registro';

  @override
  String get financePostingAuto => 'Auto';

  @override
  String get financePostingManual => 'Manual';

  @override
  String get financeAutoNeedsFixed => 'Auto necesita un importe fijo; esta plantilla te pide el número.';

  @override
  String get financeWindow => 'Ventana de pago';

  @override
  String get financeWindowNone => 'Mismo día';

  @override
  String get financeWindowDayOfMonth => 'Por día del mes';

  @override
  String get financeWindowDaysAfter => 'Días después';

  @override
  String get financePayByDay => 'Pagar hasta el día';

  @override
  String get financeWindowDays => 'Días';

  @override
  String get financeWindowDaysInvalid => 'Usa de 1 a 365 días.';

  @override
  String get financeWindowDaysHint => 'Cuenta el día de vencimiento como día 1.';

  @override
  String get financePreview => 'Próximas tres';

  @override
  String financePreviewText(String ranges) {
    return 'Próximas: $ranges';
  }

  @override
  String financePreviewRange(String start, String end) {
    return '$start → $end';
  }

  @override
  String get financeReminders => 'Recordatorios';

  @override
  String financeReminderDaysBefore(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días antes del cierre',
      one: '1 día antes del cierre',
    );
    return '$_temp0';
  }

  @override
  String get financeCreateRecurring => 'Crear plantilla';

  @override
  String get financeDeleteTemplate => 'Eliminar plantilla';

  @override
  String financeDeleteRecurringQuestion(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String get financeDeleteRecurringBody =>
      'Se quitarán las próximas ocurrencias. Los pagos anteriores se quedan en el libro.';

  @override
  String get financePause => 'Pausar';

  @override
  String get financeResume => 'Reanudar';

  @override
  String get financePaused => 'Pausada';

  @override
  String get financeEdit => 'Editar';

  @override
  String financeNextOccurrence(String date) {
    return 'Próxima: $date';
  }

  @override
  String financeRecurringCouldNotLoad(String error) {
    return 'No se pudieron cargar los pagos recurrentes: $error';
  }

  @override
  String get financeComingUp => 'Próximos';

  @override
  String get financeManage => 'Gestionar';

  @override
  String get financeNoUpcoming => 'Nada próximo por vencer.';

  @override
  String get financeSkipThisMonth => 'Saltar este mes';

  @override
  String financeCouldNotSkip(String error) {
    return 'No se pudo saltar: $error';
  }

  @override
  String get financeRecordPayment => 'Registrar pago';

  @override
  String get financePaymentNote => 'Nota (opcional)';

  @override
  String financeLastPaid(String amount) {
    return 'Último pago: $amount';
  }

  @override
  String financeDueOn(String date) {
    return 'Vence $date';
  }

  @override
  String financeDueCloses(String due, String end) {
    return 'Vence $due · cierra $end';
  }

  @override
  String get financeOutsideWindow => 'Fuera de la ventana; igual puedes registrarlo.';

  @override
  String financeClosesOn(String date) {
    return 'cierra $date';
  }

  @override
  String get financeOverdue => 'Vencido';

  @override
  String get financeMarkPaid => 'Marcar pagado';

  @override
  String financeAutoPostedOn(String date) {
    return 'Registrado automático · $date';
  }

  @override
  String get financeExchangeRates => 'Tipos de cambio';

  @override
  String get financeExchangeRatesSubtitle =>
      'Frankfurter v2, sin clave. Desactivado por defecto; solo salen del dispositivo códigos de moneda y fechas.';

  @override
  String get financeDisplayCurrency => 'Moneda de visualización';

  @override
  String get financeDisplayCurrencySubtitle => 'Los saldos se convierten a esta moneda';

  @override
  String get financeRefreshRates => 'Actualizar tipos ahora';

  @override
  String get financeRefreshRatesSubtitle => 'Obtiene los últimos tipos publicados para tus monedas';

  @override
  String get financeRatesRefreshed => 'Tipos actualizados';

  @override
  String get financeClearRates => 'Borrar tipos en caché';

  @override
  String get financeClearRatesSubtitle => 'Elimina los tipos guardados en este dispositivo';

  @override
  String get financeRatesCleared => 'Tipos en caché borrados';

  @override
  String financeRateLine(String rate, String date) {
    return 'tipo $rate · $date';
  }

  @override
  String get financeRateStale => 'antiguo';

  @override
  String financeTotalDisplay(String currency) {
    return 'Total · $currency';
  }

  @override
  String get financeCapture => 'Capturar factura';

  @override
  String get financeCaptureTakePhoto => 'Hacer foto';

  @override
  String get financeCaptureChooseImage => 'Elegir imagen';

  @override
  String get financeCaptureEnterManually => 'Introducir a mano';

  @override
  String get financeCaptureProcessing => 'Leyendo el recibo en este dispositivo…';

  @override
  String get financeCaptureReviewTitle => 'Revisar gasto';

  @override
  String get financeCaptureRetake => 'Repetir';

  @override
  String get financeCaptureUnavailable =>
      'La lectura de recibos requiere Android; la foto se adjunta igualmente.';

  @override
  String get financeCaptureFailed => 'No se pudo leer el total. Escríbelo abajo.';

  @override
  String get financeCaptureNoCamera => 'Cámara no disponible aquí. Elige una imagen.';

  @override
  String get financeCaptureMerchant => 'Comercio';

  @override
  String get financeCaptureTotal => 'Total';

  @override
  String get financeCaptureDate => 'Fecha';

  @override
  String get financeCaptureCurrency => 'Moneda';

  @override
  String get financeCaptureCategory => 'Categoría';

  @override
  String get financeCaptureAccount => 'Cuenta';

  @override
  String get financeCaptureNote => 'Nota';

  @override
  String get financeCaptureSave => 'Guardar gasto';

  @override
  String get financeCaptureReceiptKept => 'Foto guardada · aún sin guardar';

  @override
  String get financeCaptureAmountRequired => 'Introduce un importe válido.';

  @override
  String financeCaptureCurrencyMismatch(String currency) {
    return 'La cuenta está en $currency. Elige otra cuenta o moneda.';
  }

  @override
  String get financeCaptureCheck => 'Revisar';

  @override
  String get financeCaptureReceipt => 'Recibo';

  @override
  String get financeTransactionDetail => 'Movimiento';

  @override
  String get financeTransactionNotFound => 'Movimiento no encontrado';

  @override
  String get financeEditTransaction => 'Editar movimiento';

  @override
  String get financeTransactionSaved => 'Movimiento guardado';

  @override
  String get financeTransactionDeleted => 'Movimiento eliminado';

  @override
  String financeRateSnapshotLine(String rate, String date) {
    return 'tipo $rate el $date, guardado con el movimiento';
  }

  @override
  String financeRateLookupLine(String rate, String date) {
    return 'tipo $rate el $date, consultado después';
  }

  @override
  String get financeRateLookupTag => 'consultado';

  @override
  String get financeRateUnavailableLine => 'Sin tipo para esa fecha';

  @override
  String get financeLinkedRecurring => 'Pago recurrente';

  @override
  String get financeManualRates => 'Tipos manuales';

  @override
  String get financeManualRatesSubtitle => 'Añade un tipo para pares que el proveedor no cubre';

  @override
  String get financeManualRateAdd => 'Añadir tipo manual';

  @override
  String get financeManualRateEdit => 'Editar tipo manual';

  @override
  String get financeManualRateBase => 'Desde';

  @override
  String get financeManualRateQuote => 'A';

  @override
  String get financeManualRateValue => 'Tipo';

  @override
  String get financeManualRateDate => 'Fecha';

  @override
  String get financeManualRateEmpty => 'Sin tipos manuales';

  @override
  String get financeManualRateEmptyHint =>
      'Un tipo manual prevalece sobre el proveedor para el mismo par y fecha.';

  @override
  String get financeManualRateInvalid => 'Introduce un tipo positivo, como 0.0002851';

  @override
  String get financeManualRateSamePair => 'Elige dos monedas distintas';

  @override
  String get financeManualRateSaved => 'Tipo manual guardado';

  @override
  String get financeManualRateDeleted => 'Tipo manual eliminado';

  @override
  String get financeManualRateDeleteQuestion => '¿Quitar este tipo manual?';

  @override
  String get financeRateSourceManual => 'manual';

  @override
  String get financeHideBalances => 'Ocultar saldos';

  @override
  String get financeHideBalancesSubtitle =>
      'Difumina los importes hasta que los tocas; se restablece al abrir';

  @override
  String get financeTapToReveal => 'Toca para mostrar';

  @override
  String get financeThisMonth => 'Este mes';

  @override
  String get financeMonthIn => 'Entradas';

  @override
  String get financeMonthOut => 'Salidas';

  @override
  String get financeMonthNet => 'Neto';

  @override
  String get financeMonthSummary => 'Resumen del mes';

  @override
  String get financeMonthSummarySubtitle => 'Ingresos y gastos por categoría';

  @override
  String get financeMonthEmpty => 'Aún no hay movimientos este mes';

  @override
  String get financeExportCsv => 'Exportar CSV de finanzas';

  @override
  String get financeExportCsvSubtitle => 'Cuentas, movimientos, pagos recurrentes y categorías';

  @override
  String get financeExportCsvSaved => 'CSV de finanzas guardado';

  @override
  String get financeExportCsvFailed => 'No se pudo guardar el CSV de finanzas';

  @override
  String get financeReceiptStorage => 'Fotos de recibos';

  @override
  String financeReceiptUsage(String count, String size) {
    return '$count recibos · $size';
  }

  @override
  String get financeReceiptUsageEmpty => 'Sin recibos guardados';

  @override
  String get financeDeleteAll => 'Borrar todos los datos de finanzas';

  @override
  String get financeDeleteAllSubtitle => 'Cuentas, movimientos, pagos recurrentes, recibos y tipos guardados';

  @override
  String get financeDeleteAllConfirm => '¿Borrar todos los datos de finanzas? No se puede deshacer.';

  @override
  String get financeDeleteAllDone => 'Datos de finanzas borrados';

  @override
  String get financeAssetsAll => 'Todos';

  @override
  String get financeAssetsFiat => 'Monedas';

  @override
  String get financeAssetsCrypto => 'Cripto';

  @override
  String get financeAssetsMetals => 'Metales';

  @override
  String get financeKindCrypto => 'Monedero cripto';

  @override
  String get financeOpeningBalanceOwed => 'Deuda actual';

  @override
  String get financeCreditLimit => 'Límite de crédito';

  @override
  String get financeCreditLimitHint => 'Opcional';

  @override
  String get financeStatementDay => 'Día de corte';

  @override
  String get financeStatementDayHint => '1–31';

  @override
  String get financePaymentDays => 'Plazo de pago (días)';

  @override
  String get financePaymentDaysHint => 'Días tras el corte para pagar';

  @override
  String get financeCardTermsInvalid => 'Introduce un día de corte 1–31 y un plazo de pago 1–60.';

  @override
  String get financeCardTermsIncomplete => 'Define el día de corte y el plazo de pago.';

  @override
  String get financeWalletNetwork => 'Red';

  @override
  String get financeWalletNetworkHint => 'Bitcoin, Ethereum, Solana…';

  @override
  String get financeWalletAddress => 'Dirección pública (opcional)';

  @override
  String get financeWalletAddressLabel => 'Dirección pública';

  @override
  String get financeWalletAddressHint =>
      'Solo lectura. Nunca introduzcas una clave privada ni frase semilla.';

  @override
  String get financeCryptoQuantity => 'Cantidad';

  @override
  String get financeCryptoAsset => 'Activo';

  @override
  String get financeOpeningQuantity => 'Cantidad inicial';

  @override
  String get financeCardAvailable => 'Crédito disponible';

  @override
  String financeCardLimitLine(String amount) {
    return 'Límite $amount';
  }

  @override
  String get financeCardStatement => 'Corte';

  @override
  String get financeCardStatementBalance => 'Saldo al corte';

  @override
  String get financeCardRemainingDue => 'Pago pendiente';

  @override
  String get financeCardUnbilled => 'Por facturar';

  @override
  String financeCardDueOn(String date) {
    return 'Vence $date';
  }

  @override
  String get financeCardPaid => 'Corte pagado';

  @override
  String financeCardOverdue(String date) {
    return 'Vencido desde $date';
  }

  @override
  String financeCardClosesOn(String date) {
    return 'Cierra $date';
  }

  @override
  String financeCardDueShort(String date) {
    return 'vence $date';
  }

  @override
  String get financePayCard => 'Pagar tarjeta';

  @override
  String get financeTransferFrom => 'Desde';

  @override
  String get financeTransferTo => 'Hasta';

  @override
  String get financeTransferAmount => 'Importe enviado';

  @override
  String get financeTransferReceived => 'Importe recibido';

  @override
  String get financeTransferRate => 'Tipo de cambio';

  @override
  String get financeTransferRateRequired => 'Introduce un tipo para convertir entre estas monedas.';

  @override
  String get financeTransferSameAccount => 'Elige dos cuentas distintas';

  @override
  String get financeTransferNoTarget => 'Añade otra cuenta para transferir.';

  @override
  String get financeTransferSaved => 'Transferencia guardada';

  @override
  String get financeTransferPayCardTitle => 'Pagar tarjeta';

  @override
  String get financeManageRates => 'Gestionar tipos de cambio';

  @override
  String get financeManageRatesSubtitle => 'Actualizar, tipos guardados, caché y tipos manuales';

  @override
  String get financeRatesProvider => 'Proveedor';

  @override
  String financeRatesLastUpdated(String when) {
    return 'Última actualización $when';
  }

  @override
  String get financeStoredRates => 'Tipos guardados';

  @override
  String get financeStoredRatesEmpty => 'Aún no hay tipos guardados';

  @override
  String financeStoredRatesCount(String count) {
    return '$count en caché';
  }

  @override
  String get financeRefreshRatesNow => 'Actualizar tipos ahora';

  @override
  String get financeRatesRefreshing => 'Actualizando tipos…';

  @override
  String financeRatesRefreshSummary(String updated, String failed) {
    return '$updated actualizados · $failed fallidos';
  }

  @override
  String get financeRateSourceProvider => 'proveedor';

  @override
  String get financeClearRatesQuestion => '¿Borrar todos los tipos guardados?';

  @override
  String get financeAddMenu => 'Añadir';

  @override
  String get financeNewInvoice => 'Nueva factura';

  @override
  String get errorPeerNeedsUpdate => 'El otro dispositivo necesita actualizar Sundial antes de emparejarse';

  @override
  String get errorPairingBusy => 'El otro dispositivo ya está gestionando una solicitud de emparejamiento';

  @override
  String get errorUsernameMismatch => 'Ambos dispositivos deben usar el mismo nombre de usuario';

  @override
  String get errorPairingNotAccepted => 'No se aceptó la solicitud de emparejamiento';

  @override
  String get errorUnexpectedResponse => 'El dispositivo envió una respuesta inesperada';

  @override
  String get errorPairingCodeMismatch => 'El dispositivo no pudo demostrar el código de emparejamiento';

  @override
  String get errorDeviceTimeout => 'El dispositivo no respondió a tiempo';

  @override
  String get errorDeviceUnreachable => 'No se pudo conectar con el dispositivo en esta red';

  @override
  String get errorDeviceOffline => 'El dispositivo está desconectado';

  @override
  String get errorCertificateChanged => 'El certificado del dispositivo cambió o no coincide con el fijado';

  @override
  String get errorNotSundialDevice => 'Esa dirección no corresponde a un dispositivo Sundial';

  @override
  String get errorPairingNotApproved => 'No se aprobó la solicitud de emparejamiento';

  @override
  String get errorPairingInvalid => 'El emparejamiento ya no es válido';

  @override
  String get errorPairingExpired => 'La solicitud de emparejamiento ya no está disponible';

  @override
  String get errorSelfPair => 'Ese dispositivo es este dispositivo';

  @override
  String get errorPinIncorrect => 'El PIN no es correcto';

  @override
  String get errorPinTooShort => 'El PIN debe tener al menos seis dígitos';

  @override
  String get errorPinTooLong => 'El PIN no puede tener más de 12 dígitos';

  @override
  String get errorPinDigitsOnly => 'El PIN solo puede contener dígitos';

  @override
  String get errorChooseUsername => 'Elige un nombre de usuario';

  @override
  String get errorNameDevice => 'Ponle un nombre a este dispositivo';

  @override
  String get errorSetupIdentity => 'Configura primero un nombre de usuario y un PIN';

  @override
  String get errorIdentityExists => 'Este dispositivo ya tiene una identidad';

  @override
  String get errorResponseTooLarge => 'El dispositivo envió una respuesta demasiado grande';

  @override
  String get errorInvalidSyncData => 'El dispositivo envió datos de sincronización no válidos';

  @override
  String get errorSyncRejected => 'El dispositivo rechazó la solicitud de sincronización';

  @override
  String get errorBackupTooLarge => 'El archivo de copia de seguridad es demasiado grande';

  @override
  String get errorNotBackup => 'Ese archivo no es una copia de seguridad de Sundial';

  @override
  String get errorBackupMediaTooLarge => 'Las fotos de la copia de seguridad superan el límite permitido';

  @override
  String get errorBackupUnsupportedVersion => 'La versión de la copia de seguridad no es compatible';

  @override
  String get errorBackupNewerVersion => 'La copia de seguridad es de una versión más reciente de Sundial';

  @override
  String get errorImportTooLarge => 'El archivo de importación es demasiado grande';

  @override
  String get errorImportTooManyRows => 'El archivo de importación tiene demasiadas filas';
}
