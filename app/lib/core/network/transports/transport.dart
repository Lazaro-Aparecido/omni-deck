enum TransportState { disconnected, connecting, connected, error }

abstract interface class Transport {
  Future<void> connect(String address);
  Future<void> disconnect();
  Future<void> sendData(List<int> data, {bool requireConfirmation = true});
  Stream<List<int>> get receiveData;
  Stream<TransportState> get connectionStatus;
  Future<void> dispose();
}
