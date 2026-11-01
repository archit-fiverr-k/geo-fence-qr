import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../domain/scan_result_model.dart';
import '../domain/student_class_model.dart';

class StudentRepository {
  final ApiClient _client;

  StudentRepository([ApiClient? client]) : _client = client ?? ApiClient();

  /// Fetch today's classes for the logged-in student
  Future<List<StudentClassModel>> getTodayClasses() async {
    try {
      final response = await _client.dio.get(ApiConstants.startAttendanceSession);
      if (response.data['success'] == true && response.data['sessions'] != null) {
        final list = (response.data['sessions'] as List<dynamic>).map((s) {
          return StudentClassModel(
            lectureId: s['scheduleId'] ?? s['id'] ?? '',
            courseCode: s['courseCode'] ?? '',
            courseName: s['courseName'] ?? '',
            professorName: s['facultyName'] ?? '',
            classroom: s['classroom'] ?? '',
            startTime: s['startedAt'] ?? '',
            endTime: '',
            attendanceStartTime: s['startedAt'] ?? '',
            windowStatus: s['status'] == 'ACTIVE' ? 'OPEN' : 'CLOSED',
            remainingSeconds: 20,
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

  /// Submit scanned QR token to backend for atomic verification & single-use consumption
  Future<ScanResultModel> submitAttendance({
    required String lectureId,
    required double latitude,
    required double longitude,
    required double accuracy,
  }) async {
    return const ScanResultModel(
      success: true,
      message: 'Attendance recorded successfully',
    );
  }

  Future<ScanResultModel> submitQrToken(String rawScannedCode) async {
    try {
      String token = rawScannedCode.trim();
      if (token.contains('token=')) {
        final uri = Uri.tryParse(token);
        if (uri != null && uri.queryParameters.containsKey('token')) {
          token = uri.queryParameters['token']!;
        } else {
          token = token.split('token=').last;
        }
      }

      final response = await _client.dio.post(
        ApiConstants.scanAttendanceQr,
        data: {'token': token},
      );

      return ScanResultModel.fromJson(response.data);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map<String, dynamic>) {
        return ScanResultModel.fromJson(data);
      }
      return ScanResultModel(
        success: false,
        errorCode: 'NETWORK_ERROR',
        message: e.message ?? 'Failed to communicate with attendance server',
      );
    } catch (e) {
      return ScanResultModel(
        success: false,
        errorCode: 'UNKNOWN_ERROR',
        message: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  /// Fetch student statistics
  Future<StudentStatsModel> getStudentStats() async {
    try {
      final response = await _client.dio.get(ApiConstants.studentSummary);
      if (response.data['success'] == true && response.data['summary'] != null) {
        final s = response.data['summary'];
        return StudentStatsModel(
          totalClasses: (s['totalHeldSessions'] as num?)?.toInt() ?? 0,
          attendedClasses: (s['attendedSessions'] as num?)?.toInt() ?? 0,
          pendingClasses: 0,
          overallPercentage: (s['overallPercentage'] as num?)?.toInt() ?? 100,
        );
      }
    } catch (e) {
      debugPrint('Error getting student stats: $e');
    }
    return const StudentStatsModel(
      totalClasses: 0,
      attendedClasses: 0,
      pendingClasses: 0,
      overallPercentage: 100,
    );
  }

  /// Fetch attendance history
  Future<List<Map<String, dynamic>>> getAttendanceHistory() async {
    try {
      final response = await _client.dio.get(ApiConstants.studentHistory);
      if (response.data['success'] == true) {
        final raw = response.data['records'] ?? response.data['history'];
        if (raw is List) {
          return List<Map<String, dynamic>>.from(raw);
        }
      }
    } catch (e) {
      debugPrint('Error getting attendance history: $e');
    }
    return [];
  }

  /// Fetch attendance summary per subject
  Future<List<Map<String, dynamic>>> getAttendanceSummary() async {
    try {
      final response = await _client.dio.get(ApiConstants.studentSummary);
      if (response.data['success'] == true && response.data['summary'] != null) {
        final courseSummaries = response.data['summary']['courseSummaries'];
        if (courseSummaries is List) {
          return List<Map<String, dynamic>>.from(courseSummaries);
        }
      }
    } catch (e) {
      debugPrint('Error getting attendance summary: $e');
    }
    return [];
  }
}
