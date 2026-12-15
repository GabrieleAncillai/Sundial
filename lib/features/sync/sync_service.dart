import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../models/local_identity.dart';
import '../../models/paired_device.dart';
import '../../models/remote_snapshot.dart';
import '../../services/planner_repository.dart';
import 'device_certificate.dart';
import 'identity_service.dart';
import 'lan_client.dart';
import 'lan_server.dart';
import 'pairing_request.dart';
import 'peer_discovery.dart';
import 'sync_engine.dart';
import 'sync_models.dart';
import 'sync_store.dart';

/// One peer's replicated-sync status, independent of the transitional
/// read-only snapshot card.
class PeerSyncState {
  const PeerSyncState({
    this.lastPullAt,
    this.lastError,
    this.pulling = false,
    this.replacing = false,
    this.needsSource = false,
    this.remoteDatasetId,
    this.remoteEpoch,
    this.lastPulledSeq,
    this.lastContactAt,
    this.lastProbeAt,
    this.lastDiscoveredAt,
    this.lastProbeSucceeded,
    this.nearby = false,
    this.checking = false,
    this.presence = PeerPresence.unknown,
  });

  final DateTime? lastPullAt;
  final String? lastError;
  final bool pulling;
  final bool replacing;

  /// The peer belongs to a different plan. The user has to choose a source.
  final bool needsSource;
  final String? remoteDatasetId;
  final String? remoteEpoch;
  final int? lastPulledSeq;

  /// Last successful pull or presence probe.
  final DateTime? lastContactAt;

  /// Last completed presence probe, successful or not.
  final DateTime? lastProbeAt;

  /// Last mDNS announcement that matched this peer.
  final DateTime? lastDiscoveredAt;

  /// Whether the most recent presence probe reached the peer. Null before the
  /// first probe.
  final bool? lastProbeSucceeded;

  /// The peer is currently advertised on this network.
  final bool nearby;

  /// A presence probe is in flight.
  final bool checking;

  /// Connection state derived by [SyncService] when it emits the snapshot.
  final PeerPresence presence;

  PeerSyncState copyWith({
    DateTime? lastPullAt,
    Object? lastError = _unset,
    bool? pulling,
    bool? replacing,
    bool? needsSource,
    Object? remoteDatasetId = _unset,
    Object? remoteEpoch = _unset,
    int? lastPulledSeq,
    Object? lastContactAt = _unset,
    Object? lastProbeAt = _unset,
    Object? lastDiscoveredAt = _unset,
    Object? lastProbeSucceeded = _unset,
    bool? nearby,
    bool? checking,
    PeerPresence? presence,
  }) => PeerSyncState(
    lastPullAt: lastPullAt ?? this.lastPullAt,
    lastError: identical(lastError, _unset) ? this.lastError : lastError as String?,
    pulling: pulling ?? this.pulling,
    replacing: replacing ?? this.replacing,
    needsSource: needsSource ?? this.needsSource,
    remoteDatasetId: identical(remoteDatasetId, _unset) ? this.remoteDatasetId : remoteDatasetId as String?,
    remoteEpoch: identical(remoteEpoch, _unset) ? this.remoteEpoch : remoteEpoch as String?,
    lastPulledSeq: lastPulledSeq ?? this.lastPulledSeq,
    lastContactAt: identical(lastContactAt, _unset) ? this.lastContactAt : lastContactAt as DateTime?,
    lastProbeAt: identical(lastProbeAt, _unset) ? this.lastProbeAt : lastProbeAt as DateTime?,
    lastDiscoveredAt: identical(lastDiscoveredAt, _unset)
        ? this.lastDiscoveredAt
        : lastDiscoveredAt as DateTime?,
    lastProbeSucceeded: identical(lastProbeSucceeded, _unset)
        ? this.lastProbeSucceeded
        : lastProbeSucceeded as bool?,
    nearby: nearby ?? this.nearby,
    checking: checking ?? this.checking,
    presence: presence ?? this.presence,
  );

  /// Keeps the replication bookkeeping but forgets transport observations.
  /// Used when this device moved networks and every previous address belongs
  /// to the network it just left.
  PeerSyncState resetPresence() => PeerSyncState(
    lastPullAt: lastPullAt,
    lastError: lastError,
    pulling: pulling,
    replacing: replacing,
    needsSource: needsSource,
    remoteDatasetId: remoteDatasetId,
    remoteEpoch: remoteEpoch,
    lastPulledSeq: lastPulledSeq,
  );
}

/// Whether this device can currently reach a paired peer.
enum PeerPresence { unknown, online, offline }

const _unset = Object();

class PairingState {
  const PairingState({
    this.incoming,
    this.outgoing,
    this.error,
    this.lastPairedDeviceName,
    this.lastPairedDatasetMatches,
  });

  final PairingRequest? incoming;
  final OutgoingPairingRequest? outgoing;
  final String? error;
  final String? lastPairedDeviceName;

  /// Whether the last completed pairing shared this device's plan. Null when
  /// the information was unavailable.
  final bool? lastPairedDatasetMatches;
}

