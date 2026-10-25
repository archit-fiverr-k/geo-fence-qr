class AttendanceSessionModel {
  final String sessionId;
  final String lectureId;
  final String? currentTokenId;
  final String status;
  final String? token;
  final int sequenceNumber;
  final DateTime? expiresAt;

  const AttendanceSessionModel({
    required this.sessionId,
    required this.lectureId,
    this.currentTokenId,
    required this.status,
    this.token,
    this.sequenceNumber = 1,
    this.expiresAt,
  });

  bool get isActive => status == 'ACTIVE';

  factory AttendanceSessionModel.fromJson(Map<String, dynamic> json) {
    return AttendanceSessionModel(
      sessionId: json['session_id'] as String? ?? json['id'] as String? ?? '',
      lectureId: json['lecture_id'] as String? ?? '',
      currentTokenId: json['token_id'] as String? ?? json['current_token_id'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
      token: json['token'] as String?,
      sequenceNumber: (json['sequence_number'] as num?)?.toInt() ?? 1,
      expiresAt: json['expires_at'] != null ? DateTime.tryParse(json['expires_at'].toString()) : null,
    );
  }
}

class PresentStudentModel {
  final String studentId;
  final String rollNumber;
  final String fullName;
  final DateTime markedAt;

  const PresentStudentModel({
    required this.studentId,
    required this.rollNumber,
    required this.fullName,
    required this.markedAt,
  });

  factory PresentStudentModel.fromJson(Map<String, dynamic> json) {
    return PresentStudentModel(
      studentId: json['student_id'] as String? ?? json['id'] as String? ?? '',
      rollNumber: json['roll_number'] as String? ?? '',
      fullName: json['full_name'] as String? ?? 'Student',
      markedAt: json['marked_at'] != null
          ? DateTime.tryParse(json['marked_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
