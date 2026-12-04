enum BleConnectionPhase {
  disconnected,
  scanning,
  connecting,
  connected,
  failed,
}

extension BleConnectionPhaseLabel on BleConnectionPhase {
  String get label {
    switch (this) {
      case BleConnectionPhase.disconnected:
        return 'Terputus';
      case BleConnectionPhase.scanning:
        return 'Sedang mencari perangkat';
      case BleConnectionPhase.connecting:
        return 'Menghubungkan';
      case BleConnectionPhase.connected:
        return 'Terhubung';
      case BleConnectionPhase.failed:
        return 'Koneksi gagal';
    }
  }
}

class BleDiscoveredDevice {
  const BleDiscoveredDevice({
    required this.id,
    required this.name,
    required this.rssi,
  });

  final String id;
  final String name;
  final int rssi;
}

class BleConnectionStateModel {
  const BleConnectionStateModel({
    this.phase = BleConnectionPhase.disconnected,
    this.connectedDeviceId,
    this.connectedDeviceName,
    this.errorMessage,
    this.discoveredDevices = const [],
  });

  final BleConnectionPhase phase;
  final String? connectedDeviceId;
  final String? connectedDeviceName;
  final String? errorMessage;
  final List<BleDiscoveredDevice> discoveredDevices;

  bool get isConnected => phase == BleConnectionPhase.connected;

  BleConnectionStateModel copyWith({
    BleConnectionPhase? phase,
    String? connectedDeviceId,
    String? connectedDeviceName,
    String? errorMessage,
    List<BleDiscoveredDevice>? discoveredDevices,
    bool clearDevice = false,
    bool clearError = false,
  }) {
    return BleConnectionStateModel(
      phase: phase ?? this.phase,
      connectedDeviceId:
          clearDevice ? null : (connectedDeviceId ?? this.connectedDeviceId),
      connectedDeviceName:
          clearDevice ? null : (connectedDeviceName ?? this.connectedDeviceName),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      discoveredDevices: discoveredDevices ?? this.discoveredDevices,
    );
  }
}
