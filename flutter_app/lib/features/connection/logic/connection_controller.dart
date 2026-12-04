import 'dart:async';
import 'dart:convert';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/ble_uuids.dart';
import '../../../core/providers/app_providers.dart';
import '../../../data/models/ble_connection_state.dart';
import '../../../data/models/device_info.dart';
import '../../../data/models/robot_command.dart';
import '../../../data/services/permission_service.dart';

final bleAdapterStatusProvider = StreamProvider<BleStatus>((ref) {
  return ref.watch(bleServiceProvider).statusStream;
});

final deviceInfoProvider =
    NotifierProvider<DeviceInfoNotifier, DeviceInfo?>(DeviceInfoNotifier.new);

class DeviceInfoNotifier extends Notifier<DeviceInfo?> {
  @override
  DeviceInfo? build() => null;

  void setInfo(DeviceInfo? info) => state = info;
}

final connectionControllerProvider =
    NotifierProvider<ConnectionController, BleConnectionStateModel>(
  ConnectionController.new,
);

class ConnectionController extends Notifier<BleConnectionStateModel> {
  StreamSubscription<DiscoveredDevice>? _scanSub;
  StreamSubscription<ConnectionStateUpdate>? _connSub;
  Timer? _scanTimer;
  Timer? _heartbeatTimer;

  @override
  BleConnectionStateModel build() {
    ref.onDispose(() {
      _cancelScan();
      _stopHeartbeat();
      _connSub?.cancel();
    });
    return const BleConnectionStateModel();
  }

  Future<bool> ensurePermissionsAndAdapter() async {
    final permService = ref.read(permissionServiceProvider);
    final bleService = ref.read(bleServiceProvider);

    var outcome = await permService.requestBlePermissions();
    if (outcome == BlePermissionOutcome.granted &&
        bleService.currentStatus == BleStatus.unauthorized) {
      // Android <= 11 membutuhkan permission lokasi untuk BLE scan
      outcome = await permService.requestBlePermissions(
        includeLocationForLegacy: true,
      );
    }

    if (outcome == BlePermissionOutcome.denied) {
      state = state.copyWith(
        phase: BleConnectionPhase.failed,
        errorMessage: 'Izin Bluetooth ditolak. Izinkan akses BLE untuk memindai robot.',
      );
      return false;
    }
    if (outcome == BlePermissionOutcome.permanentlyDenied) {
      state = state.copyWith(
        phase: BleConnectionPhase.failed,
        errorMessage:
            'Izin Bluetooth ditolak permanen. Buka Pengaturan Aplikasi untuk mengaktifkan izin.',
      );
      return false;
    }

    final adapterStatus = bleService.currentStatus;
    if (adapterStatus == BleStatus.poweredOff) {
      state = state.copyWith(
        phase: BleConnectionPhase.failed,
        errorMessage: 'Bluetooth HP mati. Aktifkan Bluetooth lalu coba lagi.',
      );
      return false;
    }
    if (adapterStatus == BleStatus.locationServicesDisabled) {
      state = state.copyWith(
        phase: BleConnectionPhase.failed,
        errorMessage: 'Layanan Lokasi (GPS) perlu aktif untuk scan BLE di Android versi ini.',
      );
      return false;
    }
    if (adapterStatus == BleStatus.unsupported) {
      state = state.copyWith(
        phase: BleConnectionPhase.failed,
        errorMessage: 'Perangkat Android ini tidak mendukung Bluetooth Low Energy.',
      );
      return false;
    }

    return true;
  }

  Future<void> startScan() async {
    if (!await ensurePermissionsAndAdapter()) return;

    await _cancelScan();
    final foundMap = <String, BleDiscoveredDevice>{};

    state = state.copyWith(
      phase: BleConnectionPhase.scanning,
      discoveredDevices: const [],
      clearError: true,
    );

    final bleService = ref.read(bleServiceProvider);
    _scanSub = bleService.scanDevices().listen(
      (device) {
        final displayName = device.name.trim().isEmpty
            ? 'Perangkat Tanpa Nama'
            : device.name.trim();

        // Filter agar daftar tetap rapi: utamakan perangkat bernama ROBOT-SAMPAH atau perangkat bernama jelas
        if (device.name.trim().isEmpty &&
            !device.serviceUuids.contains(BleConstants.svcControl)) {
          return;
        }

        foundMap[device.id] = BleDiscoveredDevice(
          id: device.id,
          name: displayName,
          rssi: device.rssi,
        );

        final sorted = foundMap.values.toList()
          ..sort((a, b) {
            final aTarget = a.name == BleConstants.targetDeviceName ? 0 : 1;
            final bTarget = b.name == BleConstants.targetDeviceName ? 0 : 1;
            if (aTarget != bTarget) return aTarget.compareTo(bTarget);
            return b.rssi.compareTo(a.rssi);
          });

        state = state.copyWith(discoveredDevices: sorted);
      },
      onError: (Object error) {
        state = state.copyWith(
          phase: BleConnectionPhase.failed,
          errorMessage: 'Gagal memindai BLE: $error',
        );
      },
    );

    _scanTimer = Timer(const Duration(seconds: BleConstants.scanTimeoutSec), () {
      stopScan(keepPhaseIfEmpty: true);
    });
  }

