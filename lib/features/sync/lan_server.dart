import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sundial_core/sundial_core.dart';

import '../../app_version.dart';
import '../../models/local_identity.dart';
import '../../models/paired_device.dart';
import '../../services/planner_repository.dart';
import '../media/media_store.dart';
import 'device_certificate.dart';
import 'pairing_crypto.dart';
import 'pairing_request.dart';
import 'remote_payload.dart';
import 'sync_models.dart';
import 'sync_store.dart';

class LanServerException implements Exception {
  const LanServerException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One IPv4 address as the platform reports it, with the interface that owns
/// it. The interface name decides whether a peer could ever dial the address.
typedef NetworkCandidate = ({String interfaceName, String address});

/// A small HTTPS endpoint for pairing and for read-only queries between the
/// user's own devices.
///
/// The certificate is self-signed and pinned by the peer's fingerprint. Every
/// query is signed with the paired device's shared key and a timestamped nonce.
/// The server never merges or writes remote data; it only answers queries over
/// the local repository.
class LanServer {
  LanServer({
    required this._repository,
    required this._syncStore,
    required this._deviceTimeZone,
    DateTime Function()? clock,
    Future<List<NetworkCandidate>> Function()? networkCandidates,
  }) : _clock = clock ?? DateTime.now,
       _networkCandidates = networkCandidates ?? _listNetworkCandidates;

  /// Protocol 6 replaces the plaintext pairing code with a KDE Connect style
  /// verification code derived from both certificate fingerprints and a fresh
  /// nonce, and binds the pairing exchange to the guest's TLS client
  /// certificate. Protocol 5 added the journal entities.
  static const protocolVersion = 6;
  static const pairRequestTtl = Duration(minutes: 5);
  static const _pairRequestLimit = 5;

  final PlannerRepository _repository;
  final SyncStore _syncStore;
  final String Function() _deviceTimeZone;
  final DateTime Function() _clock;
  final Future<List<NetworkCandidate>> Function() _networkCandidates;

  HttpServer? _server;
  SecurityContext? _context;
  String _address = '';
  LocalIdentity? _identity;
  String _fingerprint = '';
  _IncomingPairingRequest? _incomingRequest;
  int _pairRequestAttempts = 0;
  DateTime? _pairRequestWindowStart;
  DateTime? _lastLivenessAt;
  bool _lastLiveness = false;
  final _pairedEvents = StreamController<PairedDevice>.broadcast();
  final _incomingRequests = StreamController<PairingRequest>.broadcast();
  final Map<String, Map<String, DateTime>> _nonces = {};
  int _activeRequests = 0;

  /// A LAN device should never own more than a handful of sockets. Bounding
  /// concurrent handlers also bounds the slow-body and slow-response work an
  /// unauthenticated peer can create.
  static const maxConcurrentRequests = 64;
  static const _bodyReadTimeout = Duration(seconds: 15);

  Stream<PairedDevice> get pairedDevices => _pairedEvents.stream;

  /// Requests that arrived while the server was running. Only one request is
  /// held at a time; approving or rejecting it is done by the local user.
  Stream<PairingRequest> get incomingRequests => _incomingRequests.stream;

  PairingRequest? get pendingPairingRequest {
    _expireIncoming();
    final active = _incomingRequest;
    if (active == null || active.status != PairingRequestStatus.pending) return null;
    return _snapshot(active);
  }

  int get port => _server?.port ?? 0;

  /// The private IPv4 address the HTTPS server is bound to. Empty when the
  /// server is stopped.
  String get address => _address;

  Future<int> start({required LocalIdentity identity, int port = 0, InternetAddress? address}) async {
    final existing = _server;
    if (existing != null) {
      // A live endpoint is reused. A dead one is dropped first: Android can
      // close the socket of a backgrounded app, and returning the old port
      // would keep the UI online while nothing answers.
      if (await _acceptingConnections()) return existing.port;
      await stop();
    }
    _identity = identity;
    _fingerprint = await fingerprintOfCertificatePem(identity.certificatePem);

    final context = SecurityContext(withTrustedRoots: false)
      ..useCertificateChainBytes(utf8.encode(identity.certificatePem))
      ..usePrivateKeyBytes(utf8.encode(identity.privateKeyPem));
    final bindAddress = address ?? await _privateBindAddress();
    // The server asks for a client certificate when the peer offers one. Until
    // a pairing request trusts the guest certificate, unpaired clients present
    // none and only reach the handlers that explicitly require it.
    final server = await HttpServer.bindSecure(
      bindAddress,
      port,
      context,
      requestClientCertificate: true,
      shared: false,
    );
    server.idleTimeout = const Duration(seconds: 30);
    _server = server;
    _context = context;
    _address = server.address.address;
    _lastLiveness = true;
    _lastLivenessAt = _clock().toUtc();
    server.listen(_handle, onError: (Object _) {});
    return server.port;
  }

