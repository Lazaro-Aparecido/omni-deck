import 'dart:async';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:omnideck/core/network/transports/transport.dart';

class BleTransport implements Transport {
  final Guid serviceUuid;
  final Guid writeCharacteristicUuid;
  final Guid readCharacteristicUuid;

  BleTransport({
    required this.serviceUuid,
    required this.writeCharacteristicUuid,
    required this.readCharacteristicUuid,
  });

  BluetoothDevice? _device;
  BluetoothCharacteristic? _writeCharacteristic;
  BluetoothCharacteristic? _readCharacteristic;
  StreamSubscription<List<int>>? _dataSubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;

  final _connectionStateController = StreamController<TransportState>.broadcast();
  final _dataStreamController = StreamController<List<int>>.broadcast();

  @override
  Future<void> connect(String address) async {
    _device = BluetoothDevice.fromId(address);
    _connectionStateController.add(TransportState.connecting);

    try {
      await _connectionSubscription?.cancel();
      _cleanUpConnections();

      _connectionSubscription = _device!.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          _connectionStateController.add(TransportState.disconnected);
          _cleanUpConnections();
        }
      });

      await _device!.connect(license: License.nonprofit);

      List<BluetoothService> services = await _device!.discoverServices();

      final targetService = services.where((s) => s.uuid == serviceUuid).firstOrNull;

      if (targetService == null) throw Exception('OmniDeck BLE service not found.');
      
      for (var c in targetService.characteristics) {
        if (c.uuid == writeCharacteristicUuid) _writeCharacteristic = c;
        if (c.uuid == readCharacteristicUuid) _readCharacteristic = c;
        if (_writeCharacteristic != null && _readCharacteristic != null) break;
      }
      
      if (_writeCharacteristic == null) throw Exception('BLE write characteristics not found.');
      if (_readCharacteristic == null) throw Exception('BLE read characteristics not found.');

      if (!_writeCharacteristic!.properties.write && !_writeCharacteristic!.properties.writeWithoutResponse) {
        throw Exception('The write characteristic does not have Write permissions.');
      }
      if (!_readCharacteristic!.properties.notify && !_readCharacteristic!.properties.indicate) {
        throw Exception('The read characteristic does not support notifications (Notify/Indicate).');
      }

      await _readCharacteristic!.setNotifyValue(true);
      
      _dataSubscription = _readCharacteristic!.onValueReceived.listen((value) {
        _dataStreamController.add(value); 
      });

      _connectionStateController.add(TransportState.connected);
    } catch (e) {
      _connectionStateController.add(TransportState.error);

      await _device?.disconnect();
      throw Exception('Failed to connect via BLE: $e');
    }
  }

  @override
  Future<void> disconnect() async {
    await _device?.disconnect();
  }

  @override
  Future<void> sendData(List<int> data, {bool requireConfirmation = true}) async {
    if (_writeCharacteristic == null) throw Exception('Not connected or write characteristic not found.');
    
    try {
      await _writeCharacteristic!.write(data, withoutResponse: !requireConfirmation);
    } catch (e) {
      _connectionStateController.add(TransportState.error);
      throw Exception('Failed to send data via BLE: $e');
    }
  }

  @override
  Stream<List<int>> get receiveData => _dataStreamController.stream;

  @override
  Stream<TransportState> get connectionStatus => _connectionStateController.stream;

  @override
  Future<void> dispose() async {
    _cleanUpConnections();
    await _connectionSubscription?.cancel();
    await _connectionStateController.close();
    await _dataStreamController.close();
  }

  void _cleanUpConnections() {
    _dataSubscription?.cancel();
    _dataSubscription = null;
    _writeCharacteristic = null;
    _readCharacteristic = null;
  }
}