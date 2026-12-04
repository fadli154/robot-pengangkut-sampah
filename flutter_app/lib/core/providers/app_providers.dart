import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/ble_service.dart';
import '../../data/services/permission_service.dart';

final bleServiceProvider = Provider<BleService>((ref) => BleService());

final permissionServiceProvider =
    Provider<PermissionService>((ref) => PermissionService());
