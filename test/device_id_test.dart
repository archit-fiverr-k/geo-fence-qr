import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_geofence_attendance/core/services/device_id_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('uses the Android id when available and caches it', () async {
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('attendance/device'),
      (call) async {
        calls++;
        return call.method == 'androidId' ? '9774d56d682e549c' : null;
      },
    );
    expect(await DeviceIdService.instance.id, 'a:9774d56d682e549c');
    expect(await DeviceIdService.instance.id, 'a:9774d56d682e549c');
    expect(calls, 1);
  });
}
