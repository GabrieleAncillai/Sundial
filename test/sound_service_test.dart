import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/sound/sound_service.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/state/settings_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('sundial/sound');
  late List<MethodCall> calls;

  setUp(() {
    calls = <MethodCall>[];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return call.method == 'preload' ? UiSound.values.length : true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  ProviderContainer containerWith(AppSettings settings) {
    final container = ProviderContainer(overrides: [initialSettingsProvider.overrideWithValue(settings)]);
    addTearDown(container.dispose);
    return container;
  }

  test('dispatch uses the selected pack and cue file', () async {
    final container = containerWith(const AppSettings(soundsEnabled: true, soundPack: SundialSoundPack.soft));
    container.read(soundControllerProvider).play(UiSound.complete);
    await pumpEventQueue();

    expect(calls, hasLength(1));
    expect(calls.single.method, 'play');
    expect(calls.single.arguments, <String, String>{'file': 'complete', 'pack': 'soft'});
  });

  test('sounds stay silent while disabled and force previews them', () async {
    final container = containerWith(const AppSettings());
    final sounds = container.read(soundControllerProvider);

    sounds.play(UiSound.tap);
    await pumpEventQueue();
    expect(calls, isEmpty);

    sounds.play(UiSound.tap, force: true);
    await pumpEventQueue();
    expect(calls, hasLength(1));
    expect(calls.single.arguments, <String, String>{'file': 'tap', 'pack': 'aero'});
  });

  test('repeated identical cues are coalesced', () async {
    final container = containerWith(const AppSettings(soundsEnabled: true));
    final sounds = container.read(soundControllerProvider);

    sounds.play(UiSound.check);
    sounds.play(UiSound.check);
    await pumpEventQueue();
    expect(calls, hasLength(1));

    await Future<void>.delayed(const Duration(milliseconds: 50));
    sounds.play(UiSound.check);
    await pumpEventQueue();
    expect(calls, hasLength(2));
  });

  test('preload sends every cue in the selected pack', () async {
    final container = containerWith(const AppSettings(soundsEnabled: true, soundPack: SundialSoundPack.soft));
    container.read(soundControllerProvider).preload();
    await pumpEventQueue();

    expect(calls, hasLength(1));
    expect(calls.single.method, 'preload');
    final arguments = calls.single.arguments as Map<Object?, Object?>;
    expect(arguments['pack'], 'soft');
    expect((arguments['files']! as List<Object?>).length, UiSound.values.length);
  });

  group('Linux playback', () {
    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
    late List<String> ran;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      ran = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        pathProviderChannel,
        (call) async => Directory.systemTemp.createTempSync('sundial_sound_test_').path,
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        pathProviderChannel,
        null,
      );
    });

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    ProviderContainer linuxContainer(SoundProcessRunner runner) {
      final container = ProviderContainer(
        overrides: [
          initialSettingsProvider.overrideWithValue(const AppSettings(soundsEnabled: true)),
          soundControllerProvider.overrideWith((ref) => SoundController(ref, runProcess: runner)),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('prefers aplay', () async {
      final container = linuxContainer((executable, arguments) async {
        ran.add(executable);
        expect(arguments.last, endsWith('tap.wav'));
        return ProcessResult(0, 0, '', '');
      });

      container.read(soundControllerProvider).play(UiSound.tap);
      await settle();

      expect(ran, ['aplay']);
    });

    test('falls back to paplay and remembers it', () async {
      final container = linuxContainer((executable, arguments) async {
        ran.add(executable);
        if (executable == 'aplay') throw ProcessException(executable, arguments);
        return ProcessResult(0, 0, '', '');
      });
      final sounds = container.read(soundControllerProvider);

      sounds.play(UiSound.tap);
      await settle();
      expect(ran, ['aplay', 'paplay']);

      sounds.play(UiSound.check);
      await settle();
      expect(ran, ['aplay', 'paplay', 'paplay']);
    });

    test('stops trying once every player fails', () async {
      final container = linuxContainer((executable, arguments) async {
        ran.add(executable);
        throw ProcessException(executable, arguments);
      });
      final sounds = container.read(soundControllerProvider);

      sounds.play(UiSound.tap);
      await settle();
      expect(ran, ['aplay', 'paplay']);

      sounds.play(UiSound.check);
      await settle();
      expect(ran, ['aplay', 'paplay']);
    });
  });
}