class SyncState {
  const SyncState({
    this.running = false,
    this.discoveryAvailable = false,
    this.port = 0,
    this.address = '',
    this.lanBound = false,
    this.rebinding = false,
    this.lastRefresh,
    this.error,
    this.snapshots = const <String, RemoteSnapshot>{},
    this.deviceErrors = const <String, String>{},
    this.peers = const <String, PeerSyncState>{},
    this.roster = const <String, SyncKnownDevice>{},
    this.replacing = false,
    this.discovered = const <DiscoveredPeer>[],
    this.pairing = const PairingState(),
  });

  final bool running;
  final bool discoveryAvailable;
  final int port;

  /// The address the LAN endpoint is bound to. Empty while the server is off.
  final String address;

  /// True when [address] is a private LAN address rather than loopback.
  final bool lanBound;

  /// The endpoint is being rebuilt after an interface change.
  final bool rebinding;
  final DateTime? lastRefresh;
  final String? error;
  final Map<String, RemoteSnapshot> snapshots;
  final Map<String, String> deviceErrors;
  final Map<String, PeerSyncState> peers;

  /// Public device cards learned from peers. The roster is advisory: a device
  /// still has to be paired directly before its changes arrive.
  final Map<String, SyncKnownDevice> roster;
  final bool replacing;
  final List<DiscoveredPeer> discovered;
  final PairingState pairing;
}

/// Starts the LAN server, advertises over mDNS, discovers peers and refreshes
/// read-only snapshots. A failure never touches the local plan.
class SyncService {
  /// A LAN address change should recover in seconds, not on the five-minute
  /// replica-refresh cadence. The check only reads interfaces; it does not
  /// generate network traffic until the address actually changed.
  static const networkCheckInterval = Duration(seconds: 15);

  /// How often a paired peer is checked when no pull has just proved it
  /// reachable. The probe is one tiny TLS request; it never reads plan data.
  static const presenceCheckInterval = Duration(seconds: 20);

  /// A peer that has not answered within this window is offline. Three probe
  /// intervals give a transient failure room to recover before the UI flips.
  static const presenceOnlineWindow = Duration(seconds: 60);

  /// mDNS is re-queried at most this often while a recently reachable peer is
  /// offline. This is the fallback when the platform daemon keeps a stale
  /// answer after the peer moved networks.
  static const discoveryRefreshInterval = Duration(seconds: 60);

  /// A peer that has been offline longer than this is probably switched off;
  /// stop re-querying mDNS for it.
  static const discoveryRecoveryWindow = Duration(minutes: 10);

  /// Successful probes update the persisted "last seen" row at most this
  /// often; the in-memory status still updates on every probe.
  static const presencePersistInterval = Duration(minutes: 1);

  SyncService({
    required this._repository,
    required this._identityService,
    required this._client,
    required this._server,
    required this._discovery,
    required this._store,
    required this._engine,
    this._backupBeforeReplace,
    DateTime Function()? clock,
    this._pairingPollInterval = const Duration(seconds: 2),
    this.presenceInterval = presenceCheckInterval,
  }) : _clock = clock ?? DateTime.now;

  final PlannerRepository _repository;
  final IdentityService _identityService;
  final LanClient _client;
  final LanServer _server;
  final PeerDiscovery _discovery;
  final SyncStore _store;
  final SyncEngine _engine;
  final Future<void> Function()? _backupBeforeReplace;
  final DateTime Function() _clock;
  final Duration _pairingPollInterval;

  /// Test seam: how often [checkPresence] probes a peer that has not just been
  /// contacted. Production uses [presenceCheckInterval].
  final Duration presenceInterval;

  final ValueNotifier<SyncState> state = ValueNotifier(const SyncState());
  final _pairedEvents = StreamController<PairedDevice>.broadcast();

  LocalIdentity? _identity;
  bool _running = false;
  bool _discoveryAvailable = false;
  int _port = 0;
  DateTime? _lastRefresh;
  String? _error;
  final Map<String, RemoteSnapshot> _snapshots = {};
  final Map<String, PeerSyncState> _peers = {};
  final Map<String, SyncKnownDevice> _roster = {};
  final Map<String, Future<void>> _devicePulls = {};
  final Map<String, DateTime> _lastQueried = {};
  List<DiscoveredPeer> _discovered = const [];
  final _applied = StreamController<SyncApplyResult>.broadcast();
  bool _replacing = false;
  bool _rebinding = false;
  bool _stopping = false;
  bool _checkingPresence = false;
  DateTime? _lastDiscoveryRefreshAt;
  Timer? _timer;
  Timer? _networkTimer;
  Timer? _presenceTimer;

  /// Batched side effects after a remote apply: the app shell listens and
  /// rebuilds reminders, reloads `weekStart` and refreshes the home widget.
  Stream<SyncApplyResult> get applyEvents => _applied.stream;

  PairingRequest? _incomingPairingRequest;
  OutgoingPairingRequest? _outgoingPairingRequest;
  String? _pairingError;
  String? _lastPairedDeviceName;
  bool? _lastPairedDatasetMatches;
  Timer? _pairPollTimer;
  bool _polling = false;
  int _pollFailures = 0;

