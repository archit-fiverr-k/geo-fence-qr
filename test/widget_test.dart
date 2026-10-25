import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_geofence_attendance/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});

  testWidgets('Single Login Screen renders with no role selection buttons',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: SmartGeofenceApp()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Verify single login screen header & credentials fields
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Email / University ID'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('LOGIN'), findsOneWidget);

    // Verify strict architectural requirement: NO separate student/professor login buttons
    expect(find.text('Student Login'), findsNothing);
    expect(find.text('Professor Login'), findsNothing);
  });
}
