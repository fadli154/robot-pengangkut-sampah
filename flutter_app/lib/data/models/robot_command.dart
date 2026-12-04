import 'dart:convert';

enum RobotDirection {
  stop,
  forward,
  backward,
  left,
  right,
}

extension RobotDirectionWire on RobotDirection {
  String get wireName {
    switch (this) {
      case RobotDirection.stop:
        return 'STOP';
      case RobotDirection.forward:
        return 'FORWARD';
      case RobotDirection.backward:
        return 'BACKWARD';
      case RobotDirection.left:
        return 'LEFT';
      case RobotDirection.right:
        return 'RIGHT';
    }
  }

  String get displayLabel {
    switch (this) {
      case RobotDirection.stop:
        return 'Berhenti';
      case RobotDirection.forward:
        return 'Maju';
      case RobotDirection.backward:
        return 'Mundur';
      case RobotDirection.left:
        return 'Belok Kiri';
      case RobotDirection.right:
        return 'Belok Kanan';
    }
  }
}

class RobotCommand {
  const RobotCommand._();

  static List<int> encodeMove(RobotDirection direction, int speedPct) {
    final safeSpeed = speedPct.clamp(0, 100);
    final payload = direction == RobotDirection.stop
        ? <String, dynamic>{'cmd': 'STOP'}
        : <String, dynamic>{'cmd': direction.wireName, 'speed': safeSpeed};
    return utf8.encode(jsonEncode(payload));
  }

  static List<int> encodeSetSpeed(int speedPct) {
    final safeSpeed = speedPct.clamp(0, 100);
    return utf8.encode(jsonEncode({'cmd': 'SET_SPEED', 'value': safeSpeed}));
  }

  static List<int> encodePing() {
    return utf8.encode('{"cmd":"PING"}');
  }
}