  StreamSubscription<DiscoveredPeer>? _peerSubscription;
  StreamSubscription<PairedDevice>? _pairedSubscription;
  StreamSubscription<PairingRequest>? _incomingSubscription;

  LocalIdentity? get identity => _identity;

  /// Pairing requests that arrive while the server is running. The shell shows
  /// an approval card for each one.
  Stream<PairingRequest> get incomingPairingRequests => _server.incomingRequests;

  /// Completed pairings, from either side.
  Stream<PairedDevice> get pairedEvents => _pairedEvents.stream;

  Future<void> start() async {
    if (_running) {
      // App resume and a settings re-apply land here. The interface may have
      // changed while the service was running, so re-check before giving up.
      await rebindIfNetworkChanged();
      return;
    }
    await _restoreLocalState();
    final identity = await _identityService.read();
    _identity = identity;
    if (identity == null) {
      _error = 'identity_required';
      _emit();
      return;
    }
    try {
      _port = await _startServer(identity);
      _running = true;
      _error = null;
      _listenToServer();
      _emit();
      await _startDiscovery(identity);
      await refresh();
      _timer ??= Timer.periodic(const Duration(minutes: 5), (_) => refresh());
      _networkTimer ??= Timer.periodic(networkCheckInterval, (_) => rebindIfNetworkChanged());
      _presenceTimer ??= Timer.periodic(presenceInterval, (_) => unawaited(checkPresence()));
    } catch (error) {
      _running = false;
      _error = '$error';
      _emit();
    }
  }

  /// Reuses the last successful LAN port so a peer that learned the endpoint
  /// without mDNS can still reach this device after a restart. A busy or
  /// malformed stored port falls back to an ephemeral one and records it.
  Future<int> _startServer(LocalIdentity identity, {int? preferredPort}) async {
    final stored = (await _repository.readSettings())['syncServerPort'];
    final preferred = preferredPort ?? int.tryParse(stored ?? '');
    if (preferred != null && preferred >= 1024 && preferred <= 65535) {
      try {
        return await _server.start(identity: identity, port: preferred);
      } catch (_) {
        // Another app may hold the old port; an ephemeral one still works.
      }
    }
    final port = await _server.start(identity: identity);
    await _repository.writeSetting('syncServerPort', '$port');
    return port;
  }

  void _listenToServer() {
    _pairedSubscription ??= _server.pairedDevices.listen(_onPaired);
    _incomingSubscription ??= _server.incomingRequests.listen(_onIncomingPairingRequest);
  }

  Future<void> _startDiscovery(LocalIdentity identity) async {
    await _peerSubscription?.cancel();
    _peerSubscription = null;
    try {
      final address = _server.address;
      // Never advertise loopback as ip4: a peer would dial its own localhost.
      final advertisedHost = address == InternetAddress.loopbackIPv4.address ? '' : address;
      await _discovery.start(identity: identity, port: _port, host: advertisedHost);
      _discoveryAvailable = true;
      _peerSubscription = _discovery.peers.listen(_onPeer);
    } catch (error) {
      _discoveryAvailable = false;
      _error = 'Discovery unavailable: $error';
    }
    _emit();
  }

  Future<void> stop() async {
    _stopping = true;
    _timer?.cancel();
    _timer = null;
    _networkTimer?.cancel();
    _networkTimer = null;
    _presenceTimer?.cancel();
    _presenceTimer = null;
    _lastDiscoveryRefreshAt = null;
    _pairPollTimer?.cancel();
    _pairPollTimer = null;
    _outgoingPairingRequest = null;
    _incomingPairingRequest = null;
    _lastPairedDeviceName = null;
    _lastPairedDatasetMatches = null;
    _pairingError = null;
    try {
      await _peerSubscription?.cancel();
      _peerSubscription = null;
      await _pairedSubscription?.cancel();
      _pairedSubscription = null;
      await _incomingSubscription?.cancel();
      _incomingSubscription = null;
      try {
        await _discovery.stop();
      } catch (_) {
        // The platform daemon may already be gone; stopping is best effort.
      }
      await _server.stop();
    } finally {
      _running = false;
      _port = 0;
      _discovered = const [];
      for (final id in _peers.keys.toList()) {
        _peers[id] = _peers[id]!.resetPresence();
      }
      _stopping = false;
      _emit();
    }
  }

  Future<void> restart() async {
    await stop();
    await start();
  }

  Future<void> refresh() async {
    // Manual refresh, the periodic timer and app resume all pass through
    // here, which is the cheapest place to notice an interface change.
    await rebindIfNetworkChanged();
    final devices = await _repository.readPairedDevices();
    for (final device in devices) {
      await _refreshDevice(device);
    }
    _lastRefresh = _clock().toUtc();
    _emit();
  }

  Future<void> refreshDevice(String id) async {
    final devices = await _repository.readPairedDevices();
    for (final device in devices) {
      if (device.id == id) {
        await _refreshDevice(device);
        _emit();
        return;
      }
    }
  }

