import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Holds the compiled fragment programs for the Liquid Glass passes.
///
/// * [opticsProgram] — `assets/shaders/glass_optics.frag`, the paint-path
///   specular rim / sheen / prism, used by every glass surface above its child.
/// * [lensProgram] — `assets/shaders/glass_lens.frag`, the image-filter shader
///   that bends the backdrop near the surface edge (`ui.ImageFilter.shader`,
///   Impeller only).
///
/// Loading is asynchronous and may fail (a unit test with no shader bundle, an
/// unsupported backend). Surfaces listen to both notifiers and fall back to the
/// painted gradient approximation (rim) or plain blur (lens) while null, so the
/// UI never waits on shader loading.
class GlassPrograms {
  GlassPrograms._();

  static final ValueNotifier<ui.FragmentProgram?> opticsProgram = ValueNotifier<ui.FragmentProgram?>(null);
  static final ValueNotifier<ui.FragmentProgram?> lensProgram = ValueNotifier<ui.FragmentProgram?>(null);

  static Future<void>? _pending;
  static bool _attempted = false;

  /// Loads the glass shaders once. Safe to call repeatedly.
  static Future<void> ensureLoaded() {
    if (_attempted) return _pending ?? Future<void>.value();
    _attempted = true;
    _pending = _load();
    return _pending!;
  }

  static Future<void> _load() async {
    try {
      opticsProgram.value = await ui.FragmentProgram.fromAsset('assets/shaders/glass_optics.frag');
    } catch (error) {
      if (kDebugMode) {
        debugPrint('GlassPrograms: optics shader unavailable ($error)');
      }
      opticsProgram.value = null;
    }
    try {
      lensProgram.value = await ui.FragmentProgram.fromAsset('assets/shaders/glass_lens.frag');
    } catch (error) {
      if (kDebugMode) {
        debugPrint('GlassPrograms: lens shader unavailable ($error)');
      }
      lensProgram.value = null;
    }
  }

  /// For tests and the screenshot harness.
  @visibleForTesting
  static void resetForTesting() {
    _attempted = false;
    _pending = null;
    opticsProgram.value = null;
    lensProgram.value = null;
  }
}

/// Keeps the import of `services.dart` meaningful for platforms that compile
/// the shader asset bundle lazily.
typedef GlassAssetBundle = AssetBundle;
