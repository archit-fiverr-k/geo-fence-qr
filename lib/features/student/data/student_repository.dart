import 'package:dio/dio.dart';
import '../../../core/services/device_id_service.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/location_service.dart';
import '../domain/scan_result_model.dart';
import '../domain/student_class_model.dart';

class StudentRepository {
  final ApiClient _client;

  StudentRepository([ApiClient? client]) : _client = client ?? ApiClient();

  /// Classes for the student's year from today to a week ahead, plus overall stats.
  Future<StudentDashboardData> getDashboard() async {
    try {
      final response = await _client.dio.get(ApiConstants.studentDashboard);
      final data = response.data as Map<String, dynamic>;
      return StudentDashboardData(
        classes: (data['classes'] as List<dynamic>? ?? const [])
            .map((c) => StudentClassModel.fromJson(c as Map<String, dynamic>))
            .toList(),
        stats: StudentStatsModel.fromJson(data['stats'] as Map<String, dynamic>? ?? const {}),
      );
    } on DioException catch (e) {
      throw Exception(ApiClient.messageOf(e, 'Could not load your classes.'));
    }
  }

  /// Submits a scanned attendance QR plus the device location, when known. Classes
  /// started on a laptop have no location check; for the rest the server answers
  /// LOCATION_REQUIRED without using up the code. The server
  /// verifies the single-use token, the student's year and the classroom area atomically.
  Future<ScanResultModel> submitQrToken(String qrData, Position? position) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.scanAttendanceQr,
        data: {
          'token': qrData.trim(),
          'deviceId': await DeviceIdService.instance.id,
          if (position != null) ...LocationService.toPayload(position),
        },
      );
      return ScanResultModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map<String, dynamic>) return ScanResultModel.fromJson(data);
      return ScanResultModel(
        success: false,
        errorCode: 'NETWORK_ERROR',
        message: ApiClient.messageOf(e, 'Could not reach the attendance server.'),
      );
    }
  }

  Future<List<HistoryEntry>> getAttendanceHistory() async {
    try {
      final response = await _client.dio.get(ApiConstants.studentHistory);
      return (response.data['history'] as List<dynamic>? ?? const [])
          .map((h) => HistoryEntry.fromJson(h as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw Exception(ApiClient.messageOf(e, 'Could not load your attendance.'));
    }
  }

  Future<List<SubjectSummary>> getAttendanceSummary() async {
    try {
      final response = await _client.dio.get(ApiConstants.studentSummary);
      return (response.data['summary'] as List<dynamic>? ?? const [])
          .map((s) => SubjectSummary.fromJson(s as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw Exception(ApiClient.messageOf(e, 'Could not load your attendance.'));
    }
  }
}