  /// Rebinds the HTTPS endpoint and re-advertises it when the device's
  /// private address changed, for example after switching Wi-Fi networks.
  /// Pairing state is preserved; only the transport is restarted.
  Future<bool> rebindIfNetworkChanged() async {
    final identity = _identity;
    if (!_running || _stopping || identity == null || _rebinding) return false;
    if (!await _server.needsRebind()) return false;
    _rebinding = true;
    var rebound = false;
    // The addresses and reaches observed on the old network are meaningless
    // now. Show the reconnect immediately instead of a stale green dot.
    for (final id in _peers.keys.toList()) {
      _peers[id] = _peers[id]!.resetPresence();
    }
    _lastDiscoveryRefreshAt = null;
    _emit();
    try {
      final previousPort = _port > 0 ? _port : null;
      await _server.stop();
      if (!_running || _stopping) {
        _port = 0;
        _emit();
        return false;
      }
      _port = await _startServer(identity, preferredPort: previousPort);
      // A stop may have finished while the new socket was binding. Never
      // leave a live endpoint behind a disabled sync switch.
      if (!_running || _stopping) {
        await _server.stop();
        _port = 0;
        _emit();
        return false;
      }
      // Addresses resolved on the old network are not valid on the new one.
      await _peerSubscription?.cancel();
      _peerSubscription = null;
      _discovered = const [];
      try {
        await _discovery.stop();
      } catch (_) {
        // The platform daemon may already be gone; restarting is best effort.
      }
      await _startDiscovery(identity);
      if (!_running || _stopping) {
        await _peerSubscription?.cancel();
        _peerSubscription = null;
        try {
          await _discovery.stop();
        } catch (_) {}
        await _server.stop();
        _port = 0;
        _discoveryAvailable = false;
        _emit();
        return false;
      }
      // Discovery will report the peer's new address. Clear the pull throttle
      // so that report pulls immediately instead of waiting for the window
      // started on the previous network.
      _lastQueried.clear();
      if (_discoveryAvailable) _error = null;
      rebound = true;
      _emit();
      return true;
    } catch (error) {
      if (_stopping || !_running) return false;
      _port = 0;
      _discoveryAvailable = false;
      _error = 'Network change: $error';
      _emit();
      // Keep _running true so the next refresh retries the bind instead of
      // leaving sync off until the user toggles it.
      return false;
    } finally {
      _rebinding = false;
      _emit();
      // A fresh probe restores the status pills within seconds instead of
      // waiting for the next scheduled check.
      if (rebound) unawaited(checkPresence(force: true));
    }
  }

  Future<void> _refreshDevice(PairedDevice device) {
    if (_replacing) return Future.value();
    // Serialize pulls per peer; a manual refresh joins the one already running
    // instead of creating a second write stream.
    final pending = _devicePulls[device.id];
    if (pending != null) return pending;
    final future = _pullDevice(device);
    _devicePulls[device.id] = future;
    return future.whenComplete(() {
      if (identical(_devicePulls[device.id], future)) _devicePulls.remove(device.id);
    });
  }

  Future<void> _pullDevice(PairedDevice device) async {
    final identity = _identity;
    if (identity == null) {
      await _setPeerError(device.id, 'identity_required');
      return;
    }
    if (device.host.isEmpty || device.port <= 0) {
      await _setPeerError(device.id, 'No address yet');
      return;
    }
    _updatePeer(device.id, (peer) => peer.copyWith(pulling: true, lastError: null));
    _emit();
    try {
      final pulled = await _engine.pull(device, localDeviceId: identity.deviceId);
      final stored = await _store.readPeerState(device.id);
      final fetchedAt = _clock().toUtc();
      _updatePeer(
        device.id,
        (peer) => peer.copyWith(
          lastPullAt: fetchedAt,
          remoteDatasetId: stored?.datasetId,
          remoteEpoch: stored?.peerEpoch,
          lastPulledSeq: stored?.lastPulledSeq,
          lastError: pulled.mediaError,
          lastContactAt: fetchedAt,
          lastProbeSucceeded: true,
          needsSource: false,
          pulling: false,
          replacing: false,
        ),
      );
      if (pulled.mediaError != null) {
        await _store.recordPeerError(peerDeviceId: device.id, error: pulled.mediaError!);
      }
      _lastQueried[device.id] = fetchedAt;
      await _repository.updatePairedDevicePresence(
        device.id,
        host: device.host,
        port: device.port,
        seenAt: fetchedAt,
      );
      if (pulled.changed) _applied.add(pulled.result);
      _mergeRoster(pulled.knownDevices, identity.deviceId);
    } on SyncDatasetMismatchException catch (error) {
      // A different plan is not an error: it is the signal for the source
      // choice on the Devices page. Keep the transitional preview working.
      final fetchedAt = _clock().toUtc();
      _updatePeer(
        device.id,
        (peer) => peer.copyWith(
          remoteDatasetId: error.remoteDatasetId,
          needsSource: true,
          lastError: null,
          lastContactAt: fetchedAt,
          lastProbeSucceeded: true,
          pulling: false,
          replacing: false,
        ),
      );
      await _store.recordPeerMismatch(peerDeviceId: device.id, datasetId: error.remoteDatasetId);
      await _refreshLegacySnapshot(device, identity);
    } catch (error) {
      await _setPeerError(device.id, '$error');
      await _store.recordPeerError(peerDeviceId: device.id, error: '$error');
      await _refreshLegacySnapshot(device, identity);
      // A sync error and an unreachable device are different problems. Probe
      // now so the connection pill does not keep showing a stale online state
      // until the next scheduled check.
      unawaited(checkPresence(force: true));
    }
    if (_running) _emit();
  }

