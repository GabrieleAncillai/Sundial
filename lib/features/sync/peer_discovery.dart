import 'dart:async';
import 'dart:io';

import 'package:bonsoir/bonsoir.dart';

import '../../models/local_identity.dart';
import 'device_certificate.dart';

class DiscoveredPeer {
  const DiscoveredPeer({
    required this.deviceName,
    required this.fingerprint,
    required this.host,
    required this.port,
    this.lost = false,
  });

  final String deviceName;

  /// Pinned certificate fingerprint. This is the only stable peer identifier
  /// advertised before pairing, so discovery must match on it.
  final String fingerprint;
  final String host;
  final int port;

  /// The service left the network. [host] and [port] may still hold the last
  /// known values, so callers should match on [fingerprint].
  final bool lost;
}

abstract class PeerDiscovery {
  Stream<DiscoveredPeer> get peers;

  Future<void> start({required LocalIdentity identity, required int port, required String host});

  /// Re-queries the network without dropping the advertisement. The platform
  /// daemon can keep a stale answer after a peer moves networks; a fresh
  /// browse is the only portable way to force an update.
  Future<void> refresh();

  Future<void> stop();

  Future<void> dispose();
}

/// mDNS/DNS-SD advertisement and discovery through Bonsoir.
///
/// The plugin uses Android NSD, Apple Bonjour, Windows DNS-SD and Avahi on
/// Linux. Discovery is best effort: manual host and port pairing stays
/// available when the platform daemon is missing.
class BonsoirPeerDiscovery implements PeerDiscovery {
  static const serviceType = '_sundial._tcp';

  final _peers = StreamController<DiscoveredPeer>.broadcast();
  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _subscription;
  String? _selfFingerprint;

  @override
  Stream<DiscoveredPeer> get peers => _peers.stream;

  @override
  Future<void> start({required LocalIdentity identity, required int port, required String host}) async {
    // Re-registering without releasing the previous registration makes the
    // platform daemon keep the old TXT record alive under a renamed service
    // ("Honor 200 (2)"), so peers keep dialling an address from the network the
    // device already left.
    await stop();
    final fingerprint = await fingerprintOfCertificatePem(identity.certificatePem);
    _selfFingerprint = fingerprint;
    // The TXT address is the IPv4 the HTTPS server actually bound. Avahi on
    // Linux may resolve to an IPv6 link-local address first, which an
    // IPv4-only listener cannot answer.
    final service = BonsoirService(
      name: identity.deviceName,
      type: serviceType,
      port: port,
      attributes: {'fp': fingerprint, if (host.isNotEmpty) 'ip4': host},
    );

    final broadcast = BonsoirBroadcast(service: service, printLogs: false);
    await broadcast.initialize();
    await broadcast.start();
    _broadcast = broadcast;

    await _startBrowser();
  }

  Future<void> _startBrowser() async {
    final discovery = BonsoirDiscovery(type: serviceType, printLogs: false);
    await discovery.initialize();
    _subscription = discovery.eventStream?.listen(_onEvent);
    await discovery.start();
    _discovery = discovery;
  }

  @override
  Future<void> refresh() async {
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _discovery?.stop();
    } catch (_) {
      // The daemon may already have dropped the browse; a fresh one still
      // starts below.
    }
    _discovery = null;
    await _startBrowser();
  }

  void _onEvent(BonsoirDiscoveryEvent event) {
    switch (event) {
      case BonsoirDiscoveryServiceFoundEvent():
        final discovery = _discovery;
        if (discovery == null) return;
        unawaited(discovery.serviceResolver.resolveService(event.service).catchError((Object _) {}));
      case BonsoirDiscoveryServiceResolvedEvent():
        _emitPeer(event.service, lost: false);
      case BonsoirDiscoveryServiceUpdatedEvent():
        _emitPeer(event.service, lost: false);
      case BonsoirDiscoveryServiceLostEvent():
        _emitPeer(event.service, lost: true);
      default:
        break;
    }
  }

  void _emitPeer(BonsoirService service, {required bool lost}) {
    final fingerprint = service.attributes['fp'];
    if (fingerprint == null || fingerprint == _selfFingerprint) return;
    final host = resolvedHost(service);
    // Some platforms emit an updated event before the SRV record fills the
    // port. A port-less answer cannot be dialled and would overwrite a good
    // paired address, so wait for the complete resolve.
    if (!lost && (host == null || host.isEmpty || service.port <= 0)) return;
    _peers.add(
      DiscoveredPeer(
        deviceName: service.name,
        fingerprint: fingerprint,
        host: host ?? '',
        port: service.port,
        lost: lost,
      ),
    );
  }

  /// Prefers the address the platform resolved from the SRV/AAAA record.
  ///
  /// The TXT `ip4` hint is captured when the peer registers and stays stale
  /// until it re-registers, so a peer that moved networks can advertise its old
  /// address for a long time. The resolved record follows the peer. The hint is
  /// still the fallback for a daemon that resolves a dual-stack host to an IPv6
  /// link-local address an IPv4-only listener cannot answer, and for platforms
  /// that report a hostname instead of an address.
  static String? resolvedHost(BonsoirService service) {
    final host = service.host;
    if (host != null && host.isNotEmpty) {
      final address = InternetAddress.tryParse(host);
      if (address != null && address.type == InternetAddressType.IPv4) return host;
    }
    return service.attributes['ip4'] ?? host;
  }

  @override
  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _discovery?.stop();
    } catch (_) {
      // Best effort; the platform daemon owns the registration.
    }
    _discovery = null;
    try {
      await _broadcast?.stop();
    } catch (_) {
      // Best effort on a network that already went away.
    }
    _broadcast = null;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _peers.close();
  }
}
