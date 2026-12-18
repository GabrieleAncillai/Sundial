/// The visual language selected in Settings.
///
/// The enum lives in the model layer so persisted preferences do not depend on
/// the theme implementation. `SundialStyle` resolves this value into concrete
/// palettes, fonts, gradients, icons and environment data.
enum SundialVisualStyle { classic, aero, liquid }

/// How thick the Liquid Glass material is.
///
/// The names follow the reference: clear liquid, heavier frost, crystal with a
/// sharp prism edge, and a lite preset for slower devices.
enum SundialGlassPreset { clear, frosted, crystal, lite }