  /// Transitional read-only preview shown while the sync UI is replaced.
  Future<void> _refreshLegacySnapshot(PairedDevice device, LocalIdentity identity) async {
    try {
      final data = await _client.snapshot(device, localDeviceId: identity.deviceId);
      final fetchedAt = _clock().toUtc();
      final snapshot = RemoteSnapshot.fromPayload(
        deviceId: device.id,
        deviceName: device.name,
        fetchedAt: fetchedAt,
        data: data,
      );
      _snapshots[device.id] = snapshot;
      await _repository.saveRemoteSnapshot(snapshot);
      _updatePeer(device.id, (peer) => peer.copyWith(lastContactAt: fetchedAt, lastProbeSucceeded: true));
      await _repository.updatePairedDevicePresence(
        device.id,
        host: device.host,
        port: device.port,
        seenAt: fetchedAt,
      );
      _lastQueried[device.id] = fetchedAt;
    } catch (error) {
      await _setPeerError(device.id, '$error');
    }
  }

  void _updatePeer(String id, PeerSyncState Function(PeerSyncState current) update) {
    _peers[id] = update(_peers[id] ?? const PeerSyncState());
  }

  /// Checks every paired peer that has not proved itself reachable recently.
  /// This is the lightweight connection indicator; it is independent of the
  /// heavier replica pull and keeps the Devices page honest after a network
  /// switch.
  Future<void> checkPresence({bool force = false}) async {
    if (!_running || _stopping || _rebinding || _checkingPresence) return;
    _checkingPresence = true;
    try {
      final devices = await _repository.readPairedDevices();
      if (!_running || _stopping) return;
      final now = _clock().toUtc();
      final due = <PairedDevice>[];
      for (final device in devices) {
        final peer = _peers[device.id];
        if (peer != null && (peer.pulling || peer.replacing)) continue;
        if (!force) {
          final probed = peer?.lastProbeAt;
          if (probed != null && now.difference(probed) < presenceInterval) continue;
          final contacted = peer?.lastContactAt;
          if (contacted != null && now.difference(contacted) < presenceInterval) continue;
        }
        due.add(device);
      }
      await Future.wait([for (final device in due) _probeDevice(device)]);
      await _refreshDiscoveryIfStale(now);
    } finally {
      _checkingPresence = false;
      if (_running) _emit();
    }
  }

  Future<void> _probeDevice(PairedDevice device) async {
    final now = _clock().toUtc();
    final wasOnline = _presenceFor(_peers[device.id] ?? const PeerSyncState(), now) == PeerPresence.online;
    _updatePeer(device.id, (peer) => peer.copyWith(checking: true));
    _emit();
    try {
      await _client.probe(device);
      if (!_running || _stopping) return;
      _updatePeer(
        device.id,
        (peer) =>
            peer.copyWith(lastProbeAt: now, lastProbeSucceeded: true, lastContactAt: now, checking: false),
      );
      final seenAt = device.lastSeenAt;
      if (seenAt == null || now.difference(seenAt.toUtc()) >= presencePersistInterval) {
        await _repository.updatePairedDevicePresence(
          device.id,
          host: device.host,
          port: device.port,
          seenAt: now,
        );
      }
      // A peer that just came back may have queued changes; pull now instead
      // of waiting for the five-minute timer.
      if (!wasOnline) await _refreshDevice(device);
    } catch (_) {
      if (!_running || _stopping) return;
      _updatePeer(
        device.id,
        (peer) => peer.copyWith(lastProbeAt: now, lastProbeSucceeded: false, checking: false),
      );
    }
    if (_running) _emit();
  }

  PeerPresence _presenceFor(PeerSyncState peer, DateTime now) {
    // A pull in flight does not prove reachability: the flag is set before the
    // request leaves, so an unreachable address would show "online" for the
    // whole timeout. Only a replacement keeps the pill green, because it is
    // reading from the peer while the local endpoint is down.
    if (peer.replacing) return PeerPresence.online;
    if (peer.lastProbeSucceeded == false) return PeerPresence.offline;
    final contact = peer.lastContactAt;
    if (contact == null) return PeerPresence.unknown;
    return now.difference(contact) <= presenceOnlineWindow ? PeerPresence.online : PeerPresence.offline;
  }

  /// The platform mDNS daemon can hold a stale answer after the peer moves
  /// networks. Re-query while a recently known peer is offline, at a bounded
  /// cadence so a powered-off device does not cause endless churn.
  Future<void> _refreshDiscoveryIfStale(DateTime now) async {
    if (!_discoveryAvailable) return;
    final recentlyKnown = _peers.values.any((peer) {
      final contact = peer.lastContactAt;
      return contact != null &&
          now.difference(contact) <= discoveryRecoveryWindow &&
          _presenceFor(peer, now) != PeerPresence.online;
    });
    if (!recentlyKnown) return;
    final last = _lastDiscoveryRefreshAt;
    if (last != null && now.difference(last) < discoveryRefreshInterval) return;
    _lastDiscoveryRefreshAt = now;
    try {
      await _discovery.refresh();
    } catch (_) {
      // Keep the current browser; the next probe or network check retries.
    }
  }

