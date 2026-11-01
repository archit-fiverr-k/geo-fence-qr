import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../domain/attendance_session_model.dart';
import '../domain/professor_lecture_model.dart';

class ProfessorRepository {
  final ApiClient _client;

  ProfessorRepository([ApiClient? client]) : _client = client ?? ApiClient();

  /// Fetch today's classes for the logged-in professor / principal
  Future<List<ProfessorLectureModel>> getTodayClasses() async {
    try {
      final response = await _client.dio.get(ApiConstants.schedules);
      if (response.data['success'] == true) {
        final list = (response.data['schedules'] as List<dynamic>? ?? []).map((c) {
          return ProfessorLectureModel(
            lectureId: c['id'] ?? '',
            courseCode: c['courseCode'] ?? '',
            courseName: c['courseName'] ?? '',
            sectionName: 'Section A',
            academicYear: '2026-2027',
            classroom: c['classroom'] ?? '',
            startTime: c['startTime'] ?? '',
            endTime: c['endTime'] ?? '',
            attendanceOpensAt: c['startTime'] ?? '',
            attendanceState: 'UPCOMING',
            status: 'SCHEDULED',
            counts: const LectureCounts(submitted: 0, pending: 0, approved: 0, rejected: 0),
          );
        }).toList();
        return list;
      }
      return [];
    } on DioException catch (e) {
      debugPrint('Error getting classes: $e');
      return [];
    }
  }

  /// Start attendance session (Calls atomic backend PostgreSQL transaction)
  Future<AttendanceSessionModel> startAttendanceSession(String scheduleId) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.startAttendanceSession,
        data: {'scheduleId': scheduleId, 'qrRefreshSeconds': 20},
      );

      if (response.data['success'] == true) {
        final session = response.data['session'];
        final currentQr = response.data['currentQr'];
        return AttendanceSessionModel(
          sessionId: (session?['id'] ?? '') as String,
          lectureId: scheduleId,
          currentTokenId: (currentQr?['id'] ?? '') as String?,
          status: (session?['status'] ?? 'ACTIVE') as String,
          token: (currentQr?['token'] ?? '') as String?,
          sequenceNumber: (currentQr?['generation'] as num?)?.toInt() ?? 1,
          expiresAt: currentQr?['expiresAt'] != null
              ? DateTime.tryParse(currentQr['expiresAt'].toString())
              : null,
        );
      } else {
        throw Exception(response.data['message'] ?? 'Could not start session');
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Error starting session';
      throw Exception(msg);
    }
  }

  /// End attendance session
  Future<void> endAttendanceSession(String sessionId) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.endAttendanceSession(sessionId),
      );
      if (response.data['success'] != true) {
        throw Exception(response.data['message'] ?? 'Could not end session');
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Error ending session';
      throw Exception(msg);
    }
  }

  /// Manually rotate QR code
  Future<void> rotateQr(String sessionId) async {
    try {
      await _client.dio.post(ApiConstants.rotateQr(sessionId));
    } catch (e) {
      debugPrint('Error rotating QR: $e');
    }
  }

  /// Fetch live session status, active rotating QR, and attendees
  Future<Map<String, dynamic>> getLiveSession(String sessionId) async {
    try {
      final response = await _client.dio.get(ApiConstants.sessionDetails(sessionId));
      if (response.data['success'] == true) {
        final session = response.data['session'] ?? {};
        final attendeesRaw = session['recentCheckIns'] as List<dynamic>? ?? [];
        final attendees = attendeesRaw.map((a) {
          return PresentStudentModel(
            studentId: a['studentIdNumber'] as String? ?? a['recordId'] as String,
            rollNumber: a['studentIdNumber'] as String? ?? '',
            fullName: a['studentName'] as String? ?? 'Student',
            markedAt: DateTime.tryParse(a['markedAt']?.toString() ?? '') ?? DateTime.now(),
          );
        }).toList();

        return {
          'session': session,
          'currentToken': session['currentQr'],
          'presentStudents': attendees,
          'presentCount': session['presentCount'] ?? attendees.length,
          'totalEnrolled': session['totalEnrolled'] ?? 0,
          'remainingCount': session['remainingCount'] ?? 0,
        };
      }
      throw Exception(response.data['message'] ?? 'Failed to get live session');
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Error loading live session';
      throw Exception(msg);
    }
  }

  /// Schedule a class lecture
  Future<void> scheduleClass({
    required String courseId,
    required String sectionId,
    required dynamic classDate,
    required String startTime,
    required String endTime,
    required String classroom,
    String? geofenceId,
  }) async {
    try {
      final date = classDate is DateTime ? classDate : DateTime.tryParse(classDate.toString()) ?? DateTime.now();
      await _client.dio.post(
        ApiConstants.schedules,
        data: {
          'courseId': courseId,
          'dayOfWeek': date.weekday,
          'startTime': startTime,
          'endTime': endTime,
          'classroom': classroom,
        },
      );
    } catch (e) {
      debugPrint('Error scheduling class: $e');
    }
  }
}