  Future<void> stop() async {
    _incomingRequest = null;
    _pairRequestAttempts = 0;
    _pairRequestWindowStart = null;
    _lastLiveness = false;
    _lastLivenessAt = null;
    final server = _server;
    // Clear the state before closing: a platform that already dropped the
    // socket can make `close` throw, and the service must never keep believing
    // it is still serving.
    _server = null;
    _context = null;
    _address = '';
    if (server == null) return;
    try {
      await server.close(force: true);
    } on Object {
      // The socket is gone either way.
    }
  }

  Future<void> dispose() async {
    await stop();
    await _pairedEvents.close();
    await _incomingRequests.close();
  }

  /// Marks a pending request as rejected. Returns null when the id is unknown
  /// or the request is no longer pending.
  PairingRequest? rejectPairingRequest(String id) {
    _expireIncoming();
    final active = _incomingRequest;
    if (active == null || active.id != id || active.status != PairingRequestStatus.pending) {
      return null;
    }
    active.status = PairingRequestStatus.rejected;
    final snapshot = _snapshot(active);
    _incomingRequests.add(snapshot);
    return snapshot;
  }

  /// Marks a pending request as approved. The PIN is verified by the caller
  /// before this point; this method only changes the request state.
  PairingRequest? approvePairingRequest(String id) {
    _expireIncoming();
    final active = _incomingRequest;
    if (active == null || active.id != id || active.status != PairingRequestStatus.pending) {
      return null;
    }
    active.status = PairingRequestStatus.approved;
    active.approvalToken = PairingCrypto.randomBase64Url(24);
    _pairRequestAttempts = 0;
    _pairRequestWindowStart = null;
    final snapshot = _snapshot(active);
    _incomingRequests.add(snapshot);
    return snapshot;
  }

  /// Bind to a private LAN address, never every interface. A device with no
  /// reachable private IPv4 address (for example a VPN-only host or a machine
  /// whose only private addresses belong to container bridges) stays on
  /// loopback so the endpoint is not exposed to a public or tethered network.
  Future<InternetAddress> _privateBindAddress() async {
    try {
      final preferred = preferredAddressFor(await _networkCandidates());
      if (preferred != null) return InternetAddress(preferred);
    } on Object {
      // Fall through to loopback; discovery can still work on localhost.
    }
    return InternetAddress.loopbackIPv4;
  }

  static Future<List<NetworkCandidate>> _listNetworkCandidates() async {
    final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
    return [
      for (final interface in interfaces)
        for (final address in interface.addresses) (interfaceName: interface.name, address: address.address),
    ];
  }

  /// Picks the address a peer on the same LAN can actually dial.
  ///
  /// Enumeration order alone is not trustworthy. A host that runs Docker
  /// exposes private addresses on container bridges (`172.17.0.0/16` and
  /// friends) that no other device can reach, and a phone can list a cellular
  /// interface next to Wi-Fi. A physical LAN interface wins, then any other
  /// non-container interface, then a VPN. Container and loopback candidates are
  /// ignored: binding one would look healthy and serve nobody.
  static String? preferredAddressFor(Iterable<NetworkCandidate> candidates) {
    String? best;
    var bestRank = _ignoredRank;
    for (final candidate in candidates) {
      final address = InternetAddress.tryParse(candidate.address);
      if (address == null || address.type != InternetAddressType.IPv4) continue;
      if (!_isPrivateAddress(address)) continue;
      final rank = _interfaceRank(candidate.interfaceName);
      if (rank >= _ignoredRank) continue;
      if (rank < bestRank) {
        best = candidate.address;
        bestRank = rank;
      }
    }
    return best;
  }

  /// Whether the endpoint has to move: the device gained, lost or changed its
  /// LAN address, or the listening socket is gone even though the address is
  /// still assigned.
  static bool bindingIsStale({required String boundAddress, required String? preferredAddress}) =>
      boundAddress != (preferredAddress ?? InternetAddress.loopbackIPv4.address);

  /// True when the listening socket still accepts a connection.
  ///
  /// Android closes the sockets of a backgrounded app while the Dart objects
  /// survive, so the service keeps reporting an online endpoint that no peer
  /// can reach. A self-connect is the only portable proof that the socket is
  /// still there; a closed one fails immediately with `ECONNREFUSED`.
  Future<bool> isAcceptingConnections() => _acceptingConnections();

