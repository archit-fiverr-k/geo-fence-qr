/// A class scheduled for the student's year (and section).
class StudentClassModel {
  final String lectureId;
  final String courseCode;
  final String courseName;
  final String professorName;
  final String classroom;
  final String audience;
  final String classDate; // YYYY-MM-DD
  final bool isToday;
  final String startTime;
  final String endTime;
  final String status; // SCHEDULED | ATTENDANCE_OPEN | COMPLETED | CANCELLED
  final String? attendanceStatus; // PRESENT when marked
  final DateTime? markedAt;

  const StudentClassModel({
    required this.lectureId,
    required this.courseCode,
    required this.courseName,
    required this.professorName,
    required this.classroom,
    required this.audience,
    required this.classDate,
    required this.isToday,
    required this.startTime,
    required this.endTime,
    required this.status,
    this.attendanceStatus,
    this.markedAt,
  });

  bool get isPresent => attendanceStatus == 'PRESENT';
  bool get isOpen => status == 'ATTENDANCE_OPEN';
  bool get isCancelled => status == 'CANCELLED';
  bool get isCompleted => status == 'COMPLETED';
  bool get canScan => isOpen && !isPresent;

  factory StudentClassModel.fromJson(Map<String, dynamic> json) {
    final a = json['attendance'] as Map<String, dynamic>?;
    return StudentClassModel(
      lectureId: json['lectureId'].toString(),
      courseCode: json['courseCode'] as String? ?? '',
      courseName: json['courseName'] as String? ?? '',
      professorName: json['professorName'] as String? ?? '',
      classroom: json['classroom'] as String? ?? '',
      audience: json['audience'] as String? ?? '',
      classDate: json['classDate'] as String? ?? '',
      isToday: json['isToday'] == true,
      startTime: json['startTime'] as String? ?? '',
      endTime: json['endTime'] as String? ?? '',
      status: json['status'] as String? ?? 'SCHEDULED',
      attendanceStatus: a?['status'] as String?,
      markedAt: a?['markedAt'] == null ? null : DateTime.tryParse(a!['markedAt'].toString())?.toLocal(),
    );
  }
}

class StudentStatsModel {
  final int totalClasses;
  final int attendedClasses;
  final int? overallPercentage; // null until a class has been held

  const StudentStatsModel({required this.totalClasses, required this.attendedClasses, this.overallPercentage});

  factory StudentStatsModel.fromJson(Map<String, dynamic> json) => StudentStatsModel(
        totalClasses: (json['totalClasses'] as num?)?.toInt() ?? 0,
        attendedClasses: (json['attendedClasses'] as num?)?.toInt() ?? 0,
        overallPercentage: (json['overallPercentage'] as num?)?.toInt(),
      );
}

class StudentDashboardData {
  final List<StudentClassModel> classes;
  final StudentStatsModel stats;
  const StudentDashboardData({required this.classes, required this.stats});
}

class HistoryEntry {
  final String lectureId;
  final String courseCode;
  final String courseName;
  final String professorName;
  final String date;
  final String startTime;
  final String endTime;
  final bool present;
  final DateTime? markedAt;

  const HistoryEntry({
    required this.lectureId,
    required this.courseCode,
    required this.courseName,
    required this.professorName,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.present,
    this.markedAt,
  });

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
        lectureId: json['lectureId'].toString(),
        courseCode: json['courseCode'] as String? ?? '',
        courseName: json['courseName'] as String? ?? '',
        professorName: json['professorName'] as String? ?? '',
        date: json['date'] as String? ?? '',
        startTime: json['startTime'] as String? ?? '',
        endTime: json['endTime'] as String? ?? '',
        present: json['status'] == 'PRESENT',
        markedAt: json['markedAt'] == null ? null : DateTime.tryParse(json['markedAt'].toString())?.toLocal(),
      );
}

class SubjectSummary {
  final String courseCode;
  final String courseName;
  final int total;
  final int attended;
  final int? percentage;

  const SubjectSummary({
    required this.courseCode,
    required this.courseName,
    required this.total,
    required this.attended,
    this.percentage,
  });

  factory SubjectSummary.fromJson(Map<String, dynamic> json) => SubjectSummary(
        courseCode: json['courseCode'] as String? ?? '',
        courseName: json['courseName'] as String? ?? '',
        total: (json['total'] as num?)?.toInt() ?? 0,
        attended: (json['attended'] as num?)?.toInt() ?? 0,
        percentage: (json['percentage'] as num?)?.toInt(),
      );
}
