/// Launcher icon variants. The launcher icon is a device-local choice, so it
/// is deliberately not synced or included in backups.
enum AppIconStyle {
  azureNoon,
  midnightMeridian;

  /// Stable snake_case name used by launcher assets and Android resources.
  String get assetName => switch (this) {
    azureNoon => 'azure_noon',
    midnightMeridian => 'midnight_meridian',
  };

  /// Maps the current names plus the two pre-1.1 values. Existing installs
  /// keep a deliberate icon instead of falling back to the default.
  static AppIconStyle fromName(String? value) {
    if (value == midnightMeridian.name || value == 'aero') return midnightMeridian;
    return azureNoon;
  }
}
