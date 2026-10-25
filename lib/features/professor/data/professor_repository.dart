import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../domain/attendance_session_model.dart';
import '../domain/professor_lecture_model.dart';

class ProfessorRepository {
  final ApiClient _client;

  ProfessorRepository([ApiClient? client]) : _client = client ?? ApiClient();

  /// Fetch today's classes for the logged-in professor
  Future<List<ProfessorLectureModel>> getTodayClasses() async {
    try {
      final response = await _client.dio.get(ApiConstants.professorDashboard);
      if (response.data['success'] == true) {
        final list = (response.data['todayClasses'] as List<dynamic>? ?? [])
            .map((c) => ProfessorLectureModel.fromJson(c as Map<String, dynamic>))
            .toList();
        return list;
      }
      return [];
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Failed to load dashboard';
      throw Exception(msg);
    }
  }

  /// Start attendance session (Calls atomic backend PostgreSQL transaction)
  Future<AttendanceSessionModel> startAttendanceSession(String lectureId) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.startAttendanceSession,
        data: {'lectureId': lectureId},
      );

      if (response.data['success'] == true) {
        final data = response.data;
        return AttendanceSessionModel(
          sessionId: data['session_id'] as String,
          lectureId: lectureId,
          currentTokenId: data['token_id'] as String?,
          status: 'ACTIVE',
          token: data['token'] as String?,
          sequenceNumber: (data['sequence_number'] as num?)?.toInt() ?? 1,
          expiresAt: data['expires_at'] != null ? DateTime.tryParse(data['expires_at'].toString()) : null,
        );
      } else {
        throw Exception(response.data['message'] ?? 'Could not start session');
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Error starting session';
      throw Exception(msg);
    }
  }

  /// End attendance session (Invalidates active token, updates lecture to COMPLETED)
  Future<void> endAttendanceSession(String sessionId) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.endAttendanceSession,
        data: {'sessionId': sessionId},
      );
      if (response.data['success'] != true) {
        throw Exception(response.data['message'] ?? 'Could not end session');
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Error ending session';
      throw Exception(msg);
    }
  }

  /// Fetch live session status, active rotating QR, and attendees
  Future<Map<String, dynamic>> getLiveSession(String sessionId) async {
    try {
      final response = await _client.dio.get(ApiConstants.liveSession(sessionId));
      if (response.data['success'] == true) {
        final attendeesRaw = response.data['presentStudents'] as List<dynamic>? ?? [];
        final attendees = attendeesRaw.map((a) {
          return PresentStudentModel(
            studentId: a['student_id'] as String? ?? a['id'] as String,
            rollNumber: a['roll_number'] as String? ?? '',
            fullName: a['full_name'] as String? ?? 'Student',
            markedAt: DateTime.tryParse(a['marked_at'].toString()) ?? DateTime.now(),
          );
        }).toList();

        return {
          'session': response.data['session'],
          'currentToken': response.data['currentToken'],
          'presentStudents': attendees,
          'presentCount': response.data['presentCount'] ?? attendees.length,
        };
      }
      throw Exception(response.data['message'] ?? 'Failed to get live session');
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Error loading live session';
      throw Exception(msg);
    }
  }

  /// Schedule a new lecture
  Future<void> scheduleClass({
    required String courseId,
    required String sectionId,
    required String classDate,
    required String startTime,
    required String endTime,
    required String classroom,
    String? geofenceId,
  }) async {
    try {
      await _client.dio.post(
        ApiConstants.scheduleClass,
        data: {
          'courseId': courseId,
          'classDate': classDate,
          'startTime': startTime,
          'endTime': endTime,
          'classroom': classroom,
        },
      );
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Error scheduling class';
      throw Exception(msg);
    }
  }

  Future<Map<String, dynamic>> getClassAttendance(String lectureId) async {
    try {
      final response = await _client.dio.get(ApiConstants.classAttendance(lectureId));
      return response.data;
    } catch (_) {
      return {'submissions': [], 'counts': const LectureCounts(submitted: 0, pending: 0, approved: 0, rejected: 0)};
    }
  }
}
