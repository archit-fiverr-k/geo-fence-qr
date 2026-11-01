import 'package:flutter/foundation.dart';

class ApiConstants {
  ApiConstants._();

  // Next.js API default base URL:
  // Can be overridden at build/run time via:
  // flutter run --dart-define=API_BASE_URL=https://<your-app>.vercel.app/api/v1
  static String get baseUrl {
    const customUrl = String.fromEnvironment('API_BASE_URL');
    if (customUrl.isNotEmpty) {
      return customUrl;
    }
    if (kIsWeb) return 'http://localhost:3000/api/v1';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:3000/api/v1';
      default:
        return 'http://localhost:3000/api/v1';
    }
  }

  // Auth & Identity endpoints
  static const String login = '/auth/login';
  static const String me = '/me';
  static const String profile = '/me/profile';
  static const String logout = '/auth/logout';

  // Student Attendance endpoints
  static const String scanAttendanceQr = '/attendance/scan';
  static const String studentHistory = '/attendance/me';
  static const String studentSummary = '/attendance/me/summary';

  // Principal / Faculty Sessions endpoints
  static const String startAttendanceSession = '/attendance-sessions';
  static String sessionDetails(String id) => '/attendance-sessions/$id';
  static String rotateQr(String id) => '/attendance-sessions/$id/qr';
  static String endAttendanceSession(String id) => '/attendance-sessions/$id/end';
  static String cancelAttendanceSession(String id) => '/attendance-sessions/$id/cancel';
  static String sessionRecords(String id) => '/attendance-sessions/$id/records';

  // Administration endpoints
  static const String reports = '/admin/reports/attendance';
  static const String correction = '/admin/attendance/correction';
  static const String schedules = '/admin/schedules';
  static const String courses = '/admin/courses';
}