  Future<void> _setPeerError(String id, String error) async {
    // Every caller is a finished or failed pull. Clearing the busy flag here
    // is what re-enables Refresh and Unpair for a peer that went offline; a
    // copyWith that only sets lastError leaves the card in Syncing forever.
    _updatePeer(id, (peer) => peer.copyWith(lastError: error, pulling: false, replacing: false));
  }

  void _mergeRoster(Iterable<SyncKnownDevice> devices, String localDeviceId) {
    for (final device in devices) {
      if (device.deviceId == localDeviceId) continue;
      _roster[device.deviceId] = device;
    }
  }

  Future<void> _onPaired(PairedDevice device) async {
    _lastPairedDeviceName = device.name;
    _pairedEvents.add(device);
    await _refreshDevice(device);
    _emit();
  }

  /// Replaces this device's plan with [deviceId]'s staged snapshot.
  ///
  /// The local PIN authorizes the destructive action. When this device has user
  /// data, [backupBeforeReplace] must write a backup before anything is cleared;
  /// its failure aborts the replacement. The apply itself is transactional, so
  /// a staging or validation failure leaves the local plan intact.
  Future<void> replaceFromPeer(String deviceId, String pin) async {
    if (_replacing) throw const LanClientException('A replacement is already running');
    final identity = await _ensureIdentity();
    if (!await _identityService.verifyPin(identity, pin)) {
      throw const IdentityException('The PIN is not correct');
    }

    PairedDevice? peer;
    for (final device in await _repository.readPairedDevices()) {
      if (device.id == deviceId) {
        peer = device;
        break;
      }
    }
    if (peer == null) throw const LanClientException('That device is not paired');
    if (peer.host.isEmpty || peer.port <= 0) {
      throw const LanClientException('No known address for this device');
    }

    _replacing = true;
    _updatePeer(deviceId, (state) => state.copyWith(replacing: true, lastError: null));
    _emit();

    // Let a pull that already started finish before the plan is replaced; new
    // pulls are refused while `_replacing` is set.
    try {
      await Future.wait(_devicePulls.values.toList());
    } catch (_) {
      // A pull reports its own error through the peer state.
    }

    final wasRunning = _running;
    final wasServing = _port != 0;
    _timer?.cancel();
    _timer = null;
    try {
      if (wasServing) {
        await _peerSubscription?.cancel();
        _peerSubscription = null;
        try {
          await _discovery.stop();
        } catch (_) {
          // The platform daemon may already be gone.
        }
        await _server.stop();
        _running = false;
        _port = 0;
        _emit();
      }

      if (await _repository.hasUserData()) {
        final backup = _backupBeforeReplace;
        if (backup == null) {
          throw const LanClientException('A backup is required before replacing this plan');
        }
        await backup();
      }

      final staged = await _engine.stageSnapshot(peer, localDeviceId: identity.deviceId);
      // Images are staged before the target is cleared: a replacement either
      // carries its pictures or aborts with the old plan intact.
      await _engine.stageMedia(staged, peer, localDeviceId: identity.deviceId);
      final result = await _store.applyReplacement(staged, peerDeviceId: peer.id);
      _snapshots.clear();
      final replacedAt = _clock().toUtc();
      _updatePeer(
        deviceId,
        (_) => PeerSyncState(
          lastPullAt: replacedAt,
          remoteDatasetId: staged.datasetId,
          remoteEpoch: staged.epoch,
          lastPulledSeq: staged.nextSince,
          lastContactAt: replacedAt,
          lastProbeSucceeded: true,
        ),
      );
      _lastRefresh = _clock().toUtc();
      _mergeRoster(staged.knownDevices, identity.deviceId);
      for (final id in _peers.keys.toList()) {
        if (id != deviceId) _peers[id] = const PeerSyncState();
      }
      _applied.add(result);
    } finally {
      _replacing = false;
      _updatePeer(deviceId, (state) => state.copyWith(replacing: false));
      if (wasServing) {
        try {
          _port = await _server.start(identity: identity);
          _running = true;
          _listenToServer();
          await _startDiscovery(identity);
          _timer ??= Timer.periodic(const Duration(minutes: 5), (_) => refresh());
        } catch (error) {
          _error = '$error';
        }
      }
      _emit();
    }

    if (wasRunning) await refresh();
  }

  void _onIncomingPairingRequest(PairingRequest request) {
    _incomingPairingRequest = request.pending ? request : null;
    if (!request.pending && request.status != PairingRequestStatus.approved) {
      _pairingError = null;
    }
    _emit();
  }

