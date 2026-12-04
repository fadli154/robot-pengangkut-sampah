import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robot_sampah_controller/app.dart';
import 'package:robot_sampah_controller/core/providers/app_providers.dart';
import 'package:robot_sampah_controller/data/services/ble_service.dart';

class _FakeBleService extends BleService {
  _FakeBleService() : super(ble: _DummyReactiveBle());

  @override
  Stream<BleStatus> get statusStream => Stream.value(BleStatus.ready);

  @override
  BleStatus get currentStatus => BleStatus.ready;
}

class _DummyReactiveBle implements FlutterReactiveBle {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Halaman utama menampilkan komponen wajib tanpa kontrol konveyor',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bleServiceProvider.overrideWithValue(_FakeBleService()),
        ],
        child: const RobotSampahApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ROBOT SAMPAH CONTROLLER'), findsOneWidget);
    expect(find.text('Terputus'), findsOneWidget);
    expect(find.text('MAJU'), findsOneWidget);
    expect(find.text('MUNDUR'), findsOneWidget);
    expect(find.text('KIRI'), findsOneWidget);
    expect(find.text('KANAN'), findsOneWidget);
    expect(find.text('STOP'), findsOneWidget);
    expect(find.text('Kecepatan Motor Roda'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('Turbidity'), findsOneWidget);
    expect(find.text('TDS'), findsOneWidget);
    expect(find.text('Temperatur'), findsOneWidget);
    expect(find.text('Sensor tidak tersedia'), findsNWidgets(3));
    expect(find.textContaining('Konveyor'), findsNothing);
  });
}
