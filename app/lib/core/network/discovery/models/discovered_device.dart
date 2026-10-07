enum ConnectionType { ble, wifi }

class DiscoveredDevice {
  final String id;
  final String name;
  final ConnectionType type;
  final int? rssi;

  DiscoveredDevice({
    required this.id,
    String name = '',
    required this.type,
    this.rssi,
  }) : name = name.trim().isEmpty ? 'Unknown Device' : name.trim() 
  {
    if (id.trim().isEmpty) {
      throw ArgumentError('The device ID cannot be empty.');
    }
    
    if (rssi != null && (rssi! > 0 || rssi! < -120)) {
      throw ArgumentError('RSSI value ($rssi) is outside the acceptable range.');
    }
  }
}