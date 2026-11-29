import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/app_version.dart';

import '../tool/release_version.dart';

void main() {
  test('stable releases display as integer product versions', () {
    const version = ReleaseVersion(major: 1, minor: 0, build: 10);
    expect(version.display, '1');
    expect(version.tag, 'v1');
    expect(version.isNightly, isFalse);
  });

  test('nightly releases display as decimal product versions', () {
    const version = ReleaseVersion(major: 1, minor: 43, build: 44);
    expect(version.display, '1.43');
    expect(version.tag, 'v1.43');
    expect(version.isNightly, isTrue);
  });

  test('the parser rejects legacy, patch and incomplete versions', () {
    for (final value in ['0.9.0+9', '1.0.1+10', '1.0.0', '1.0.0+0', '1+10']) {
      expect(() => ReleaseVersion.parse(value), throwsFormatException, reason: value);
    }
  });

  test('the repository version and About version agree', () {
    final version = readPubspecVersion();
    validateAppVersion(version);
    expect(appVersion, version.display);
    expect(version.build, greaterThan(9));
  });

  test('the About version can be generated from pubspec', () {
    final directory = Directory.systemTemp.createTempSync('sundial-version-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final path = '${directory.path}/app_version.dart';
    const version = ReleaseVersion(major: 3, minor: 0, build: 60);

    writeAppVersion(version, path: path);
    validateAppVersion(version, appVersionPath: path);
    expect(readAppVersion(path: path), '3');
  });

  test('the public release workflow is tag-only and verifies production signatures', () {
    final workflow = File('.github/workflows/release.yml').readAsStringSync();
    expect(workflow, isNot(contains('workflow_dispatch:')));
    expect(workflow, contains('check-public-tag'));
    expect(workflow, contains('ANDROID_RELEASE_FINGERPRINT'));
    expect(workflow, contains(r'"$APKSIGNER" verify'));
    expect(workflow, contains(r"versionName='$DISPLAY_VERSION'"));
    expect(workflow, contains(r'ARMV7_CODE=$((BUILD_NUMBER + 1000))'));
    expect(workflow, contains(r'ARM64_CODE=$((BUILD_NUMBER + 2000))'));
    expect(workflow, contains(r'X86_64_CODE=$((BUILD_NUMBER + 4000))'));
    expect(workflow, contains(r'certificate SHA-256 digest: $ANDROID_RELEASE_SHA256'));
  });

  test('the documented signing fingerprint matches the release workflow', () {
    const fingerprint =
        '6D:E6:4E:EC:C0:5A:8C:75:DC:28:96:B9:E2:F6:DA:12:25:9D:AB:3B:1B:7B:C8:C7:A8:82:34:8D:BF:B2:41:44';
    final workflow = File('.github/workflows/release.yml').readAsStringSync();
    final docs = File('docs/release.md').readAsStringSync();
    final digest = fingerprint.toLowerCase().replaceAll(':', '');
    expect(workflow, contains(fingerprint));
    expect(workflow, contains("ANDROID_RELEASE_SHA256: '$digest'"));
    expect(docs, contains(fingerprint));
  });

  test('public release tags must be integer versions', () {
    const stable = ReleaseVersion(major: 1, minor: 0, build: 10);
    const nightly = ReleaseVersion(major: 1, minor: 43, build: 44);

    expect(stable.isNightly, isFalse);
    expect(nightly.isNightly, isTrue);
    expect(() => validatePublicTag(stable, 'v1'), returnsNormally);
    expect(() => validatePublicTag(stable, 'v2'), throwsStateError);
    expect(() => validateTag(nightly, 'v1.43'), returnsNormally);
    expect(() => validatePublicTag(nightly, 'v1.43'), throwsStateError);
  });
}
