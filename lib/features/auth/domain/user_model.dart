enum UserRole { student, professor, admin }

class UserModel {
  final String id;
  final String universityId;
  final String email;
  final String fullName;
  final UserRole role;
  final String? departmentName;
  final String? sectionName;
  final String? yearName;
  final String? rollNumber;
  final String? employeeId;
  final String? studentId;
  final String? professorId;

  const UserModel({
    required this.id,
    required this.universityId,
    required this.email,
    required this.fullName,
    required this.role,
    this.departmentName,
    this.sectionName,
    this.yearName,
    this.rollNumber,
    this.employeeId,
    this.studentId,
    this.professorId,
  });

  /// "2nd Year · Section A"
  String? get batch {
    if (yearName == null || yearName!.isEmpty) return null;
    return (sectionName == null || sectionName!.isEmpty) ? yearName : '$yearName · Section $sectionName';
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final roleStr = (json['role'] as String?)?.toUpperCase() ?? 'STUDENT';
    UserRole role;
    switch (roleStr) {
      case 'PROFESSOR':
        role = UserRole.professor;
        break;
      case 'ADMIN':
        role = UserRole.admin;
        break;
      case 'STUDENT':
      default:
        role = UserRole.student;
        break;
    }

    return UserModel(
      id: json['id'] as String,
      universityId: json['universityId'] as String? ?? json['university_id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      fullName: json['fullName'] as String? ?? json['full_name'] as String? ?? '',
      role: role,
      departmentName: json['department_name'] as String? ?? json['department'] as String?,
      sectionName: json['section_name'] as String? ?? json['section'] as String?,
      yearName: json['year_name'] as String? ?? json['year'] as String?,
      rollNumber: json['roll_number'] as String? ?? json['rollNumber'] as String?,
      employeeId: json['employee_id'] as String? ?? json['employeeId'] as String?,
      studentId: json['student_id'] as String?,
      professorId: json['professor_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'universityId': universityId,
      'email': email,
      'fullName': fullName,
      'role': role.name.toUpperCase(),
      'department_name': departmentName,
      'section_name': sectionName,
      'year_name': yearName,
      'roll_number': rollNumber,
      'employee_id': employeeId,
      'student_id': studentId,
      'professor_id': professorId,
    };
  }
}
