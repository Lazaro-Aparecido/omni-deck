import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:omnideck/core/network/discovery/models/discovered_device.dart';
import 'package:omnideck/core/network/discovery/scanner.dart';

class BleScanner implements Scanner {
  StreamSubscription? _isScanningSubscription;

  BleScanner(){
    _isScanningSubscription = FlutterBluePlus.isScanning.listen((isScanning) {
      _stateController.add(isScanning ? ScannerState.scanning : ScannerState.idle);
    });
  }

  StreamSubscription? _scanResultsSubscription;

  final _devicesController = StreamController<List<DiscoveredDevice>>.broadcast();
  final _stateController = StreamController<ScannerState>.broadcast();
  
  @override
  Future<void> start() async {
    try{
      _devicesController.add([]);
      _scanResultsSubscription?.cancel();

      _scanResultsSubscription = FlutterBluePlus.onScanResults.listen((results) {
        final mappedDevices = <DiscoveredDevice>[];

        for (var result in results) {
          final device = _parseDevice(result);

          if (device != null) {
            mappedDevices.add(device);
          }
        }

      _devicesController.add(mappedDevices);
      });

      FlutterBluePlus.cancelWhenScanComplete(_scanResultsSubscription!);
      
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));
    } catch (e) {
      _stateController.add(ScannerState.error);
      throw Exception('Failed to start BLE scan: $e');
    }
  }

  DiscoveredDevice? _parseDevice(ScanResult result) {
    try {
      return DiscoveredDevice(
        id: result.device.remoteId.str,
        name: result.advertisementData.advName,
        type: ConnectionType.ble,
        rssi: result.rssi,
      );
    } catch (e) {
      developer.log(
        'Dispositivo descartado por dados inválidos: $e', 
        name: 'BleScanner',
      );
      
      return null; 
    }
  }

  @override
  Future<void> stop() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (e) {
      _stateController.add(ScannerState.error);
    }
  }

  @override
  Stream<List<DiscoveredDevice>> get discoveredDevices => _devicesController.stream;

  @override
  Stream<ScannerState> get scannerState => _stateController.stream;

  @override
  Future<void> dispose() async {
    await stop();
    await _scanResultsSubscription?.cancel();
    await _isScanningSubscription?.cancel();
    await _devicesController.close();
    await _stateController.close();
  }
}