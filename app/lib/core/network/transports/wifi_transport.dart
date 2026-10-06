import 'dart:async';
import 'dart:convert';
import 'package:omnideck/core/network/transports/transport.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class WifiTransport implements Transport {
  WebSocketChannel? _channel;
  StreamSubscription? _dataSubscription;

  final _connectionStateController = StreamController<TransportState>.broadcast();
  final _dataStreamController = StreamController<List<int>>.broadcast();

  @override
  Future<void> connect(String address) async {
    _connectionStateController.add(TransportState.connecting);

    try {
      _cleanUpConnections();
      
      final uri = Uri.parse(address);
      _channel = WebSocketChannel.connect(uri);

      await _channel!.ready;

      _dataSubscription = _channel!.stream.listen(
        (message) {
          if (message is List<int>) {
            _dataStreamController.add(message);
          } else if (message is String) {
            _dataStreamController.add(utf8.encode(message));
          }
        },
        onDone: () {
          _connectionStateController.add(TransportState.disconnected);
          _cleanUpConnections();
        },
        onError: (error) {
          _connectionStateController.add(TransportState.error);
          _cleanUpConnections();
        },
      );

      _connectionStateController.add(TransportState.connected);
    } catch (e) {
      _connectionStateController.add(TransportState.error);
      _cleanUpConnections();
      throw Exception('Failed to connect via Wi-Fi: $e');
    }
  }

  @override
  Future<void> disconnect() async {
    await _channel?.sink.close();
  }

  @override
  Future<void> sendData(List<int> data, {bool requireConfirmation = true}) async {
    if (_channel == null) throw Exception('Not connected to Wi-Fi.');
    
    try {
      _channel!.sink.add(data);
    } catch (e) {
      _connectionStateController.add(TransportState.error);
      throw Exception('Failed to send data via Wi-Fi: $e');
    }
  }

  @override
  Stream<List<int>> get receiveData => _dataStreamController.stream;

  @override
  Stream<TransportState> get connectionStatus => _connectionStateController.stream;

  @override
  Future<void> dispose() async {
    _cleanUpConnections();
    await _connectionStateController.close();
    await _dataStreamController.close();
  }

  void _cleanUpConnections() {
    _dataSubscription?.cancel();
    _dataSubscription = null;
    _channel?.sink.close();
    _channel = null;
  }
}