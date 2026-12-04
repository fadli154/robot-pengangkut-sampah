import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

enum BlePermissionOutcome {
  granted,
  denied,
  permanentlyDenied,
}

class PermissionService {
  Future<BlePermissionOutcome> requestBlePermissions({
    bool includeLocationForLegacy = false,
  }) async {
    if (!Platform.isAndroid) {
      return BlePermissionOutcome.granted;
    }

    final toRequest = <Permission>[
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      if (includeLocationForLegacy) Permission.locationWhenInUse,
    ];

    final statuses = await toRequest.request();

    bool anyPermanentlyDenied = false;
    bool anyDenied = false;

    for (final status in statuses.values) {
      if (status.isPermanentlyDenied || status.isRestricted) {
        anyPermanentlyDenied = true;
      } else if (!status.isGranted) {
        anyDenied = true;
      }
    }

    if (anyPermanentlyDenied) {
      return BlePermissionOutcome.permanentlyDenied;
    }
    if (anyDenied) {
      return BlePermissionOutcome.denied;
    }
    return BlePermissionOutcome.granted;
  }

  Future<bool> openSettings() => openAppSettings();
}
