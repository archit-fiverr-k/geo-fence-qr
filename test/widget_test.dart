import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_geofence_attendance/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});

  testWidgets('One sign-in screen for students and faculty', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: SmartGeofenceApp()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Email, roll number or employee ID'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);

    // No separate role-specific logins.
    expect(find.textContaining('Student Login'), findsNothing);
    expect(find.textContaining('Professor Login'), findsNothing);
  });
}
