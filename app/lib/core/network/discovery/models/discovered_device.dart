sealed class DiscoveredDevice {
  final String id;
  final String name;

  DiscoveredDevice({required String id, required String name})
    : id = _normalizeId(id),
      name = _normalizeName(name);

  static String _normalizeId(String value) {
    final normalized = value.trim();

    if (normalized.isEmpty) throw ArgumentError('The device ID cannot be empty.');

    return normalized;
  }

  static String _normalizeName(String value) {
    final normalized = value.trim();

    return normalized.isEmpty ? 'Unknown Device' : normalized;
  }
}

final class BleDiscoveredDevice extends DiscoveredDevice {
  final int rssi;

  BleDiscoveredDevice({required super.id, required super.name, required this.rssi}) {
    if (rssi > 0 || rssi < -120) {
      throw ArgumentError(
        'RSSI value ($rssi) is outside the acceptable range.',
      );
    }
  }
}

final class WifiDiscoveredDevice extends DiscoveredDevice {
  final String host;
  final int port;

  WifiDiscoveredDevice({
    required super.id,
    required super.name,
    required String host,
    required this.port,
  }) : host = host.trim() {
    if (this.host.isEmpty) {
      throw ArgumentError('The device host cannot be empty.');
    }

    if (port < 1 || port > 65535) {
      throw ArgumentError(
        'Port value ($port) is outside the valid range.',
      );
    }
  }
}