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

  factory ScanResultModel.fromJson(Map<String, dynamic> json) {
    return ScanResultModel(
      success: json['success'] == true,
      errorCode: json['error_code'] as String?,
      message: json['message'] as String?,
      attendanceId: json['attendance_id'] as String?,
      courseName: json['course_name'] as String?,
      courseCode: json['course_code'] as String?,
      studentName: json['student_name'] as String?,
      markedAt: json['marked_at'] != null ? DateTime.tryParse(json['marked_at'].toString()) : null,
    );
  }
}
