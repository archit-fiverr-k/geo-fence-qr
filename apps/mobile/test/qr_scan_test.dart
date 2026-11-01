import 'package:flutter_test/flutter_test.dart';
import 'package:smart_geofence_attendance/features/student/domain/scan_result_model.dart';
import 'package:smart_geofence_attendance/features/auth/domain/user_model.dart';

void main() {
  group('Student QR Scanning & Model Unit Tests', () {
    test('ScanResultModel parses successful attendance scan payload', () {
      final json = {
        'success': true,
        'attendance_id': 'rec-123',
        'course_name': 'Data Structures & Algorithms',
        'course_code': 'CS201',
        'student_name': 'Grace Hopper',
        'marked_at': '2026-10-25T10:00:00.000Z',
      };

      final result = ScanResultModel.fromJson(json);
      expect(result.success, true);
      expect(result.courseName, 'Data Structures & Algorithms');
      expect(result.courseCode, 'CS201');
      expect(result.studentName, 'Grace Hopper');
      expect(result.isAlreadyUsed, false);
      expect(result.isExpired, false);
    });

    test('ScanResultModel parses server rejection errors accurately', () {
      final expiredJson = {
        'success': false,
        'error_code': 'QR_EXPIRED',
        'message': 'This QR code has expired. Please scan the newest code on the screen.',
      };

      final expiredResult = ScanResultModel.fromJson(expiredJson);
      expect(expiredResult.success, false);
      expect(expiredResult.errorCode, 'QR_EXPIRED');
      expect(expiredResult.isExpired, true);

      final usedJson = {
        'success': false,
        'error_code': 'QR_ALREADY_USED',
        'message': 'This QR code has already been scanned and consumed.',
      };

      final usedResult = ScanResultModel.fromJson(usedJson);
      expect(usedResult.success, false);
      expect(usedResult.errorCode, 'QR_ALREADY_USED');
      expect(usedResult.isAlreadyUsed, true);
    });

    test('UserModel parses server-enforced role correctly without manual role selection', () {
      final studentJson = {
        'id': 'usr-001',
        'email': 'student@university.edu',
        'fullName': 'Grace Hopper',
        'role': 'STUDENT',
      };

      final student = UserModel.fromJson(studentJson);
      expect(student.role, UserRole.student);
      expect(student.fullName, 'Grace Hopper');

      final professorJson = {
        'id': 'usr-002',
        'email': 'turing@university.edu',
        'fullName': 'Prof. Alan Turing',
        'role': 'PROFESSOR',
      };

      final prof = UserModel.fromJson(professorJson);
      expect(prof.role, UserRole.professor);
    });

    test('QR Token URL scheme parser strips deep link prefix correctly', () {
      const urlToken = 'attendance://scan?token=a4f89b1234567890abcdef1234567890&session=xyz';
      String token = urlToken.trim();
      if (token.contains('token=')) {
        final uri = Uri.tryParse(token);
        if (uri != null && uri.queryParameters.containsKey('token')) {
          token = uri.queryParameters['token']!;
        } else {
          token = token.split('token=').last.split('&').first;
        }
      }
      expect(token, 'a4f89b1234567890abcdef1234567890');
    });
  });
}