  Future<bool> _acceptingConnections() async {
    final server = _server;
    if (server == null) return false;
    final address = _address;
    if (address.isEmpty) return false;
    final now = _clock().toUtc();
    final checkedAt = _lastLivenessAt;
    if (checkedAt != null && now.difference(checkedAt).abs() < const Duration(seconds: 5)) {
      return _lastLiveness;
    }
    _lastLivenessAt = now;
    var alive = false;
    try {
      final socket = await Socket.connect(address, server.port, timeout: const Duration(seconds: 3));
      socket.destroy();
      alive = true;
    } on Object {
      alive = false;
    }
    _lastLiveness = alive;
    return alive;
  }

  static const _ignoredRank = 4;
  static const _lanPrefixes = ['wl', 'wlan', 'eth', 'en', 'enp', 'eno', 'ens', 'wlp', 'wls', 'wlo'];
  static const _vpnPrefixes = [
    'tun',
    'tap',
    'wg',
    'ppp',
    'utun',
    'tailscale',
    'zt',
    'rmnet',
    'ccmni',
    'clat',
  ];
  static final _virtualPattern = RegExp(
    r'^(docker|veth|virbr|vmnet|vboxnet|lxc|lxd|podman|cni|flannel|cali|dummy|p2p|sit|ip6tnl|ifb|kube)',
  );
  static final _containerBridge = RegExp(r'^br-[0-9a-f]{12}$');

  static int _interfaceRank(String name) {
    final lower = name.toLowerCase();
    if (lower == 'lo') return _ignoredRank;
    if (_containerBridge.hasMatch(lower) || _virtualPattern.hasMatch(lower)) return _ignoredRank;
    if (_vpnPrefixes.any(lower.startsWith)) return 2;
    if (_lanPrefixes.any(lower.startsWith)) return 0;
    return 1;
  }

  /// True when the listening socket needs to move: the bound address is no
  /// longer the one a peer could dial, or a previous rebind left the server
  /// stopped.
  ///
  /// Checked on resume, on every refresh and by the periodic refresh timer, so
  /// a Wi-Fi, hotspot or VPN switch recovers without restarting the app.
  Future<bool> needsRebind() async {
    if (_server == null) return true;
    String? preferred;
    try {
      preferred = preferredAddressFor(await _networkCandidates());
    } on Object {
      // Interface enumeration failed. Keep the current binding and retry on
      // the next check instead of flapping to loopback.
      return false;
    }
    if (bindingIsStale(boundAddress: _address, preferredAddress: preferred)) return true;
    return !await _acceptingConnections();
  }

  static bool _isPrivateAddress(InternetAddress address) {
    final bytes = address.rawAddress;
    if (bytes.length != 4) return false;
    if (bytes[0] == 10) return true;
    if (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) return true;
    if (bytes[0] == 192 && bytes[1] == 168) return true;
    return false;
  }

