class SupabaseConstants {
  SupabaseConstants._();

  // Supabase Project URL & Anon Public Key
  // Defaults to production Supabase or local mock instance
  // Users can easily update these with their Supabase project settings
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://vkmjocgbfyutqskypjzg.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZrbWpvY2diZnl1dHFza3lwanpnIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Mzg4NDAwMDAsImV4cCI6MjA1NDQxNjAwMH0.dummy_placeholder_key',
  );

  // QR Token Config
  static const int qrExpirationSeconds = 15;
  static const String qrScheme = 'attendance://scan?token=';

  // Tables
  static const String tableProfiles = 'profiles';
  static const String tableStudents = 'students';
  static const String tableProfessors = 'professors';
  static const String tableCourses = 'courses';
  static const String tableLectures = 'lectures';
  static const String tableAttendanceSessions = 'attendance_sessions';
  static const String tableQrTokens = 'qr_tokens';
  static const String tableAttendance = 'attendance';
  static const String tableEnrollments = 'enrollments';

  // RPCs
  static const String rpcCreateAttendanceSession = 'rpc_create_attendance_session';
  static const String rpcScanAttendanceQr = 'rpc_scan_attendance_qr';
  static const String rpcEndAttendanceSession = 'rpc_end_attendance_session';
  static const String rpcRefreshQrToken = 'rpc_refresh_qr_token_if_expired';
}
