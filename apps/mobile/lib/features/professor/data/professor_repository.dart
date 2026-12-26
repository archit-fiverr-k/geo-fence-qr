import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/location_service.dart';
import '../domain/attendance_session_model.dart';
import '../domain/professor_lecture_model.dart';

class ProfessorRepository {
  final ApiClient _client;

  ProfessorRepository([ApiClient? client]) : _client = client ?? ApiClient();

  Exception _fail(Object e, String fallback) => Exception(ApiClient.messageOf(e, fallback));

  /// Classes from a week ago to two weeks ahead, plus any open session.
  Future<List<ProfessorLectureModel>> getClasses() async {
    try {
      final response = await _client.dio.get(ApiConstants.professorDashboard);
      return (response.data['classes'] as List<dynamic>? ?? const [])
          .map((c) => ProfessorLectureModel.fromJson(c as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _fail(e, 'Could not load your classes.');
    }
  }

  Future<List<CourseOption>> getCourses() async {
    try {
      final response = await _client.dio.get(ApiConstants.professorCourses);
      return (response.data['courses'] as List<dynamic>? ?? const [])
          .map((c) => CourseOption.fromJson(c as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _fail(e, 'Could not load subjects.');
    }
  }

  Future<List<YearGroup>> getYearGroups() async {
    try {
      final response = await _client.dio.get(ApiConstants.professorYears);
      return (response.data['years'] as List<dynamic>? ?? const [])
          .map((y) => YearGroup.fromJson(y as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _fail(e, 'Could not load year groups.');
    }
  }

  Future<ProfessorLectureModel> scheduleClass({
    required String courseId,
    required String targetYear,
    String? targetSection,
    required String classDate,
    required String startTime,
    required String endTime,
    required String classroom,
  }) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.scheduleClass,
        data: {
          'courseId': courseId,
          'targetYear': targetYear,
          if (targetSection != null && targetSection.isNotEmpty) 'targetSection': targetSection,
          'classDate': classDate,
          'startTime': startTime,
          'endTime': endTime,
          'classroom': classroom,
        },
      );
      return ProfessorLectureModel.fromJson(response.data['lecture'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _fail(e, 'Could not schedule the class.');
    }
  }

  Future<void> cancelClass(String lectureId) async {
    try {
      await _client.dio.post(ApiConstants.cancelClass(lectureId));
    } on DioException catch (e) {
      throw _fail(e, 'Could not cancel the class.');
    }
  }

  Future<ClassRegister> getClassAttendance(String lectureId) async {
    try {
      final response = await _client.dio.get(ApiConstants.classAttendance(lectureId));
      return ClassRegister.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _fail(e, 'Could not load the register.');
    }
  }

  /// Opens (or resumes) the attendance session. The professor's current
  /// location becomes the classroom geofence centre.
  Future<AttendanceSessionModel> startAttendanceSession(String lectureId, Position position, {int? radiusM}) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.startAttendanceSession,
        data: {
          'lectureId': lectureId,
          ...LocationService.toPayload(position),
          if (radiusM != null) 'radiusM': radiusM,
        },
      );
      return AttendanceSessionModel.fromStartJson(lectureId, response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _fail(e, 'Could not start attendance.');
    }
  }

  /// Closes the session: the current QR is invalidated and the class completed.
  Future<void> endAttendanceSession(String sessionId) async {
    try {
      await _client.dio.post(ApiConstants.endAttendanceSession, data: {'sessionId': sessionId});
    } on DioException catch (e) {
      throw _fail(e, 'Could not end attendance.');
    }
  }

  /// Forces a new QR code (e.g. if someone photographed the screen).
  Future<LiveQrToken?> rotateQr(String sessionId) async {
    try {
      final response = await _client.dio.post(ApiConstants.rotateQr, data: {'sessionId': sessionId});
      return LiveQrToken.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _fail(e, 'Could not change the QR code.');
    }
  }

  /// Long-poll: returns as soon as the QR code differs from [since]
  /// (a student scanned or it expired), or after about 8 seconds.
  Future<LiveSessionSnapshot> getLiveSession(String sessionId, {int? since, bool wait = false}) async {
    try {
      final response = await _client.dio.get(
        ApiConstants.liveSession(sessionId),
        queryParameters: {
          if (since != null) 'since': since,
          if (wait) 'wait': '1',
        },
        options: Options(receiveTimeout: const Duration(seconds: 20)),
      );
      return LiveSessionSnapshot.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _fail(e, 'Lost connection to the attendance session.');
    }
  }
}
