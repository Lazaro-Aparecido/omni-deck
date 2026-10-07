import 'package:omnideck/core/network/discovery/models/discovered_device.dart';

enum ScannerState { idle, scanning, error }

abstract interface class Scanner {
  Future<void> start();
  Future<void> stop();
  Stream<List<DiscoveredDevice>> get discoveredDevices;
  Stream<ScannerState> get scannerState;
  Future<void> dispose();
}
