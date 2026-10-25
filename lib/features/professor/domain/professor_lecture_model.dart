class ProfessorLectureModel {
  final String lectureId;
  final String courseCode;
  final String courseName;
  final String sectionName;
  final String academicYear;
  final String classroom;
  final String startTime;
  final String endTime;
  final String attendanceOpensAt;
  final String attendanceState; // 'UPCOMING' | 'ACTIVE' | 'CLOSED'
  final String status; // 'SCHEDULED' | 'ACTIVE' | 'COMPLETED' | 'CANCELLED'
  final String? geofenceName;
  final LectureCounts counts;

  const ProfessorLectureModel({
    required this.lectureId,
    required this.courseCode,
    required this.courseName,
    required this.sectionName,
    required this.academicYear,
    required this.classroom,
    required this.startTime,
    required this.endTime,
    required this.attendanceOpensAt,
    required this.attendanceState,
    required this.status,
    this.geofenceName,
    required this.counts,
  });

  bool get isCancelled => status.toUpperCase() == 'CANCELLED';

  factory ProfessorLectureModel.fromJson(Map<String, dynamic> json) {
    return ProfessorLectureModel(
      lectureId: json['lectureId'] as String,
      courseCode: json['courseCode'] as String,
      courseName: json['courseName'] as String,
      sectionName: json['sectionName'] as String,
      academicYear: json['academicYear'] as String? ?? '',
      classroom: json['classroom'] as String,
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      attendanceOpensAt: json['attendanceOpensAt'] as String,
      attendanceState: json['attendanceState'] as String? ?? 'UPCOMING',
      status: json['status'] as String? ?? 'SCHEDULED',
      geofenceName: json['geofenceName'] as String?,
      counts: LectureCounts.fromJson(json['counts'] ?? {}),
    );
  }
}

class LectureCounts {
  final int submitted;
  final int pending;
  final int approved;
  final int rejected;

  const LectureCounts({
    required this.submitted,
    required this.pending,
    required this.approved,
    required this.rejected,
  });

  factory LectureCounts.fromJson(Map<String, dynamic> json) {
    return LectureCounts(
      submitted: json['submitted'] as int? ?? 0,
      pending: json['pending'] as int? ?? 0,
      approved: json['approved'] as int? ?? 0,
      rejected: json['rejected'] as int? ?? 0,
    );
  }
}

class AttendanceSubmissionModel {
  final String id;
  final String rollNumber;
  final String studentName;
  final String status; // 'PENDING' | 'APPROVED' | 'REJECTED'
  final String submittedAt;
  final int distance;
  final int accuracy;
  final String? rejectionReason;

  const AttendanceSubmissionModel({
    required this.id,
    required this.rollNumber,
    required this.studentName,
    required this.status,
    required this.submittedAt,
    required this.distance,
    required this.accuracy,
    this.rejectionReason,
  });

  bool get isPending => status.toUpperCase() == 'PENDING';
  bool get isApproved => status.toUpperCase() == 'APPROVED';
  bool get isRejected => status.toUpperCase() == 'REJECTED';

  factory AttendanceSubmissionModel.fromJson(Map<String, dynamic> json) {
    return AttendanceSubmissionModel(
      id: json['id'] as String,
      rollNumber: json['rollNumber'] as String,
      studentName: json['studentName'] as String,
      status: json['status'] as String,
      submittedAt: json['submittedAt'] as String,
      distance: (json['distance'] as num?)?.toInt() ?? 0,
      accuracy: (json['accuracy'] as num?)?.toInt() ?? 0,
      rejectionReason: json['rejectionReason'] as String?,
    );
  }
}
