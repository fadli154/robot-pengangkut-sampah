import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/ble_uuids.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/crc32.dart';
import '../../../data/models/ota_state.dart';
import '../../../data/models/robot_command.dart';
import '../../connection/logic/connection_controller.dart';

final otaControllerProvider =
    NotifierProvider<OtaController, OtaState>(OtaController.new);

class OtaController extends Notifier<OtaState> {
  Uint8List? _firmwareBytes;
  StreamSubscription<List<int>>? _otaStatusSub;
  Completer<Map<String, dynamic>>? _pendingReply;
  bool _cancelled = false;

  @override
  OtaState build() {
    ref.onDispose(() {
      _otaStatusSub?.cancel();
      _pendingReply = null;
    });
    return const OtaState();
  }

  Future<void> pickFirmwareFile() async {
    if (state.stage.isBusy) return;

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['bin'],
      );

      if (files.isEmpty) return;

      final picked = files.single;
      state = state.copyWith(
        stage: OtaStage.validatingFile,
        fileName: picked.name,
        clearError: true,
      );

      final Uint8List bytes = await picked.xFile.readAsBytes();

      if (bytes.isEmpty) {
        _firmwareBytes = null;
        state = state.copyWith(
          stage: OtaStage.failed,
          errorMessage: 'File firmware kosong atau tidak dapat dibaca.',
        );
        return;
      }

      if (!picked.name.toLowerCase().endsWith('.bin')) {
        _firmwareBytes = null;
        state = state.copyWith(
          stage: OtaStage.failed,
          errorMessage: 'Format file tidak valid. Pilih file biner (.bin) hasil kompilasi ESP32.',
        );
        return;
      }

      // Validasi magic byte awal firmware ESP32 image (0xE9)
      if (bytes[0] != 0xE9) {
        _firmwareBytes = null;
        state = state.copyWith(
          stage: OtaStage.failed,
          errorMessage:
              'Header file bukan image ESP32 yang valid (magic byte 0xE9 tidak ditemukan).',
        );
        return;
      }

      final devInfo = ref.read(deviceInfoProvider);
      if (devInfo != null &&
          devInfo.otaMaxBytes > 0 &&
          bytes.length > devInfo.otaMaxBytes) {
        _firmwareBytes = null;
        state = state.copyWith(
          stage: OtaStage.failed,
          errorMessage:
              'Ukuran file (${bytes.length} byte) melebihi kapasitas partisi OTA (${devInfo.otaMaxBytes} byte).',
        );
        return;
      }

