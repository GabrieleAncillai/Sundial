import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Holds the compiled fragment program for the glass optics pass.
///
/// Loading is asynchronous and may fail (a unit test with no shader bundle, an
/// unsupported backend). Every glass surface listens to [optics] and falls back
/// to a painted approximation while it is null, so the UI never waits on this.
class GlassPrograms {
  GlassPrograms._();

  static final ValueNotifier<ui.FragmentShader?> optics = ValueNotifier<ui.FragmentShader?>(null);

  static Future<void>? _pending;
  static bool _attempted = false;

  /// Loads `assets/shaders/glass_optics.frag` once. Safe to call repeatedly.
  static Future<void> ensureLoaded() {
    if (_attempted) return _pending ?? Future<void>.value();
    _attempted = true;
    _pending = _load();
    return _pending!;
  }

  static Future<void> _load() async {
    try {
      final program = await ui.FragmentProgram.fromAsset('assets/shaders/glass_optics.frag');
      optics.value = program.fragmentShader();
    } catch (error) {
      // Tests and backends without shader support land here; the painter has a
      // gradient fallback for the rim.
      if (kDebugMode) {
        debugPrint('GlassPrograms: optics shader unavailable ($error)');
      }
      optics.value = null;
    }
  }

  /// For tests and the screenshot harness.
  @visibleForTesting
  static void resetForTesting() {
    _attempted = false;
    _pending = null;
    optics.value = null;
  }
}

/// Keeps the import of `services.dart` meaningful for platforms that compile
/// the shader asset bundle lazily.
typedef GlassAssetBundle = AssetBundle;
