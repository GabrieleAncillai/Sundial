import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/app_identity.dart';
import 'package:sundial/core/window/window_chrome.dart';

void main() {
  const id = 'app.sundial.Sundial';

  test('the application identity is stable', () {
    expect(sundialApplicationId, id);
  });

  test('Android namespace, application id and Kotlin packages match', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('namespace = "$id"'));
    expect(gradle, contains('applicationId = "$id"'));

    for (final name in ['MainActivity.kt', 'SundialTodayWidgetProvider.kt']) {
      final source = File('android/app/src/main/kotlin/app/sundial/Sundial/$name').readAsStringSync();
      expect(source, startsWith('package $id\n'));
    }
  });

  test('Linux application, desktop entry and icons match', () {
    final cmake = File('linux/CMakeLists.txt').readAsStringSync();
    expect(cmake, contains('set(APPLICATION_ID "$id")'));
    expect(cmake, contains('packaging/$id.desktop'));

    final desktop = File('linux/packaging/$id.desktop').readAsStringSync();
    expect(desktop, contains('Icon=$id\n'));
    expect(desktop, contains('StartupWMClass=$id\n'));

    for (final size in [16, 24, 32, 48, 64, 128, 256, 512]) {
      for (final name in [id, '$id.midnight']) {
        expect(File('assets/icons/linux/hicolor/${size}x$size/apps/$name.png').existsSync(), isTrue);
      }
    }
  });

  test('the Linux window channel follows the application identity', () {
    expect(WindowChrome.channelName, '$id/window');
    final runner = File('linux/runner/my_application.cc').readAsStringSync();
    expect(runner, contains('"$id/window"'));
  });

  test('active identity sources do not retain the pre-release id', () {
    final files = [
      File('android/app/build.gradle.kts'),
      File('linux/CMakeLists.txt'),
      File('linux/runner/my_application.cc'),
      File('lib/app_identity.dart'),
      File('lib/core/window/window_chrome.dart'),
      File('lib/services/app_icon_service.dart'),
      File('tool/generate_icons.py'),
    ];
    for (final file in files) {
      expect(file.readAsStringSync(), isNot(contains('io.github.sundial')), reason: file.path);
    }
  });
}