      final crc = Crc32.compute(bytes);
      _firmwareBytes = bytes;
      state = OtaState(
        stage: OtaStage.waitingFile,
        fileName: picked.name,
        fileSizeBytes: bytes.length,
        fileCrc32: crc,
        statusDetail: 'File siap diunggah (CRC32: 0x${crc.toRadixString(16).toUpperCase().padLeft(8, '0')})',
      );
    } catch (e) {
      _firmwareBytes = null;
      state = state.copyWith(
        stage: OtaStage.failed,
        errorMessage: 'Gagal memilih file: $e',
      );
    }
  }

  Future<void> startUpdate() async {
    final bytes = _firmwareBytes;
    if (bytes == null || bytes.isEmpty) {
      state = state.copyWith(
        stage: OtaStage.failed,
        errorMessage: 'Pilih file firmware (.bin) terlebih dahulu.',
      );
      return;
    }

    final conn = ref.read(connectionControllerProvider);
    if (!conn.isConnected || conn.connectedDeviceId == null) {
      state = state.copyWith(
        stage: OtaStage.failed,
        errorMessage: 'Perangkat ESP32 belum terhubung melalui BLE.',
      );
      return;
    }

    final deviceId = conn.connectedDeviceId!;
    final ble = ref.read(bleServiceProvider);
    _cancelled = false;

    try {
      state = state.copyWith(
        stage: OtaStage.connectingDevice,
        bytesSent: 0,
        statusDetail: 'Menghentikan motor dan menyiapkan jalur OTA...',
        clearError: true,
      );

      // Pastikan motor berhenti sebelum memulai OTA
      await ble.writeCommand(
        deviceId,
        RobotCommand.encodeMove(RobotDirection.stop, 0),
        withResponse: true,
      );

      await _subscribeOtaStatus(deviceId);

      state = state.copyWith(
        stage: OtaStage.startingUpdate,
        statusDetail: 'Mengirim permintaan mulai OTA ke ESP32...',
      );

      final startPayload = jsonEncode({
        'op': 'START',
        'size': bytes.length,
        'crc32': state.fileCrc32,
      });

      final readyReply = await _sendCtrlAndWait(
        deviceId,
        startPayload,
        expectedStates: {'READY'},
        timeout: const Duration(seconds: 8),
      );

      final chunkSize = (readyReply['chunk'] as num?)?.toInt() ??
          BleConstants.defaultOtaChunkSize;
      final safeChunkSize = chunkSize.clamp(64, 240);

      state = state.copyWith(
        stage: OtaStage.sendingFirmware,
        bytesSent: 0,
        statusDetail: 'Mengirim chunk firmware...',
      );

      int offset = 0;
      int seq = 0;
      while (offset < bytes.length) {
        if (_cancelled) {
          throw StateError('Pembaruan dibatalkan oleh pengguna.');
        }
        final end = (offset + safeChunkSize > bytes.length)
            ? bytes.length
            : offset + safeChunkSize;
        final chunkLen = end - offset;

        final packet = Uint8List(4 + chunkLen);
        final header = ByteData.sublistView(packet, 0, 4);
        header.setUint32(0, seq, Endian.little);
        packet.setRange(4, 4 + chunkLen, bytes, offset);

        final ackReply = await _sendChunkWithRetry(deviceId, packet, seq);
        final reportedRx = (ackReply['rx'] as num?)?.toInt() ?? end;

        offset = end;
        seq++;
        state = state.copyWith(
          bytesSent: reportedRx,
          statusDetail: 'Mengirim $reportedRx / ${bytes.length} byte',
        );
      }

      state = state.copyWith(
        stage: OtaStage.verifyingFirmware,
        statusDetail: 'Memverifikasi integritas CRC32 di ESP32...',
      );

      await _sendCtrlAndWait(
        deviceId,
        '{"op":"FINISH"}',
        expectedStates: {'VERIFIED', 'REBOOTING'},
        timeout: const Duration(seconds: 12),
      );

      state = state.copyWith(
        stage: OtaStage.restartingEsp32,
        statusDetail: 'ESP32 sedang restart untuk menerapkan firmware baru...',
      );

      // Tunggu sebentar agar proses reboot ESP32 berjalan sebelum menandai selesai
      await Future<void>.delayed(const Duration(seconds: 3));

      state = state.copyWith(
        stage: OtaStage.success,
        statusDetail:
            'Firmware terverifikasi dan ESP32 telah restart. Hubungkan ulang perangkat untuk memeriksa versi baru.',
      );
    } catch (e) {
      state = state.copyWith(
        stage: OtaStage.failed,
        errorMessage: e.toString().replaceFirst('Bad state: ', ''),
      );
    } finally {
      await _otaStatusSub?.cancel();
      _otaStatusSub = null;
      _pendingReply = null;
    }
  }

  Future<void> abortUpdate() async {
    _cancelled = true;
    final conn = ref.read(connectionControllerProvider);
    if (conn.isConnected && conn.connectedDeviceId != null) {
      try {
        await ref
            .read(bleServiceProvider)
            .writeOtaControl(conn.connectedDeviceId!, utf8.encode('{"op":"ABORT"}'));
      } catch (_) {}
    }
  }

  Future<void> _subscribeOtaStatus(String deviceId) async {
    await _otaStatusSub?.cancel();
    _otaStatusSub =
        ref.read(bleServiceProvider).subscribeOtaStatus(deviceId).listen(
      (bytes) {
        try {
          final decoded = jsonDecode(utf8.decode(bytes));
          if (decoded is Map<String, dynamic>) {
            final completer = _pendingReply;
            if (completer != null && !completer.isCompleted) {
              completer.complete(decoded);
            }
          }
        } catch (_) {}
      },
      onError: (Object err) {
        final completer = _pendingReply;
        if (completer != null && !completer.isCompleted) {
          completer.completeError(err);
        }
      },
    );
  }

  Future<Map<String, dynamic>> _sendCtrlAndWait(
    String deviceId,
    String jsonPayload, {
    required Set<String> expectedStates,
    required Duration timeout,
  }) async {
    final completer = Completer<Map<String, dynamic>>();
    _pendingReply = completer;

    await ref
        .read(bleServiceProvider)
        .writeOtaControl(deviceId, utf8.encode(jsonPayload));

    final reply = await completer.future.timeout(
      timeout,
      onTimeout: () => throw TimeoutException('ESP32 tidak merespons perintah OTA.'),
    );

    final st = reply['st']?.toString();
    if (st == 'ERR') {
      throw StateError('ESP32 menolak OTA: ${reply['code'] ?? 'UNKNOWN'}');
    }
    if (!expectedStates.contains(st)) {
      throw StateError('Status OTA tidak terduga dari ESP32: $st');
    }
    return reply;
  }

  Future<Map<String, dynamic>> _sendChunkWithRetry(
    String deviceId,
    Uint8List packet,
    int seq,
  ) async {
    const maxRetries = 2;
    for (int attempt = 0; attempt <= maxRetries; attempt++) {
      final completer = Completer<Map<String, dynamic>>();
      _pendingReply = completer;

      await ref
          .read(bleServiceProvider)
          .writeOtaData(deviceId, packet, withResponse: true);

      try {
        final reply = await completer.future.timeout(const Duration(seconds: 5));
        final st = reply['st']?.toString();
        if (st == 'ACK' && (reply['seq'] as num?)?.toInt() == seq) {
          return reply;
        }
        if (st == 'ERR') {
          if (attempt == maxRetries) {
            throw StateError('Gagal transfer chunk #$seq: ${reply['code']}');
          }
        }
      } on TimeoutException {
        if (attempt == maxRetries) {
          throw TimeoutException('Timeout menunggu ACK chunk #$seq.');
        }
      }
    }
    throw StateError('Gagal mengirim chunk #$seq.');
  }

  void reset() {
    if (state.stage.isBusy) return;
    _firmwareBytes = null;
    state = const OtaState();
  }
}
