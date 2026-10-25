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
      final response = await _client.dio.get(ApiConstants.studentDashboard);
      if (response.data['success'] == true) {
        final list = (response.data['todayClasses'] as List<dynamic>? ?? [])
            .map((c) => StudentClassModel.fromJson(c as Map<String, dynamic>))
            .toList();
        return list;
      }
      return [];
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Failed to load dashboard';
      throw Exception(msg);
    }
  }

  /// Submit scanned QR token to backend for atomic verification & single-use consumption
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
      final response = await _client.dio.get(ApiConstants.studentDashboard);
      if (response.data['success'] == true && response.data['stats'] != null) {
        return StudentStatsModel.fromJson(response.data['stats']);
      }
    } catch (_) {}
    return const StudentStatsModel(totalClasses: 0, attendedClasses: 0, pendingClasses: 0, overallPercentage: 0);
  }

  /// Fetch attendance history
  Future<List<Map<String, dynamic>>> getAttendanceHistory() async {
    try {
      final response = await _client.dio.get(ApiConstants.studentHistory);
      if (response.data['success'] == true && response.data['history'] != null) {
        return List<Map<String, dynamic>>.from(response.data['history']);
      }
    } catch (_) {}
    return [];
  }

  /// Fetch attendance summary
  Future<List<Map<String, dynamic>>> getAttendanceSummary() async {
    try {
      final response = await _client.dio.get(ApiConstants.studentSummary);
      if (response.data['success'] == true && response.data['summary'] != null) {
        return List<Map<String, dynamic>>.from(response.data['summary']);
      }
    } catch (_) {}
    return [];
  }
}
