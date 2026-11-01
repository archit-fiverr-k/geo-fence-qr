class StudentClassModel {
  final String lectureId;
  final String courseCode;
  final String courseName;
  final String professorName;
  final String classroom;
  final String startTime;
  final String endTime;
  final String attendanceStartTime;
  final String windowStatus; // 'LOCKED' | 'OPEN' | 'CLOSED'
  final int remainingSeconds;
  final GeofenceInfo? geofence;
  final StudentAttendanceInfo? attendance;

  const StudentClassModel({
    required this.lectureId,
    required this.courseCode,
    required this.courseName,
    required this.professorName,
    required this.classroom,
    required this.startTime,
    required this.endTime,
    required this.attendanceStartTime,
    required this.windowStatus,
    required this.remainingSeconds,
    this.geofence,
    this.attendance,
  });

  bool get isAttendanceOpen => windowStatus == 'OPEN';
  bool get isLocked => windowStatus == 'LOCKED';
  bool get isClosed => windowStatus == 'CLOSED';
  bool get hasSubmitted => attendance != null;

  factory StudentClassModel.fromJson(Map<String, dynamic> json) {
    return StudentClassModel(
      lectureId: json['lectureId'] as String,
      courseCode: json['courseCode'] as String,
      courseName: json['courseName'] as String,
      professorName: json['professorName'] as String,
      classroom: json['classroom'] as String,
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      attendanceStartTime: json['attendanceStartTime'] as String,
      windowStatus: json['windowStatus'] as String? ?? 'LOCKED',
      remainingSeconds: (json['remainingSeconds'] as num?)?.toInt() ?? 0,
      geofence: json['geofence'] != null ? GeofenceInfo.fromJson(json['geofence']) : null,
      attendance: json['attendance'] != null
          ? StudentAttendanceInfo.fromJson(json['attendance'])
          : null,
    );
  }
}

class GeofenceInfo {
  final String? id;
  final String? name;
  final double? latitude;
  final double? longitude;
  final double? radiusMeters;
  final double? maxAccuracyMeters;

  const GeofenceInfo({
    this.id,
    this.name,
    this.latitude,
    this.longitude,
    this.radiusMeters,
    this.maxAccuracyMeters,
  });

  factory GeofenceInfo.fromJson(Map<String, dynamic> json) {
    return GeofenceInfo(
      id: json['id'] as String?,
      name: json['name'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      radiusMeters: (json['radiusMeters'] as num?)?.toDouble(),
      maxAccuracyMeters: (json['maxAccuracyMeters'] as num?)?.toDouble(),
    );
  }
}

class StudentAttendanceInfo {
  final String id;
  final String status; // 'PENDING' | 'APPROVED' | 'REJECTED' | 'ABSENT'
  final String submittedAt;
  final double? distance;
  final double? accuracy;

  const StudentAttendanceInfo({
    required this.id,
    required this.status,
    required this.submittedAt,
    this.distance,
    this.accuracy,
  });

  bool get isPending => status.toUpperCase() == 'PENDING';
  bool get isApproved => status.toUpperCase() == 'APPROVED';
  bool get isRejected => status.toUpperCase() == 'REJECTED';

  factory StudentAttendanceInfo.fromJson(Map<String, dynamic> json) {
    return StudentAttendanceInfo(
      id: json['id'] as String,
      status: json['status'] as String,
      submittedAt: json['submittedAt'] as String? ?? '',
      distance: (json['distance'] as num?)?.toDouble(),
      accuracy: (json['accuracy'] as num?)?.toDouble(),
    );
  }
}

class StudentStatsModel {
  final int totalClasses;
  final int attendedClasses;
  final int pendingClasses;
  final int overallPercentage;

  const StudentStatsModel({
    required this.totalClasses,
    required this.attendedClasses,
    required this.pendingClasses,
    required this.overallPercentage,
  });

  factory StudentStatsModel.fromJson(Map<String, dynamic> json) {
    return StudentStatsModel(
      totalClasses: json['totalClasses'] as int? ?? 0,
      attendedClasses: json['attendedClasses'] as int? ?? 0,
      pendingClasses: json['pendingClasses'] as int? ?? 0,
      overallPercentage: json['overallPercentage'] as int? ?? 100,
    );
  }
}
