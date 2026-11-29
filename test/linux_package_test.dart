import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppImage packaging uses pinned tools and the Flutter release bundle', () {
    final script = File('linux/package.sh').readAsStringSync();
    expect(script, contains('build/linux/x64/release/bundle'));
    expect(script, contains('appimagetool_version=1.9.0'));
    expect(script, contains('runtime_version=20251108'));
    expect(script, contains('sha256sum --check'));
    expect(script, contains('--appimage-extract-and-run'));
    expect(script, contains(r'Sundial-${version}-x86_64.AppImage'));
    expect(script, isNot(contains('tar -czf')));
  });

  test('AppImage packaging wires the desktop entry and icon into AppDir', () {
    final script = File('linux/package.sh').readAsStringSync();
    expect(script, contains('app.sundial.Sundial.desktop'));
    expect(script, contains('app.sundial.Sundial.png'));
    expect(script, contains('ln -s app.sundial.Sundial.png'));
    expect(script, contains('ln -s usr/bin/sundial'));
    expect(script, contains('usr/share/doc/sundial'));
    expect(script, contains('usr/share/metainfo'));
    expect(script, contains('app.sundial.Sundial.metainfo.xml'));
    expect(script, contains('app.sundial.Sundial.appdata.xml'));
  });

  test('Linux packaging metadata is present and wired into the bundle', () {
    final metadata = File('linux/packaging/app.sundial.Sundial.metainfo.xml').readAsStringSync();
    expect(metadata, contains('<id>app.sundial.Sundial</id>'));
    expect(metadata, contains('<project_license>GPL-3.0-only</project_license>'));
    expect(metadata, contains('<launchable type="desktop-id">app.sundial.Sundial.desktop</launchable>'));

    final cmake = File('linux/CMakeLists.txt').readAsStringSync();
    expect(cmake, contains('packaging/app.sundial.Sundial.metainfo.xml'));
    expect(cmake, contains('DESTINATION "share/metainfo"'));
  });

  test('release workflow builds and attaches the AppImage without a tarball', () {
    final workflow = File('.github/workflows/release.yml').readAsStringSync();
    expect(workflow, contains('bash linux/package.sh'));
    expect(workflow, contains('Sundial-*.AppImage.zsync'));
    expect(workflow, contains('sha256sum sundial-*.apk Sundial-*.AppImage Sundial-*.AppImage.zsync'));
    expect(workflow, isNot(contains('tar -czf')));
    expect(workflow, isNot(contains('linux-x64.tar.gz')));
  });
}
