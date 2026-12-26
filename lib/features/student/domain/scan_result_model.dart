class ScanResultModel {
  final bool success;
  final String? errorCode;
  final String? message;
  final String? attendanceId;
  final String? courseName;
  final String? courseCode;
  final String? studentName;
  final DateTime? markedAt;

  const ScanResultModel({
    required this.success,
    this.errorCode,
    this.message,
    this.attendanceId,
    this.courseName,
    this.courseCode,
    this.studentName,
    this.markedAt,
  });

  bool get isAlreadyMarked => errorCode == 'ALREADY_MARKED';
  bool get isExpired => errorCode == 'QR_EXPIRED';
  bool get isAlreadyUsed => errorCode == 'QR_ALREADY_USED';
  bool get isNotEnrolled => errorCode == 'NOT_ENROLLED';
  bool get isSessionEnded => errorCode == 'ATTENDANCE_ENDED';
  bool get isOutsideGeofence => errorCode == 'OUTSIDE_GEOFENCE';
  bool get isLocationProblem =>
      errorCode == 'LOCATION_REQUIRED' || errorCode == 'LOCATION_INACCURATE' || errorCode == 'MOCK_LOCATION';

  /// Another student used this code first (or it timed out). The scanner should
  /// simply keep reading: the professor's screen already shows the next code.
  bool get isRetryable =>
      isAlreadyUsed || isExpired || errorCode == 'NETWORK_ERROR' || errorCode == 'LOCATION_INACCURATE';

  String get title {
    if (success) return 'You are marked present';
    switch (errorCode) {
      case 'ALREADY_MARKED':
        return 'Already marked';
      case 'NOT_ENROLLED':
        return 'This class is not for your batch';
      case 'ATTENDANCE_ENDED':
        return 'Attendance has closed';
      case 'OUTSIDE_GEOFENCE':
        return 'You are not in the classroom';
      case 'MOCK_LOCATION':
        return 'Location could not be trusted';
      case 'LOCATION_REQUIRED':
      case 'LOCATION_INACCURATE':
        return 'Location needed';
      case 'INVALID_QR':
        return 'Not a valid attendance code';
      case 'SCAN_RATE_LIMIT_EXCEEDED':
        return 'Too many attempts';
      case 'DEVICE_ALREADY_USED':
        return 'This phone was already used';
      case 'APP_UPDATE_REQUIRED':
        return 'Update the app';
      default:
        return 'Attendance not recorded';
    }
  }

  factory ScanResultModel.fromJson(Map<String, dynamic> json) {
    return ScanResultModel(
      success: json['success'] == true,
      errorCode: json['error_code'] as String?,
      message: json['message'] as String?,
      attendanceId: json['attendance_id']?.toString(),
      courseName: json['course_name'] as String?,
      courseCode: json['course_code'] as String?,
      studentName: json['student_name'] as String?,
      markedAt: json['marked_at'] != null ? DateTime.tryParse(json['marked_at'].toString())?.toLocal() : null,
    );
  }
}
