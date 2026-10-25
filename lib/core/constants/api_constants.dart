import 'package:flutter/foundation.dart';

class ApiConstants {
  ApiConstants._();

  // In production or emulator:
  // Android Emulator uses 10.0.2.2 to access host localhost
  // iOS Simulator or Web uses localhost
  static String get baseUrl {
    if (kIsWeb) return 'http://localhost:5000/api';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:5000/api';
      default:
        return 'http://localhost:5000/api';
    }
  }

  // Auth endpoints
  static const String login = '/auth/login';
  static const String me = '/auth/me';
  static const String logout = '/auth/logout';

  // Student endpoints
  static const String studentDashboard = '/student/dashboard';
  static const String studentHistory = '/student/attendance/history';
  static const String studentSummary = '/student/attendance/summary';

  // Professor endpoints
  static const String professorDashboard = '/professor/dashboard';
  static const String scheduleClass = '/professor/classes';
  static String cancelClass(String id) => '/professor/classes/$id/cancel';
  static String classAttendance(String id) => '/professor/classes/$id/attendance';

  // Attendance QR endpoints
  static const String startAttendanceSession = '/attendance/session/start';
  static const String scanAttendanceQr = '/attendance/scan';
  static const String endAttendanceSession = '/attendance/session/end';
  static String liveSession(String id) => '/attendance/session/$id/live';

  // Notifications endpoints
  static const String notifications = '/notifications';
  static String readNotification(String id) => '/notifications/$id/read';
  static const String readAllNotifications = '/notifications/read-all';
}
