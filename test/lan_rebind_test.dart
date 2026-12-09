import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/sync/lan_server.dart';

void main() {
  InternetAddress address(String value) => InternetAddress(value);

  group('LAN rebind detection', () {
    test('keeps loopback while the device has no private IPv4 address', () {
      expect(LanServer.bindingIsStale(boundAddress: '127.0.0.1', privateAddresses: const []), isFalse);
    });

    test('leaves loopback for a private address when the LAN returns', () {
      expect(
        LanServer.bindingIsStale(boundAddress: '127.0.0.1', privateAddresses: [address('192.168.1.20')]),
        isTrue,
      );
    });

    test('keeps a private address the device still owns', () {
      expect(
        LanServer.bindingIsStale(
          boundAddress: '192.168.1.20',
          privateAddresses: [address('10.0.0.5'), address('192.168.1.20')],
        ),
        isFalse,
      );
    });

    test('rebinds when the bound address belongs to the old network', () {
      expect(
        LanServer.bindingIsStale(boundAddress: '192.168.1.20', privateAddresses: [address('10.0.0.5')]),
        isTrue,
      );
      expect(LanServer.bindingIsStale(boundAddress: '192.168.1.20', privateAddresses: const []), isTrue);
    });
  });
}
