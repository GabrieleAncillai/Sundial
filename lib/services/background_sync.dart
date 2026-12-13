import 'dart:io';

import 'package:flutter/services.dart';

/// Keeps the Android process out of the app freezer while online features are
/// on, so a paired device can still reach the LAN endpoint when the planner is
/// in the background.
///
/// Android freezes a cached app and can close its sockets, which is why a phone
/// could report itself online while nothing answered. A foreground service
/// keeps the Dart isolate running. The desktop has no equivalent state, so its
/// implementation does nothing.
abstract class BackgroundSync {
  Future<void> start();

  Future<void> stop();
}

class NoopBackgroundSync implements BackgroundSync {
  const NoopBackgroundSync();

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}
}

/// Bridges to the `SyncForegroundService` on Android.
///
/// A failure is never fatal: the planner keeps serving while the app is open,
/// which is exactly the behavior without the service.
class AndroidBackgroundSync implements BackgroundSync {
  const AndroidBackgroundSync({this.supported, MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'sundial/sync_service';

  /// Test seam; null means "ask the platform".
  final bool? supported;
  final MethodChannel _channel;

  bool get _isSupported => supported ?? Platform.isAndroid;

  @override
  Future<void> start() => _invoke('start');

  @override
  Future<void> stop() => _invoke('stop');

  Future<void> _invoke(String method) async {
    if (!_isSupported) return;
    try {
      await _channel.invokeMethod<bool>(method);
    } on MissingPluginException {
      // A build without the native side still syncs while it is open.
    } on PlatformException {
      // Android 12+ refuses a start from the background. The next resume
      // applies the setting again.
    }
  }
}
