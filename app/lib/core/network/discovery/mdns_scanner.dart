import 'dart:async';
import 'dart:developer' as developer;
import 'package:multicast_dns/multicast_dns.dart';
import 'package:omnideck/core/network/discovery/models/discovered_device.dart';
import 'package:omnideck/core/network/discovery/scanner.dart';

class MdnsScanner implements Scanner {
  final String serviceType;
  final MDnsClient _mdnsClient;

  MdnsScanner({this.serviceType = '_omnideck._tcp.local', MDnsClient? mdnsClient}) : _mdnsClient = mdnsClient ?? MDnsClient();

  final _devicesController = StreamController<List<DiscoveredDevice>>.broadcast();
  final _stateController = StreamController<ScannerState>.broadcast();

  bool _isScanning = false;
  Timer? _timeoutTimer;

  @override
  Future<void> start() async {
    if (_isScanning) return;

    try {
      _isScanning = true;
      _stateController.add(ScannerState.scanning);
      _devicesController.add([]);

      await _mdnsClient.start();

      final foundDevices = <DiscoveredDevice>[];
      final discoveredIds = <String>{};

      _timeoutTimer?.cancel();
      _timeoutTimer = Timer(
        const Duration(seconds: 10),
        () async {
          await stop();
        },
      );

      await for (final PtrResourceRecord ptr in _mdnsClient.lookup<PtrResourceRecord>(ResourceRecordQuery.serverPointer(serviceType))) {
        if (!_isScanning) break;

        final device = await _parsePtrRecord(ptr);

        if (device != null && discoveredIds.add(device.id)) {
          foundDevices.add(device);
          _devicesController.add(
            List.unmodifiable(foundDevices),
          );
        }
      }
    } catch (e) {
      if (_isScanning) {
        _stateController.add(ScannerState.error);
        throw Exception('Failed to start mDNS scan: $e');
      }
    } finally {
      if (_isScanning) {
        await stop();
      }
    }
  }

  Future<WifiDiscoveredDevice?> _parsePtrRecord(PtrResourceRecord ptr) async {
    try {
      await for (final SrvResourceRecord srv in _mdnsClient.lookup<SrvResourceRecord>(ResourceRecordQuery.service(ptr.domainName))) {
        final rawName = ptr.domainName.split('.').first;
        final hostAndPort = '${srv.target}:${srv.port}';

        return WifiDiscoveredDevice(
          id: hostAndPort,
          name: rawName,
          host: srv.target,
          port: srv.port,
        );
      }
    } catch (e) {
      developer.log(
        'mDNS device discarded because SRV resolution failed '
        '(${ptr.domainName}): $e',
        name: 'MdnsScanner',
      );
    }

    return null;
  }

  @override
  Future<void> stop() async {
    if (!_isScanning) return;

    _timeoutTimer?.cancel();
    _timeoutTimer = null;

    _isScanning = false;
    _mdnsClient.stop();

    if (!_stateController.isClosed) {
      _stateController.add(ScannerState.idle);
    }
  }

  @override
  Stream<List<DiscoveredDevice>> get discoveredDevices => _devicesController.stream;

  @override
  Stream<ScannerState> get scannerState => _stateController.stream;

  @override
  Future<void> dispose() async {
    await stop();
    await _devicesController.close();
    await _stateController.close();
  }
}