class ApiConstants {
  ApiConstants._();

  // Production Vercel URL with support for build/runtime override via:
  // flutter run --dart-define=API_BASE_URL=http://localhost:5000/api
  static String get baseUrl {
    const customUrl = String.fromEnvironment('API_BASE_URL');
    if (customUrl.isNotEmpty) {
      return customUrl;
    }
    return 'https://backend-eta-black-10.vercel.app/api';
  }

  /// Website where students register. Set when building: --dart-define=PORTAL_URL=https://…
  static const String portalUrl = String.fromEnvironment('PORTAL_URL');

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
  static const String professorCourses = '/professor/courses';
  static const String professorYears = '/professor/years';
  static const String scheduleClass = '/professor/classes';
  static String cancelClass(String id) => '/professor/classes/$id/cancel';
  static String classAttendance(String id) => '/professor/classes/$id/attendance';

  // Attendance QR endpoints
  static const String startAttendanceSession = '/attendance/session/start';
  static const String scanAttendanceQr = '/attendance/scan';
  static const String submitAttendance = '/attendance/scan';
  static const String endAttendanceSession = '/attendance/session/end';
  static const String rotateQr = '/attendance/session/rotate';
  static String liveSession(String id) => '/attendance/session/$id/live';

  // Notifications endpoints
  static const String notifications = '/notifications';
  static String readNotification(String id) => '/notifications/$id/read';
  static const String readAllNotifications = '/notifications/read-all';
}