  Future<void> _onPeer(DiscoveredPeer peer) async {
    if (!_running) return;
    if (!peer.lost) {
      if (!BonsoirPeerDiscovery.isPrivateIPv4(peer.host)) return;
      if (peer.port <= 0 || peer.port > 65535) return;
    }
    _discovered = [
      for (final existing in _discovered)
        if (existing.fingerprint != peer.fingerprint) existing,
      if (!peer.lost) peer,
    ];
    _emit();

    // Discovery advertises only the pinned certificate fingerprint, so that is
    // what identifies a peer after its IP address changes.
    final devices = await _repository.readPairedDevices();
    PairedDevice? paired;
    for (final device in devices) {
      if (device.certificateFingerprint == peer.fingerprint) {
        paired = device;
        break;
      }
    }
    if (paired == null) return;

    final now = _clock().toUtc();
    if (peer.lost) {
      _updatePeer(paired.id, (state) => state.copyWith(nearby: false));
      _emit();
      return;
    }
    final discoveredDevice = paired.copyWith(host: peer.host, port: peer.port);
    // Never persist an address learned from unauthenticated mDNS. Probe the
    // pinned certificate first; only a successful handshake makes it the
    // device's stored address. A spoofed record therefore cannot redirect
    // connections or overwrite a known-good address.
    try {
      await _client.probe(discoveredDevice);
    } catch (_) {
      // Spoofed or stale advertisement: ignore it and keep the stored address.
      return;
    }
    if (!_running || _stopping) return;
    // A new address is exactly the network-switch case: never let the pull
    // throttle keep dialling the address that just stopped existing.
    final moved = paired.host != peer.host || paired.port != peer.port;
    _updatePeer(paired.id, (state) => state.copyWith(nearby: true, lastDiscoveredAt: now));
    await _repository.updatePairedDevicePresence(paired.id, host: peer.host, port: peer.port, seenAt: now);
    final last = _lastQueried[paired.id];
    if (!moved && last != null && now.difference(last) < const Duration(seconds: 20)) {
      _emit();
      return;
    }
    await _refreshDevice(discoveredDevice);
    _emit();
  }

  /// Sends a pairing request. The peer shows an approval card and asks for its
  /// local PIN; this device polls until the request is answered.
  Future<OutgoingPairingRequest> requestPairing({
    required String host,
    required int port,
    String? displayName,
  }) async {
    final identity = await _ensureIdentity();
    await _ensureServer(identity);
    final fingerprint = await fingerprintOfCertificatePem(identity.certificatePem);
    final datasetId = await _repository.ensureSyncDatasetId();
    final hasUserData = await _repository.hasUserData();
    _pairingError = null;
    _lastPairedDeviceName = null;
    _lastPairedDatasetMatches = null;
    _emit();
    try {
      final request = await _client.requestPairing(
        identity: identity,
        myFingerprint: fingerprint,
        host: host,
        port: port,
        myServerPort: _port,
        datasetId: datasetId,
        hasUserData: hasUserData,
        displayName: displayName,
      );
      _outgoingPairingRequest = request;
      _emit();
      _startPairPolling(request, identity);
      return request;
    } catch (error) {
      _pairingError = '$error';
      _outgoingPairingRequest = null;
      _emit();
      rethrow;
    }
  }

  /// Approves an incoming request after checking the local PIN. The PIN never
  /// leaves this device.
  Future<PairingRequest> approvePairingRequest(String id, String pin) async {
    final identity = await _ensureIdentity();
    if (!await _identityService.verifyPin(identity, pin)) {
      throw const IdentityException('The PIN is not correct');
    }
    final approved = _server.approvePairingRequest(id);
    if (approved == null) {
      throw const IdentityException('The pairing request is no longer available');
    }
    return approved;
  }

  void rejectPairingRequest(String id) => _server.rejectPairingRequest(id);

  void cancelOutgoingPairing() {
    _pairPollTimer?.cancel();
    _pairPollTimer = null;
    _outgoingPairingRequest = null;
    _pairingError = null;
    _emit();
  }

  /// Clears the success card after the user acknowledges a completed pairing.
  void clearPairingResult() {
    _lastPairedDeviceName = null;
    _lastPairedDatasetMatches = null;
    _pairingError = null;
    _emit();
  }

  void _startPairPolling(OutgoingPairingRequest request, LocalIdentity identity) {
    _pairPollTimer?.cancel();
    _pollFailures = 0;
    _pairPollTimer = Timer.periodic(_pairingPollInterval, (_) => unawaited(_pollPairing(request, identity)));
    unawaited(_pollPairing(request, identity));
  }

