import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = File('linux/flatpak/app.sundial.Sundial.yml').readAsStringSync();
  final script = File('linux/flatpak/build-local.sh').readAsStringSync();
  final metadata = File('linux/packaging/app.sundial.Sundial.metainfo.xml').readAsStringSync();
  final desktop = File('linux/packaging/app.sundial.Sundial.desktop').readAsStringSync();

  test('Flatpak manifest matches the permanent identity and release channel', () {
    expect(manifest, contains('app-id: app.sundial.Sundial'));
    expect(manifest, contains('runtime: org.freedesktop.Platform'));
    expect(manifest, contains('command: sundial'));
    expect(manifest, contains('url: https://github.com/GabrieleAncillai/Sundial.git'));
    expect(manifest, contains('tag: v3'));
  });

  test('Flatpak manifest stays network-optional and does not request home access', () {
    expect(manifest, contains('--share=network'));
    expect(manifest, contains('--talk-name=org.freedesktop.Notifications'));
    expect(manifest, contains('--system-talk-name=org.freedesktop.Avahi'));
    expect(manifest, isNot(contains('--filesystem=home')));
    expect(manifest, isNot(contains('--filesystem=host')));
    expect(manifest, isNot(contains('--socket=pulseaudio')));
  });

  test('Flatpak Flutter pin matches the CI Flutter version', () {
    final workflow = File('.github/workflows/build.yml').readAsStringSync();
    final version = RegExp(r"FLUTTER_VERSION: '([^']+)'").firstMatch(workflow)?.group(1);
    expect(version, isNotNull);
    expect(manifest, contains('tag: $version'), reason: 'Flatpak and CI must build with the same Flutter.');
  });

  test('Flatpak installs the bundle, desktop metadata and licenses', () {
    expect(manifest, contains(r'install -Dm755 "$BUNDLE_PATH/sundial" /app/bin/sundial'));
    expect(manifest, contains(r'cp -r "$BUNDLE_PATH/data" /app/bin/data'));
    expect(manifest, contains(r'cp -r "$BUNDLE_PATH/share/." /app/share/'));
    expect(manifest, contains('/app/share/licenses/app.sundial.Sundial'));
    expect(manifest, contains(r'flutter build linux --release --no-pub'));
    expect(manifest, contains(r'flutter pub get'));
  });

  test('local Flatpak builds use the working tree and keep the build dir outside it', () {
    expect(script, contains('# BEGIN SUNDIAL SOURCE'));
    expect(script, contains('type: dir'));
    expect(script, contains('skip:'));
    expect(script, contains('- build'));
    expect(script, contains('--state-dir='));
    expect(script, contains('flatpak-builder'));
    expect(script, isNot(contains('type: git')));
  });

  test('desktop entry and AppStream metadata agree with the manifest', () {
    expect(desktop, contains('Exec=sundial'));
    expect(desktop, contains('Icon=app.sundial.Sundial'));
    expect(metadata, contains('<id>app.sundial.Sundial</id>'));
    expect(metadata, contains('<launchable type="desktop-id">app.sundial.Sundial.desktop</launchable>'));
    expect(metadata, contains('<binary>sundial</binary>'));
    expect(metadata, contains('<developer id="app.sundial">'));
    expect(metadata, contains('<content_rating type="oars-1.1"/>'));
    expect(metadata, contains('<release version="1"'));
  });
}
