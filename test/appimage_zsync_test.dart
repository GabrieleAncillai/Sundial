import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final script = File('linux/package.sh').readAsStringSync();
  final workflow = File('.github/workflows/release.yml').readAsStringSync();

  test('AppImage packaging requires zsyncmake', () {
    expect(script, contains('desktop-file-validate appstreamcli zsyncmake'));
    expect(script, isNot(contains('zsyncmake not found; the AppImage')));
  });

  test('AppImage embeds GitHub Releases update information', () {
    expect(
      script,
      contains("'gh-releases-zsync|GabrieleAncillai|Sundial|latest|Sundial-*-x86_64.AppImage.zsync'"),
    );
    expect(script, matches(RegExp(r"ARCH=x86_64 .*?\$appimagetool.*?-u 'gh-releases-zsync", dotAll: true)));
  });

  test('AppImage packaging writes the zsync sidecar with a download URL', () {
    expect(
      script,
      contains(r'https://github.com/GabrieleAncillai/Sundial/releases/latest/download/$(basename "$output")'),
    );
    expect(script, contains(r'zsyncmake \'));
    expect(script, contains(r'-o "$output.zsync" "$output"'));
    expect(script, contains(r'test -s "$output.zsync"'));
  });

  test('release workflow requires, checksums and uploads the zsync sidecar', () {
    expect(
      workflow,
      contains(r'test -s "build/linux/package/Sundial-${DISPLAY_VERSION}-x86_64.AppImage.zsync"'),
    );
    expect(workflow, contains('Sundial-*.AppImage.zsync'));
    expect(workflow, contains('sha256sum sundial-*.apk Sundial-*.AppImage Sundial-*.AppImage.zsync'));
  });
}
