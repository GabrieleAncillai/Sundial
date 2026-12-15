import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/sync/identity_service.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  });

  test('PIN creation is digits-only, six to twelve long, and locked after five failures', () async {
    final database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(database.close);
    var now = DateTime.utc(2026, 11, 9, 12);
    final service = IdentityService(PlannerRepository(database), clock: () => now, certificateKeySize: 1024);

    await expectLater(
      service.create(username: 'tester', deviceName: 'Phone', pin: '4821'),
      throwsA(isA<IdentityException>()),
    );
    await expectLater(
      service.create(username: 'tester', deviceName: 'Phone', pin: '4821ab'),
      throwsA(isA<IdentityException>()),
    );
    expect(await service.read(), isNull);

    final identity = await service.create(username: 'tester', deviceName: 'Phone', pin: ' 482106 ');
    expect(await service.verifyPin(identity, '482106'), isTrue);

    for (var attempt = 0; attempt < IdentityService.maxPinAttempts; attempt++) {
      expect(await service.verifyPin(identity, '000000'), isFalse);
    }
    expect(await service.verifyPin(identity, '482106'), isFalse, reason: 'locked after five failures');

    now = now.add(IdentityService.pinLockout + const Duration(seconds: 1));
    expect(await service.verifyPin(identity, '482106'), isTrue);
  });
}
