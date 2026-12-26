/// A class the professor has scheduled for a year group.
class ProfessorLectureModel {
  final String lectureId;
  final String courseId;
  final String courseCode;
  final String courseName;
  final String? targetYear;
  final String? targetSection;
  final String audience;
  final String classDate; // YYYY-MM-DD
  final bool isToday;
  final String classroom;
  final String startTime; // HH:MM
  final String endTime;
  final String status; // SCHEDULED | ATTENDANCE_OPEN | COMPLETED | CANCELLED
  final int presentCount;
  final int eligibleCount;

  const ProfessorLectureModel({
    required this.lectureId,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    this.targetYear,
    this.targetSection,
    required this.audience,
    required this.classDate,
    required this.isToday,
    required this.classroom,
    required this.startTime,
    required this.endTime,
    required this.status,
    this.presentCount = 0,
    this.eligibleCount = 0,
  });

  bool get isScheduled => status == 'SCHEDULED';
  bool get isOpen => status == 'ATTENDANCE_OPEN';
  bool get isCompleted => status == 'COMPLETED';
  bool get isCancelled => status == 'CANCELLED';

  DateTime get date => DateTime.tryParse(classDate) ?? DateTime.now();
  bool get isPast {
    final now = DateTime.now();
    return date.isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Attendance can be started only on the day of the class.
  bool get canStartAttendance => (isScheduled && isToday) || isOpen;

  factory ProfessorLectureModel.fromJson(Map<String, dynamic> json) {
    return ProfessorLectureModel(
      lectureId: json['lectureId'].toString(),
      courseId: json['courseId']?.toString() ?? '',
      courseCode: json['courseCode'] as String? ?? '',
      courseName: json['courseName'] as String? ?? '',
      targetYear: json['targetYear'] as String?,
      targetSection: json['targetSection'] as String?,
      audience: json['audience'] as String? ?? '',
      classDate: json['classDate'] as String? ?? '',
      isToday: json['isToday'] == true,
      classroom: json['classroom'] as String? ?? '',
      startTime: json['startTime'] as String? ?? '',
      endTime: json['endTime'] as String? ?? '',
      status: json['status'] as String? ?? 'SCHEDULED',
      presentCount: (json['presentCount'] as num?)?.toInt() ?? 0,
      eligibleCount: (json['eligibleCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class CourseOption {
  final String id;
  final String code;
  final String name;
  final String? year;
  final bool assigned;

  const CourseOption({required this.id, required this.code, required this.name, this.year, this.assigned = false});

  factory CourseOption.fromJson(Map<String, dynamic> json) => CourseOption(
        id: json['id'].toString(),
        code: json['courseCode'] as String? ?? '',
        name: json['courseName'] as String? ?? '',
        year: json['year']?.toString(),
        assigned: json['assigned'] == true,
      );
}

class YearGroup {
  final String year;
  final int studentCount;
  final List<SectionGroup> sections;

  const YearGroup({required this.year, required this.studentCount, required this.sections});

  factory YearGroup.fromJson(Map<String, dynamic> json) => YearGroup(
        year: json['year'] as String,
        studentCount: (json['studentCount'] as num?)?.toInt() ?? 0,
        sections: (json['sections'] as List<dynamic>? ?? const [])
            .map((s) => SectionGroup.fromJson(s as Map<String, dynamic>))
            .where((s) => s.section.isNotEmpty)
            .toList(),
      );
}

class SectionGroup {
  final String section;
  final int studentCount;
  const SectionGroup({required this.section, required this.studentCount});

  factory SectionGroup.fromJson(Map<String, dynamic> json) => SectionGroup(
        section: json['section']?.toString() ?? '',
        studentCount: (json['studentCount'] as num?)?.toInt() ?? 0,
      );
}

/// One row of the class register.
class RosterEntry {
  final String studentId;
  final String rollNumber;
  final String fullName;
  final String? year;
  final String? section;
  final bool present;
  final DateTime? markedAt;

  const RosterEntry({
    required this.studentId,
    required this.rollNumber,
    required this.fullName,
    this.year,
    this.section,
    required this.present,
    this.markedAt,
  });

  factory RosterEntry.fromJson(Map<String, dynamic> json) => RosterEntry(
        studentId: json['student_id']?.toString() ?? '',
        rollNumber: json['roll_number']?.toString() ?? '',
        fullName: json['full_name'] as String? ?? 'Student',
        year: json['year'] as String?,
        section: json['section']?.toString(),
        present: json['status'] == 'PRESENT',
        markedAt: json['marked_at'] == null ? null : DateTime.tryParse(json['marked_at'].toString())?.toLocal(),
      );
}

class ClassRegister {
  final ProfessorLectureModel lecture;
  final List<RosterEntry> roster;
  final int presentCount;
  final int eligibleCount;

  const ClassRegister({required this.lecture, required this.roster, required this.presentCount, required this.eligibleCount});

  factory ClassRegister.fromJson(Map<String, dynamic> json) => ClassRegister(
        lecture: ProfessorLectureModel.fromJson(json['lecture'] as Map<String, dynamic>),
        roster: (json['roster'] as List<dynamic>? ?? const [])
            .map((r) => RosterEntry.fromJson(r as Map<String, dynamic>))
            .toList(),
        presentCount: (json['presentCount'] as num?)?.toInt() ?? 0,
        eligibleCount: (json['eligibleCount'] as num?)?.toInt() ?? 0,
      );
}