  Future<void> _handle(HttpRequest request) async {
    if (_activeRequests >= maxConcurrentRequests) {
      try {
        await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'busy'});
      } on Object {
        // The peer closed before the rejection could be written.
      }
      return;
    }
    _activeRequests++;
    try {
      final remote = request.connectionInfo?.remoteAddress;
      if (remote != null && !remote.isLoopback && !_isPrivateAddress(remote)) {
        await _json(request.response, HttpStatus.forbidden, {'error': 'private_network_only'});
        return;
      }
      final path = request.uri.path;
      if (request.method == 'GET' && path == '/sundial/v1/info') {
        await _handleInfo(request);
        return;
      }
      if (request.method == 'POST' && path == '/sundial/v1/pair/request') {
        await _handlePairRequest(request);
        return;
      }
      if (request.method == 'GET' && path.startsWith('/sundial/v1/pair/request/')) {
        await _handlePairRequestStatus(request, path.substring('/sundial/v1/pair/request/'.length));
        return;
      }
      if (request.method == 'POST' && path == '/sundial/v1/pair') {
        await _handlePair(request);
        return;
      }
      if (request.method == 'POST' && path == '/sundial/v1/sync/snapshot') {
        await _handleSyncSnapshot(request);
        return;
      }
      if (request.method == 'POST' && path == '/sundial/v1/sync/changes') {
        await _handleSyncChanges(request);
        return;
      }
      if (request.method == 'POST' && path == '/sundial/v1/sync/media') {
        await _handleSyncMedia(request);
        return;
      }
      if (request.method == 'GET' && path == '/sundial/v1/query') {
        await _handleQuery(request);
        return;
      }
      await _json(request.response, HttpStatus.notFound, {'error': 'not_found'});
    } catch (_) {
      try {
        await _json(request.response, HttpStatus.badRequest, {'error': 'bad_request'});
      } on Object {
        // The peer closed the connection (a liveness probe, for example) or the
        // response was already sent; nothing left to write.
      }
    } finally {
      _activeRequests--;
    }
  }

  Future<void> _handleInfo(HttpRequest request) async {
    final identity = _identity;
    if (identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    // No identity here: this endpoint is reachable before pairing. The
    // certificate fingerprint is public and is checked by the client. Device
    // identity is returned only in the authenticated pair response.
    await _json(request.response, HttpStatus.ok, {
      'app': 'sundial',
      'version': appVersion,
      'protocol': protocolVersion,
      'fingerprint': _fingerprint,
      'pairing': pendingPairingRequest != null,
      'port': port,
    });
  }

  Future<void> _handlePairRequest(HttpRequest request) async {
    final identity = _identity;
    if (identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }

    final now = _clock().toUtc();
    _expireIncoming();
    final active = _incomingRequest;
    if (active != null &&
        (active.status == PairingRequestStatus.pending || active.status == PairingRequestStatus.approved)) {
      await _json(request.response, HttpStatus.tooManyRequests, {'error': 'pairing_busy'});
      return;
    }
    if (!_countPairRequest(now)) {
      await _json(request.response, HttpStatus.tooManyRequests, {'error': 'rate_limited'});
      return;
    }

    final body = await _readBody(request);
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_request'});
      return;
    }

    final requestId = decoded['requestId'];
    final nonce = decoded['nonce'];
    final timestamp = decoded['timestamp'];
    final certificatePem = decoded['certificatePem'];
    final username = decoded['username'];
    final deviceId = decoded['deviceId'];
    final deviceName = decoded['deviceName'];
    final guestFingerprint = decoded['fingerprint'];
    final guestPort = decoded['port'];
    final datasetId = decoded['datasetId'];
    final hasUserData = decoded['hasUserData'];
    if (requestId is! String ||
        !_validRequestId(requestId) ||
        nonce is! String ||
        !_validNonce(nonce) ||
        timestamp is! int ||
        (now.millisecondsSinceEpoch - timestamp).abs() > pairRequestTtl.inMilliseconds ||
        certificatePem is! String ||
        certificatePem.length > 8192 ||
        username is! String ||
        username.trim().isEmpty ||
        username.length > 64 ||
        deviceId is! String ||
        deviceId.isEmpty ||
        deviceId.length > 128 ||
        deviceId == identity.deviceId ||
        deviceName is! String ||
        deviceName.trim().isEmpty ||
        deviceName.length > 128 ||
        guestFingerprint is! String ||
        !_validFingerprint(guestFingerprint) ||
        guestPort is! int ||
        guestPort < 0 ||
        guestPort > 65535 ||
        datasetId is! String ||
        datasetId.isEmpty ||
        datasetId.length > 128 ||
        hasUserData is! bool) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_request'});
      return;
    }
    if (username.trim().toLowerCase() != identity.username.toLowerCase()) {
      await _json(request.response, HttpStatus.forbidden, {'error': 'username_mismatch'});
      return;
    }
    // The PEM is public but must actually belong to the claimed device: its
    // certificate fingerprint is what the user compares in the verification
    // code, and the same certificate has to be presented over TLS to finish.
    if (fingerprintOfPemSync(certificatePem) != guestFingerprint ||
        !certificateMatchesDevice(certificatePem, deviceId: deviceId)) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_certificate'});
      return;
    }

    final localDatasetId = await _repository.ensureSyncDatasetId();
    final remoteHost = request.connectionInfo?.remoteAddress.address ?? '';
    final incoming = _IncomingPairingRequest(
      id: requestId,
      nonce: nonce,
      verificationCode: PairingCrypto.verificationCode(
        hostFingerprint: _fingerprint,
        guestFingerprint: guestFingerprint,
        nonce: nonce,
      ),
      username: username.trim(),
      deviceId: deviceId,
      deviceName: deviceName.trim(),
      certificateFingerprint: guestFingerprint,
      certificatePem: certificatePem,
      host: remoteHost,
      port: guestPort,
      datasetId: datasetId,
      hasUserData: hasUserData,
      datasetMatches: datasetId == localDatasetId,
      receivedAt: now,
      expiresAt: now.add(pairRequestTtl),
    );
    // Trust the guest certificate just for this TLS server. The status and
    // /pair handlers still require that the presented certificate matches the
    // active request, and a new request replaces the active one.
    try {
      _context?.setTrustedCertificatesBytes(utf8.encode(certificatePem));
    } on Object {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_certificate'});
      return;
    }
    _incomingRequest = incoming;
    _incomingRequests.add(_snapshot(incoming));
    await _json(request.response, HttpStatus.ok, {
      'ok': true,
      'requestId': requestId,
      'expiresAt': incoming.expiresAt.toIso8601String(),
      'verificationCode': incoming.verificationCode,
    });
  }

  Future<void> _handlePairRequestStatus(HttpRequest request, String rawId) async {
    final identity = _identity;
    if (identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    String id;
    try {
      id = Uri.decodeComponent(rawId);
    } on ArgumentError {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_request'});
      return;
    }
    _expireIncoming();
    final active = _incomingRequest;
    if (active == null || active.id != id) {
      await _json(request.response, HttpStatus.notFound, {'error': 'unknown_request'});
      return;
    }
    if (!_hasGuestCertificate(request, active.certificateFingerprint)) {
      await _json(request.response, HttpStatus.forbidden, {'error': 'certificate_required'});
      return;
    }

    final payload = <String, Object?>{
      'status': active.status.name,
      'expiresAt': active.expiresAt.toIso8601String(),
    };
    if (active.status == PairingRequestStatus.approved) {
      payload.addAll({
        'approvalToken': active.approvalToken,
        'deviceId': identity.deviceId,
        'deviceName': identity.deviceName,
        'username': identity.username,
        'fingerprint': _fingerprint,
        'port': port,
        'datasetId': await _repository.ensureSyncDatasetId(),
        'hasUserData': await _repository.hasUserData(),
      });
    }
    await _json(request.response, HttpStatus.ok, payload);
  }

  Future<void> _handlePair(HttpRequest request) async {
    final identity = _identity;
    if (identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    _expireIncoming();
    final active = _incomingRequest;
    if (active == null ||
        active.status != PairingRequestStatus.approved ||
        active.approvalToken == null ||
        active.consumed) {
      await _json(request.response, HttpStatus.forbidden, {'error': 'pairing_closed'});
      return;
    }
    if (!_hasGuestCertificate(request, active.certificateFingerprint)) {
      await _json(request.response, HttpStatus.forbidden, {'error': 'certificate_required'});
      return;
    }

    final body = await _readBody(request);
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_request'});
      return;
    }

    final requestId = decoded['requestId'];
    final approvalToken = decoded['approvalToken'];
    final username = decoded['username'];
    final deviceId = decoded['deviceId'];
    final deviceName = decoded['deviceName'];
    final guestFingerprint = decoded['fingerprint'];
    final guestPort = decoded['port'];
    final mac = decoded['mac'];
    final keyData = decoded['key'];
    if (requestId is! String ||
        requestId != active.id ||
        approvalToken is! String ||
        !PairingCrypto.constantTimeStringEquals(approvalToken, active.approvalToken!) ||
        username is! String ||
        username.trim().toLowerCase() != active.username.toLowerCase() ||
        deviceId is! String ||
        deviceId != active.deviceId ||
        deviceName is! String ||
        guestFingerprint is! String ||
        guestFingerprint != active.certificateFingerprint ||
        guestPort is! int ||
        guestPort < 0 ||
        guestPort > 65535 ||
        mac is! String ||
        keyData is! Map) {
      await _json(request.response, HttpStatus.forbidden, {'error': 'pairing_rejected'});
      return;
    }

    final pairingKey = await PairingCrypto.derivePairingKey(
      hostFingerprint: _fingerprint,
      guestFingerprint: active.certificateFingerprint,
      nonce: active.nonce,
    );
    final message = PairingCrypto.pairRequestMessage(
      hostFingerprint: _fingerprint,
      guestFingerprint: active.certificateFingerprint,
      username: identity.username,
      guestDeviceId: active.deviceId,
      nonce: active.nonce,
    );
    if (!await PairingCrypto.verifyHmac(pairingKey, message, mac)) {
      await _json(request.response, HttpStatus.forbidden, {'error': 'pairing_rejected'});
      return;
    }

    final String sharedKey;
    try {
      sharedKey = await PairingCrypto.decryptSharedKey(
        pairingKeyBase64: pairingKey,
        payload: EncryptedPayload.fromJson(Map<String, Object?>.from(keyData)),
      );
      if (base64Decode(sharedKey).length != 32) {
        throw const FormatException('Shared key must be 32 bytes');
      }
    } on Object {
      await _json(request.response, HttpStatus.forbidden, {'error': 'pairing_rejected'});
      return;
    }

    final now = _clock().toUtc();
    final paired = PairedDevice(
      id: active.deviceId,
      name: active.deviceName,
      username: active.username,
      certificateFingerprint: active.certificateFingerprint,
      sharedKey: sharedKey,
      host: active.host,
      port: active.port,
      lastSeenAt: now,
      createdAt: now,
      updatedAt: now,
    );
    await _repository.savePairedDevice(paired);
    active.consumed = true;
    active.status = PairingRequestStatus.completed;
    active.approvalToken = null;
    _incomingRequests.add(_snapshot(active));

    final ack = await PairingCrypto.hmacBase64(
      sharedKey,
      PairingCrypto.pairAckMessage(
        hostFingerprint: _fingerprint,
        guestFingerprint: active.certificateFingerprint,
        nonce: active.nonce,
      ),
    );
    _pairedEvents.add(paired);
    await _json(request.response, HttpStatus.ok, {
      'ok': true,
      'mac': ack,
      'deviceId': identity.deviceId,
      'deviceName': identity.deviceName,
      'username': identity.username,
      'fingerprint': _fingerprint,
      'port': port,
      'datasetId': await _repository.ensureSyncDatasetId(),
      'hasUserData': await _repository.hasUserData(),
    });
  }

  Future<void> _handleQuery(HttpRequest request) async {
    final identity = _identity;
    if (identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }

    final paired = await _authenticatedDevice(request, body: '');
    if (paired == null) return;

    final now = _clock().toUtc();
    final query = request.uri.queryParameters;
    final timeZone = query['timeZone'] ?? _deviceTimeZone();
    if (!isKnownTimeZone(timeZone)) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_timezone'});
      return;
    }
    final today = localDateAt(now, timeZone);

    try {
      final Object? data = await _resource(query['resource'] ?? 'summary', query, timeZone, today);
      await _json(request.response, HttpStatus.ok, {
        'deviceId': identity.deviceId,
        'deviceName': identity.deviceName,
        'generatedAt': now.toIso8601String(),
        'data': data,
      });
    } on ArgumentError {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_request'});
    }
  }

  /// Reads and checks the shared-key signature on a peer request. Returns null
  /// after writing the error response, so the caller only handles success.
  Future<PairedDevice?> _authenticatedDevice(HttpRequest request, {required String body}) async {
    final deviceId = request.headers.value('x-sundial-device');
    final timestampRaw = request.headers.value('x-sundial-timestamp');
    final nonce = request.headers.value('x-sundial-nonce');
    final signature = request.headers.value('x-sundial-signature');
    if (deviceId == null || timestampRaw == null || nonce == null || signature == null) {
      await _json(request.response, HttpStatus.unauthorized, {'error': 'unauthorized'});
      return null;
    }
    final timestamp = int.tryParse(timestampRaw);
    if (timestamp == null) {
      await _json(request.response, HttpStatus.unauthorized, {'error': 'unauthorized'});
      return null;
    }
    final now = _clock().toUtc();
    final requestTime = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000, isUtc: true);
    if (now.difference(requestTime).abs() > const Duration(minutes: 5)) {
      await _json(request.response, HttpStatus.unauthorized, {'error': 'stale'});
      return null;
    }

    final devices = await _repository.readPairedDevices();
    PairedDevice? paired;
    for (final device in devices) {
      if (device.id == deviceId) {
        paired = device;
        break;
      }
    }
    if (paired == null) {
      await _json(request.response, HttpStatus.unauthorized, {'error': 'unauthorized'});
      return null;
    }

    final valid = await PairingCrypto.verifyRequest(
      sharedKeyBase64: paired.sharedKey,
      method: request.method,
      path: _signedPath(request),
      timestamp: timestamp,
      nonce: nonce,
      body: body,
      signatureBase64: signature,
    );
    if (!valid) {
      await _json(request.response, HttpStatus.unauthorized, {'error': 'unauthorized'});
      return null;
    }
    if (!_acceptNonce(deviceId, nonce, now)) {
      await _json(request.response, HttpStatus.unauthorized, {'error': 'replay'});
      return null;
    }
    return paired;
  }

  static String _signedPath(HttpRequest request) {
    final query = request.uri.query;
    return query.isEmpty ? request.uri.path : '${request.uri.path}?$query';
  }

  Future<void> _handleSyncSnapshot(HttpRequest request) async {
    if (_identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    final body = await _readBody(request);
    if (await _authenticatedDevice(request, body: body) == null) return;

    final decoded = _decodeSyncBody(body);
    if (decoded == null) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_request'});
      return;
    }
    final cursor = decoded['cursor'];
    if (cursor != null && cursor is! String) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_cursor'});
      return;
    }
    try {
      final page = await _syncStore.snapshotPage(
        cursor: cursor as String?,
        limit: _syncLimit(decoded['limit'], SyncStore.defaultSnapshotLimit),
      );
      await _json(request.response, HttpStatus.ok, page.toJson());
    } on SyncProtocolException {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_cursor'});
    }
  }

  Future<void> _handleSyncChanges(HttpRequest request) async {
    if (_identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    final body = await _readBody(request);
    if (await _authenticatedDevice(request, body: body) == null) return;

    final decoded = _decodeSyncBody(body);
    if (decoded == null) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_request'});
      return;
    }
    final since = decoded['since'];
    if (since is! int || since < 0) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_since'});
      return;
    }
    final page = await _syncStore.changesPage(
      since: since,
      limit: _syncLimit(decoded['limit'], SyncStore.defaultChangesLimit),
    );
    await _json(request.response, HttpStatus.ok, page.toJson());
  }

  /// Serves content-addressed images to a paired device. The request contains
  /// hashes only; the server never accepts a path and never logs bytes or file
  /// systems locations.
  Future<void> _handleSyncMedia(HttpRequest request) async {
    if (_identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    final body = await _readBody(request);
    if (await _authenticatedDevice(request, body: body) == null) return;

    final decoded = _decodeSyncBody(body);
    if (decoded == null || decoded['ids'] is! List) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'bad_media_request'});
      return;
    }
    final rawIds = decoded['ids'] as List;
    if (rawIds.length > MediaStore.maxIdsPerRequest) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'too_many_media_ids'});
      return;
    }
    final ids = <String>{};
    for (final raw in rawIds) {
      if (raw is! String || !isMediaId(raw)) {
        await _json(request.response, HttpStatus.badRequest, {'error': 'bad_media_id'});
        return;
      }
      ids.add(raw);
    }

    final media = <Map<String, Object?>>[];
    final missing = <String>[];
    var total = 0;
    for (final id in ids) {
      try {
        final blob = await _syncStore.readMedia(id);
        if (blob == null) {
          missing.add(id);
          continue;
        }
        total += blob.bytes.length;
        if (total > MediaStore.maxResponseBytes) {
          await _json(request.response, HttpStatus.badRequest, {'error': 'media_response_too_large'});
          return;
        }
        media.add(
          SyncMediaItem(
            id: blob.id,
            mime: blob.mime,
            byteSize: blob.bytes.length,
            bytes: blob.bytes,
          ).toJson(),
        );
      } on MediaTooLargeException {
        await _json(request.response, HttpStatus.badRequest, {'error': 'media_too_large'});
        return;
      }
    }
    await _json(request.response, HttpStatus.ok, {'media': media, 'missing': missing});
  }

  Map<String, dynamic>? _decodeSyncBody(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static int _syncLimit(Object? raw, int fallback) {
    if (raw is! int) return fallback;
    return raw.clamp(1, 2000).toInt();
  }

  Future<Object?> _resource(
    String resource,
    Map<String, String> query,
    String timeZone,
    LocalDate today,
  ) async {
    switch (resource) {
      case 'summary':
        return SyncPayloads.summary(repository: _repository, now: _clock(), timeZone: timeZone);
      case 'snapshot':
        return SyncPayloads.fullSnapshot(repository: _repository, now: _clock(), timeZone: timeZone);
      case 'spaces':
        return [for (final space in await _repository.watchSpaces().first) SyncPayloads.spaceJson(space)];
      case 'tags':
        return [for (final tag in await _repository.watchTags().first) SyncPayloads.tagJson(tag)];
      case 'home':
        return [for (final item in await _repository.watchHomeItems().first) SyncPayloads.homeItemJson(item)];
      case 'shopping':
        return [
          for (final item in await _repository.watchShoppingItems().first)
            SyncPayloads.shoppingItemJson(item),
        ];
      case 'entries':
        final range = _range(query, today);
        final entries = await _repository.loadEntries(range.$1, range.$2, timeZone);
        return [for (final entry in entries) SyncPayloads.occurrenceJson(entry)];
      case 'shifts':
        final range = _range(query, today);
        final shifts = await _repository.watchShifts(range.$1, range.$2, timeZone).first;
        return [for (final shift in shifts) SyncPayloads.shiftJson(shift)];
      default:
        throw ArgumentError.value(resource, 'resource', 'unknown resource');
    }
  }

  (LocalDate, LocalDate) _range(Map<String, String> query, LocalDate today) {
    final start = _dateOrNull(query['start']) ?? today;
    final end = _dateOrNull(query['end']) ?? start;
    if (end.isBefore(start) || end.differenceInDays(start) > 366) {
      throw ArgumentError('Invalid date range');
    }
    return (start, end);
  }

  static LocalDate? _dateOrNull(String? value) {
    if (value == null) return null;
    try {
      return LocalDate.parse(value);
    } on FormatException {
      return null;
    }
  }

  bool _acceptNonce(String deviceId, String nonce, DateTime now) {
    if (nonce.length < 8 || nonce.length > 128) return false;
    final seen = _nonces[deviceId] ??= <String, DateTime>{};
    seen.removeWhere((_, expires) => now.isAfter(expires));
    if (seen.containsKey(nonce)) return false;
    seen[nonce] = now.add(const Duration(minutes: 5));
    return true;
  }

  bool _countPairRequest(DateTime now) {
    final start = _pairRequestWindowStart;
    if (start == null || now.difference(start) > pairRequestTtl) {
      _pairRequestWindowStart = now;
      _pairRequestAttempts = 0;
    }
    _pairRequestAttempts++;
    return _pairRequestAttempts <= _pairRequestLimit;
  }

  void _expireIncoming() {
    final active = _incomingRequest;
    if (active == null ||
        (active.status != PairingRequestStatus.pending && active.status != PairingRequestStatus.approved)) {
      return;
    }
    if (_clock().toUtc().isBefore(active.expiresAt)) return;
    active.status = PairingRequestStatus.expired;
    active.approvalToken = null;
    _incomingRequests.add(_snapshot(active));
  }

  PairingRequest _snapshot(_IncomingPairingRequest request) => PairingRequest(
    id: request.id,
    verificationCode: request.verificationCode,
    nonce: request.nonce,
    username: request.username,
    deviceId: request.deviceId,
    deviceName: request.deviceName,
    certificateFingerprint: request.certificateFingerprint,
    host: request.host,
    port: request.port,
    datasetId: request.datasetId,
    hasUserData: request.hasUserData,
    datasetMatches: request.datasetMatches,
    receivedAt: request.receivedAt,
    expiresAt: request.expiresAt,
    status: request.status,
  );

  static bool _hasGuestCertificate(HttpRequest request, String expectedFingerprint) {
    final certificate = request.certificate;
    if (certificate == null) return false;
    final presented = fingerprintOfDerSync(certificate.der);
    return PairingCrypto.constantTimeStringEquals(presented, expectedFingerprint);
  }

  static bool _validNonce(String value) =>
      value.length >= 16 && value.length <= 64 && RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(value);

  static bool _validRequestId(String value) =>
      value.length >= 16 && value.length <= 128 && RegExp(r'^[A-Za-z0-9_\-]+$').hasMatch(value);

  static bool _validFingerprint(String value) => RegExp(r'^[0-9a-f]{64}$').hasMatch(value);

  Future<String> _readBody(HttpRequest request) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in request.timeout(_bodyReadTimeout)) {
      builder.add(chunk);
      if (builder.length > 1024 * 1024) {
        throw const LanServerException('Request too large');
      }
    }
    return utf8.decode(builder.takeBytes());
  }

  Future<void> _json(HttpResponse response, int status, Object body) async {
    response.statusCode = status;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }
}

class _IncomingPairingRequest {
  _IncomingPairingRequest({
    required this.id,
    required this.nonce,
    required this.verificationCode,
    required this.username,
    required this.deviceId,
    required this.deviceName,
    required this.certificateFingerprint,
    required this.certificatePem,
    required this.host,
    required this.port,
    required this.datasetId,
    required this.hasUserData,
    required this.datasetMatches,
    required this.receivedAt,
    required this.expiresAt,
  });

  final String id;
  final String nonce;
  final String verificationCode;
  final String username;
  final String deviceId;
  final String deviceName;
  final String certificateFingerprint;
  final String certificatePem;
  final String host;
  final int port;
  final String datasetId;
  final bool hasUserData;
  final bool datasetMatches;
  final DateTime receivedAt;
  final DateTime expiresAt;
  PairingRequestStatus status = PairingRequestStatus.pending;
  String? approvalToken;
  bool consumed = false;
}
