/// The QR code currently shown on the professor's screen.
class LiveQrToken {
  final String qrData;
  final int sequenceNumber;

  /// Local time at which this code stops being accepted (computed from the
  /// server's remaining-time value, so device clock skew does not matter).
  final DateTime expiresAt;
  final int ttlSeconds;

  const LiveQrToken({
    required this.qrData,
    required this.sequenceNumber,
    required this.expiresAt,
    required this.ttlSeconds,
  });

  static LiveQrToken? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final qr = json['qr_data'] as String?;
    if (qr == null) return null;
    final expiresInMs = (json['expires_in_ms'] as num?)?.toInt() ?? 0;
    return LiveQrToken(
      qrData: qr,
      sequenceNumber: (json['sequence_number'] as num?)?.toInt() ?? 1,
      expiresAt: DateTime.now().add(Duration(milliseconds: expiresInMs)),
      ttlSeconds: (json['ttl_seconds'] as num?)?.toInt() ?? 20,
    );
  }
}

class AttendanceSessionModel {
  final String sessionId;
  final String lectureId;
  final LiveQrToken? token;
  final int eligibleCount;
  final int? geofenceRadiusM;
  final bool resumed;

  const AttendanceSessionModel({
    required this.sessionId,
    required this.lectureId,
    this.token,
    this.eligibleCount = 0,
    this.geofenceRadiusM,
    this.resumed = false,
  });

  factory AttendanceSessionModel.fromStartJson(String lectureId, Map<String, dynamic> json) {
    return AttendanceSessionModel(
      sessionId: json['session_id'] as String,
      lectureId: lectureId,
      token: LiveQrToken.fromJson(json),
      eligibleCount: (json['eligible_count'] as num?)?.toInt() ?? 0,
      geofenceRadiusM: (json['geofence_radius_m'] as num?)?.toInt(),
      resumed: json['resumed'] == true,
    );
  }
}

/// A student whose attendance was recorded in the live session.
class PresentStudentModel {
  final String attendanceId;
  final String studentId;
  final String rollNumber;
  final String fullName;
  final String? year;
  final String? section;
  final String? department;
  final int? distanceM;
  final DateTime markedAt;

  const PresentStudentModel({
    required this.attendanceId,
    required this.studentId,
    required this.rollNumber,
    required this.fullName,
    this.year,
    this.section,
    this.department,
    this.distanceM,
    required this.markedAt,
  });

  String get batch {
    if (year == null) return '';
    return section == null || section!.isEmpty ? year! : '$year · Section $section';
  }

  factory PresentStudentModel.fromJson(Map<String, dynamic> json) {
    return PresentStudentModel(
      attendanceId: json['id']?.toString() ?? '',
      studentId: json['student_id']?.toString() ?? '',
      rollNumber: json['roll_number']?.toString() ?? '',
      fullName: json['full_name'] as String? ?? 'Student',
      year: json['year'] as String?,
      section: json['section']?.toString(),
      department: json['department'] as String?,
      distanceM: (json['distance_m'] as num?)?.round(),
      markedAt: json['marked_at'] != null
          ? (DateTime.tryParse(json['marked_at'].toString())?.toLocal() ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class LiveSessionInfo {
  final String courseName;
  final String courseCode;
  final String classroom;
  final String audience;
  final int? geofenceRadiusM;

  const LiveSessionInfo({
    required this.courseName,
    required this.courseCode,
    required this.classroom,
    required this.audience,
    this.geofenceRadiusM,
  });

  factory LiveSessionInfo.fromJson(Map<String, dynamic> json) => LiveSessionInfo(
        courseName: json['courseName'] as String? ?? '',
        courseCode: json['courseCode'] as String? ?? '',
        classroom: json['classroom'] as String? ?? '',
        audience: json['audience'] as String? ?? '',
        geofenceRadiusM: (json['geofenceRadiusM'] as num?)?.toInt(),
      );
}

/// One long-poll response from the live session endpoint.
class LiveSessionSnapshot {
  final String status;
  final LiveSessionInfo info;
  final LiveQrToken? token;
  final List<PresentStudentModel> presentStudents;
  final PresentStudentModel? lastMarked;
  final int eligibleCount;

  const LiveSessionSnapshot({
    required this.status,
    required this.info,
    required this.token,
    required this.presentStudents,
    required this.lastMarked,
    required this.eligibleCount,
  });

  factory LiveSessionSnapshot.fromJson(Map<String, dynamic> json) {
    final session = json['session'] as Map<String, dynamic>? ?? const {};
    final last = json['lastMarked'] as Map<String, dynamic>?;
    return LiveSessionSnapshot(
      status: session['status'] as String? ?? 'ACTIVE',
      info: LiveSessionInfo.fromJson(session),
      token: LiveQrToken.fromJson(json['currentToken'] as Map<String, dynamic>?),
      presentStudents: (json['presentStudents'] as List<dynamic>? ?? const [])
          .map((e) => PresentStudentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      lastMarked: last == null ? null : PresentStudentModel.fromJson(last),
      eligibleCount: (json['eligibleCount'] as num?)?.toInt() ?? 0,
    );
  }
}
