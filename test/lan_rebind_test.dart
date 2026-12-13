import 'package:bonsoir/bonsoir.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/sync/lan_server.dart';
import 'package:sundial/features/sync/peer_discovery.dart';

void main() {
  NetworkCandidate candidate(String name, String address) => (interfaceName: name, address: address);

  group('preferred bind address', () {
    test('ignores container bridges when a LAN interface exists', () {
      expect(
        LanServer.preferredAddressFor([
          candidate('br-14ab5458070c', '172.20.0.1'),
          candidate('br-98e52d3ce9ad', '172.19.0.1'),
          candidate('docker0', '172.17.0.1'),
          candidate('wlp3s0', '172.16.20.92'),
        ]),
        '172.16.20.92',
      );
    });

    test('returns null when every private address belongs to a container', () {
      expect(
        LanServer.preferredAddressFor([
          candidate('docker0', '172.17.0.1'),
          candidate('br-14ab5458070c', '172.20.0.1'),
        ]),
        isNull,
      );
    });

    test('prefers Wi-Fi over a cellular interface', () {
      expect(
        LanServer.preferredAddressFor([
          candidate('rmnet_data0', '10.5.244.164'),
          candidate('wlan0', '192.168.1.233'),
        ]),
        '192.168.1.233',
      );
    });

    test('keeps a VPN when it is the only private network', () {
      expect(LanServer.preferredAddressFor([candidate('tun0', '10.8.0.2')]), '10.8.0.2');
    });

    test('keeps a real bridge, which is a LAN interface on some hosts', () {
      expect(
        LanServer.preferredAddressFor([
          candidate('br0', '192.168.1.10'),
          candidate('wlp3s0', '192.168.1.20'),
        ]),
        '192.168.1.20',
      );
      expect(LanServer.preferredAddressFor([candidate('br0', '192.168.1.10')]), '192.168.1.10');
    });

    test('ignores public addresses', () {
      expect(LanServer.preferredAddressFor([candidate('wlp3s0', '93.44.1.5')]), isNull);
    });
  });

  group('rebind detection', () {
    test('stays on loopback while no LAN address exists', () {
      expect(LanServer.bindingIsStale(boundAddress: '127.0.0.1', preferredAddress: null), isFalse);
    });

    test('leaves loopback when a LAN address appears', () {
      expect(LanServer.bindingIsStale(boundAddress: '127.0.0.1', preferredAddress: '192.168.1.20'), isTrue);
    });

    test('keeps the address that is still preferred', () {
      expect(
        LanServer.bindingIsStale(boundAddress: '192.168.1.20', preferredAddress: '192.168.1.20'),
        isFalse,
      );
    });

    test('rebinds when the device moved to another network', () {
      expect(
        LanServer.bindingIsStale(boundAddress: '172.16.20.92', preferredAddress: '192.168.1.113'),
        isTrue,
      );
    });

    test('rebinds a container bridge that is no longer preferred', () {
      expect(LanServer.bindingIsStale(boundAddress: '172.20.0.1', preferredAddress: '192.168.1.113'), isTrue);
      expect(LanServer.bindingIsStale(boundAddress: '172.20.0.1', preferredAddress: null), isTrue);
    });
  });

  group('discovery host', () {
    BonsoirService service({String? host, Map<String, String> attributes = const {}}) =>
        BonsoirService.ignoreNorms(
          name: 'Honor 200',
          type: '_sundial._tcp',
          host: host,
          port: 41995,
          attributes: attributes,
        );

    test('prefers the resolved IPv4 over a stale TXT hint', () {
      expect(
        BonsoirPeerDiscovery.resolvedHost(
          service(host: '192.168.1.233', attributes: const {'ip4': '172.16.20.57'}),
        ),
        '192.168.1.233',
      );
    });

    test('falls back to the TXT hint when the resolved host is IPv6', () {
      expect(
        BonsoirPeerDiscovery.resolvedHost(
          service(host: 'fe80::1', attributes: const {'ip4': '192.168.1.233'}),
        ),
        '192.168.1.233',
      );
    });

    test('falls back to the TXT hint when the daemon reports a hostname', () {
      expect(
        BonsoirPeerDiscovery.resolvedHost(
          service(host: 'android.local', attributes: const {'ip4': '192.168.1.233'}),
        ),
        '192.168.1.233',
      );
    });
  });
}
