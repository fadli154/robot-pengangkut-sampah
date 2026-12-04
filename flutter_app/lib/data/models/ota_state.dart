enum OtaStage {
  waitingFile('Menunggu file', false),
  validatingFile('Memvalidasi file', true),
  connectingDevice('Menghubungkan perangkat', true),
  startingUpdate('Memulai pembaruan', true),
  sendingFirmware('Mengirim firmware', true),
  verifyingFirmware('Memverifikasi firmware', true),
  restartingEsp32('Restart ESP32', true),
  success('Pembaruan berhasil', false),
  failed('Pembaruan gagal', false);

  const OtaStage(this.label, this.isBusy);

  final String label;
  final bool isBusy;
}

class OtaState {
  const OtaState({
    this.stage = OtaStage.waitingFile,
    this.fileName,
    this.fileSizeBytes = 0,
    this.fileCrc32 = 0,
    this.bytesSent = 0,
    this.statusDetail,
    this.errorMessage,
  });

  final OtaStage stage;
  final String? fileName;
  final int fileSizeBytes;
  final int fileCrc32;
  final int bytesSent;
  final String? statusDetail;
  final String? errorMessage;

  double get progress {
    if (fileSizeBytes <= 0) return 0;
    return (bytesSent / fileSizeBytes).clamp(0.0, 1.0);
  }

  OtaState copyWith({
    OtaStage? stage,
    String? fileName,
    int? fileSizeBytes,
    int? fileCrc32,
    int? bytesSent,
    String? statusDetail,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OtaState(
      stage: stage ?? this.stage,
      fileName: fileName ?? this.fileName,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      fileCrc32: fileCrc32 ?? this.fileCrc32,
      bytesSent: bytesSent ?? this.bytesSent,
      statusDetail: statusDetail ?? this.statusDetail,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
