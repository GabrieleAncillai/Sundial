import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/services/background_sync.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(AndroidBackgroundSync.channelName);
  final calls = <String>[];
  TestDefaultBinaryMessenger messenger() => TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;

  setUp(() {
    calls.clear();
    messenger().setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return true;
    });
  });

  tearDown(() => messenger().setMockMethodCallHandler(channel, null));

  test('starts and stops the Android service', () async {
    const background = AndroidBackgroundSync(supported: true);
    await background.start();
    await background.stop();
    expect(calls, ['start', 'stop']);
  });

  test('does nothing on a platform without the service', () async {
    const background = AndroidBackgroundSync(supported: false);
    await background.start();
    await background.stop();
    expect(calls, isEmpty);
  });

  test('a refused start never reaches the caller', () async {
    messenger().setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'sync_service_unavailable');
    });
    const background = AndroidBackgroundSync(supported: true);
    await expectLater(background.start(), completes);
  });

  test('a build without the native side never reaches the caller', () async {
    messenger().setMockMethodCallHandler(channel, null);
    const background = AndroidBackgroundSync(supported: true);
    await expectLater(background.start(), completes);
  });
}