  Future<void> _pollPairing(OutgoingPairingRequest request, LocalIdentity identity) async {
    if (_polling || _outgoingPairingRequest?.id != request.id) return;
    _polling = true;
    try {
      final status = await _client.readPairRequest(
        requestId: request.id,
        host: request.host,
        port: request.port,
        pinnedFingerprint: request.certificateFingerprint,
        identity: identity,
      );
      switch (status.status) {
        case PairingRequestStatus.pending:
          if (_clock().toUtc().isAfter(request.expiresAt)) {
            _failPairing('pairing_expired');
          }
        case PairingRequestStatus.approved:
          final token = status.approvalToken;
          if (token == null) {
            _failPairing('pairing_failed');
            break;
          }
          final myFingerprint = await fingerprintOfCertificatePem(identity.certificatePem);
          final result = await _client.completePairing(
            identity: identity,
            myFingerprint: myFingerprint,
            host: request.host,
            port: request.port,
            nonce: request.nonce,
            requestId: request.id,
            approvalToken: token,
            expectedFingerprint: request.certificateFingerprint,
            myServerPort: _port,
          );
          _pairPollTimer?.cancel();
          _pairPollTimer = null;
          final localDataset = await _repository.ensureSyncDatasetId();
          _lastPairedDatasetMatches = result.datasetId.isEmpty ? null : result.datasetId == localDataset;
          _lastPairedDeviceName = result.device.name;
          _outgoingPairingRequest = null;
          _pairingError = null;
          _pairedEvents.add(result.device);
          _emit();
          await _refreshDevice(result.device);
          _emit();
        case PairingRequestStatus.rejected:
          _failPairing('pairing_rejected');
        case PairingRequestStatus.expired:
          _failPairing('pairing_expired');
        case PairingRequestStatus.completed:
          _failPairing('pairing_already_completed');
      }
      _pollFailures = 0;
    } catch (error) {
      _pollFailures++;
      if (_pollFailures >= 5) {
        _failPairing('$error');
      }
    } finally {
      _polling = false;
    }
  }

  void _failPairing(String message) {
    _pairPollTimer?.cancel();
    _pairPollTimer = null;
    _outgoingPairingRequest = null;
    _pairingError = message;
    _emit();
  }

  Future<void> unpair(String id) async {
    await _repository.removePairedDevice(id);
    await _repository.deleteRemoteSnapshot(id);
    await _store.clearPeerState(id);
    _snapshots.remove(id);
    _peers.remove(id);
    _roster.remove(id);
    _lastQueried.remove(id);
    _emit();
  }

  /// Restores the last peer cursors and the transitional read-only snapshots.
  /// A peer that serves a different dataset is marked for a source choice.
  Future<void> _restoreLocalState() async {
    try {
      final devices = await _repository.readPairedDevices();
      final ids = {for (final device in devices) device.id};
      await _repository.pruneRemoteSnapshots(ids);
      final stored = await _repository.readRemoteSnapshots();
      _snapshots
        ..clear()
        ..addEntries(stored.map((snapshot) => MapEntry(snapshot.deviceId, snapshot)));

      final local = await _store.deviceState();
      final peerStates = await _store.readPeerStates();
      _peers.clear();
      for (final row in peerStates) {
        if (!ids.contains(row.peerDeviceId)) continue;
        final datasetId = row.datasetId.isEmpty ? null : row.datasetId;
        _peers[row.peerDeviceId] = PeerSyncState(
          lastPullAt: row.lastSyncedAt,
          lastError: row.lastError,
          remoteDatasetId: datasetId,
          remoteEpoch: row.peerEpoch.isEmpty ? null : row.peerEpoch,
          lastPulledSeq: row.lastPulledSeq,
          lastContactAt: row.lastSyncedAt,
          needsSource: datasetId != null && datasetId != local.datasetId,
        );
      }
      _emit();
    } catch (_) {
      // Peer status is display data; a failure must not block LAN startup.
    }
  }

  Future<LocalIdentity> _ensureIdentity() async {
    final identity = _identity ?? await _identityService.read();
    if (identity == null) throw const IdentityException('Set a username and PIN first');
    _identity = identity;
    return identity;
  }

  Future<void> _ensureServer(LocalIdentity identity) async {
    if (_port == 0) {
      _port = await _server.start(identity: identity);
      _running = true;
      _listenToServer();
      _emit();
    }
  }

  void dispose() {
    unawaited(close());
  }

  Future<void> close() async {
    await stop();
    await _server.dispose();
    await _applied.close();
    await _pairedEvents.close();
    state.dispose();
  }

  void _emit() {
    final now = _clock().toUtc();
    final peers = <String, PeerSyncState>{
      for (final entry in _peers.entries)
        entry.key: entry.value.copyWith(presence: _presenceFor(entry.value, now)),
    };
    final address = _running ? _server.address : '';
    state.value = SyncState(
      running: _running,
      discoveryAvailable: _discoveryAvailable,
      port: _port,
      address: address,
      lanBound: address.isNotEmpty && address != InternetAddress.loopbackIPv4.address,
      rebinding: _rebinding,
      lastRefresh: _lastRefresh,
      error: _error,
      snapshots: Map.unmodifiable(_snapshots),
      deviceErrors: {
        for (final entry in peers.entries)
          if (entry.value.lastError != null) entry.key: entry.value.lastError!,
      },
      peers: Map.unmodifiable(peers),
      roster: Map.unmodifiable(_roster),
      replacing: _replacing,
      discovered: List.unmodifiable(_discovered),
      pairing: PairingState(
        incoming: _incomingPairingRequest,
        outgoing: _outgoingPairingRequest,
        error: _pairingError,
        lastPairedDeviceName: _lastPairedDeviceName,
        lastPairedDatasetMatches: _lastPairedDatasetMatches,
      ),
    );
  }
}