  Future<void> stopScan({bool keepPhaseIfEmpty = false}) async {
    await _cancelScan();
    if (state.phase == BleConnectionPhase.scanning) {
      if (keepPhaseIfEmpty && state.discoveredDevices.isEmpty) {
        state = state.copyWith(
          phase: BleConnectionPhase.disconnected,
          errorMessage:
              '${BleConstants.targetDeviceName} tidak ditemukan. Pastikan ESP32 menyala.',
        );
      } else {
        state = state.copyWith(phase: BleConnectionPhase.disconnected);
      }
    }
  }

  Future<void> _cancelScan() async {
    _scanTimer?.cancel();
    _scanTimer = null;
    await _scanSub?.cancel();
    _scanSub = null;
  }

  Future<void> connectToDevice(BleDiscoveredDevice device) async {
    await _cancelScan();
    await _connSub?.cancel();
    _stopHeartbeat();

    state = state.copyWith(
      phase: BleConnectionPhase.connecting,
      connectedDeviceId: device.id,
      connectedDeviceName: device.name,
      clearError: true,
    );

    final bleService = ref.read(bleServiceProvider);
    _connSub = bleService.connect(device.id).listen(
      (update) async {
        switch (update.connectionState) {
          case DeviceConnectionState.connecting:
            state = state.copyWith(phase: BleConnectionPhase.connecting);
            break;
          case DeviceConnectionState.connected:
            state = state.copyWith(
              phase: BleConnectionPhase.connected,
              connectedDeviceId: device.id,
              connectedDeviceName: device.name,
              clearError: true,
            );
            await _onConnected(device.id);
            break;
          case DeviceConnectionState.disconnecting:
            break;
          case DeviceConnectionState.disconnected:
            _stopHeartbeat();
            ref.read(deviceInfoProvider.notifier).setInfo(null);
            final wasFailed = update.failure != null;
            state = state.copyWith(
              phase: wasFailed
                  ? BleConnectionPhase.failed
                  : BleConnectionPhase.disconnected,
              clearDevice: true,
              errorMessage: wasFailed
                  ? 'Koneksi terputus (${update.failure!.message})'
                  : null,
            );
            break;
        }
      },
      onError: (Object error) {
        _stopHeartbeat();
        ref.read(deviceInfoProvider.notifier).setInfo(null);
        state = state.copyWith(
          phase: BleConnectionPhase.failed,
          clearDevice: true,
          errorMessage: 'Gagal terhubung ke perangkat: $error',
        );
      },
    );
  }

  Future<void> _onConnected(String deviceId) async {
    final bleService = ref.read(bleServiceProvider);
    try {
      await bleService.requestMtu(deviceId, BleConstants.preferredMtu);
    } catch (_) {
      // Beberapa perangkat Android menegosiasikan MTU secara otomatis
    }

    await refreshDeviceInfo();
    _startHeartbeat(deviceId);
  }

  Future<void> refreshDeviceInfo() async {
    final deviceId = state.connectedDeviceId;
    if (!state.isConnected || deviceId == null) return;
    try {
      final raw = await ref.read(bleServiceProvider).readDeviceInfo(deviceId);
      final parsed = DeviceInfo.tryParseJson(utf8.decode(raw));
      if (parsed != null) {
        ref.read(deviceInfoProvider.notifier).setInfo(parsed);
      }
    } catch (_) {
      // Karakteristik info gagal dibaca -> biarkan null
    }
  }

  void _startHeartbeat(String deviceId) {
    _stopHeartbeat();
    _heartbeatTimer = Timer.periodic(
      const Duration(milliseconds: BleConstants.heartbeatIntervalMs),
      (_) async {
        if (!state.isConnected || state.connectedDeviceId != deviceId) return;
        try {
          await ref
              .read(bleServiceProvider)
              .writeCommand(deviceId, RobotCommand.encodePing());
        } catch (_) {
          // Ditangani oleh stream disconnect
        }
      },
    );
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  Future<void> disconnect() async {
    _stopHeartbeat();
    final deviceId = state.connectedDeviceId;
    if (state.isConnected && deviceId != null) {
      try {
        await ref
            .read(bleServiceProvider)
            .writeCommand(deviceId, RobotCommand.encodeMove(RobotDirection.stop, 0));
      } catch (_) {}
    }
    await _connSub?.cancel();
    _connSub = null;
    ref.read(deviceInfoProvider.notifier).setInfo(null);
    state = state.copyWith(
      phase: BleConnectionPhase.disconnected,
      clearDevice: true,
      clearError: true,
    );
  }

  Future<void> sendEmergencyStopOnBackground() async {
    final deviceId = state.connectedDeviceId;
    if (state.isConnected && deviceId != null) {
      try {
        await ref.read(bleServiceProvider).writeCommand(
              deviceId,
              RobotCommand.encodeMove(RobotDirection.stop, 0),
              withResponse: true,
            );
      } catch (_) {}
    }
  }
}
