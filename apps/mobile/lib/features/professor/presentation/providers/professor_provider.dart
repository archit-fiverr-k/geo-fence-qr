import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/professor_repository.dart';
import '../../domain/attendance_session_model.dart';
import '../../domain/professor_lecture_model.dart';

final professorRepositoryProvider = Provider<ProfessorRepository>((ref) {
  return ProfessorRepository();
});

// ── Dashboard State & Notifier ─────────────────────────────────────────────
class ProfessorDashboardState {
  final bool isLoading;
  final List<ProfessorLectureModel> todayClasses;
  final String? errorMessage;

  const ProfessorDashboardState({
    this.isLoading = false,
    this.todayClasses = const [],
    this.errorMessage,
  });

  ProfessorDashboardState copyWith({
    bool? isLoading,
    List<ProfessorLectureModel>? todayClasses,
    String? errorMessage,
  }) {
    return ProfessorDashboardState(
      isLoading: isLoading ?? this.isLoading,
      todayClasses: todayClasses ?? this.todayClasses,
      errorMessage: errorMessage,
    );
  }
}

class ProfessorDashboardNotifier extends StateNotifier<ProfessorDashboardState> {
  final ProfessorRepository _repository;

  ProfessorDashboardNotifier(this._repository) : super(const ProfessorDashboardState()) {
    loadDashboard();
  }

  Future<void> loadDashboard() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final classes = await _repository.getTodayClasses();
      state = state.copyWith(isLoading: false, todayClasses: classes);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }
}

final professorDashboardProvider =
    StateNotifierProvider<ProfessorDashboardNotifier, ProfessorDashboardState>((ref) {
  final repo = ref.watch(professorRepositoryProvider);
  return ProfessorDashboardNotifier(repo);
});

// ── Live Attendance Session State & Notifier (Automatic Polling Stream) ───
class LiveAttendanceState {
  final bool isLoading;
  final AttendanceSessionModel? session;
  final String? currentQrToken;
  final int sequenceNumber;
  final DateTime? expiresAt;
  final List<PresentStudentModel> presentStudents;
  final String? errorMessage;
  final bool isEnded;

  const LiveAttendanceState({
    this.isLoading = false,
    this.session,
    this.currentQrToken,
    this.sequenceNumber = 1,
    this.expiresAt,
    this.presentStudents = const [],
    this.errorMessage,
    this.isEnded = false,
  });

  int get presentCount => presentStudents.length;

  LiveAttendanceState copyWith({
    bool? isLoading,
    AttendanceSessionModel? session,
    String? currentQrToken,
    int? sequenceNumber,
    DateTime? expiresAt,
    List<PresentStudentModel>? presentStudents,
    String? errorMessage,
    bool? isEnded,
  }) {
    return LiveAttendanceState(
      isLoading: isLoading ?? this.isLoading,
      session: session ?? this.session,
      currentQrToken: currentQrToken ?? this.currentQrToken,
      sequenceNumber: sequenceNumber ?? this.sequenceNumber,
      expiresAt: expiresAt ?? this.expiresAt,
      presentStudents: presentStudents ?? this.presentStudents,
      errorMessage: errorMessage,
      isEnded: isEnded ?? this.isEnded,
    );
  }
}

class LiveAttendanceNotifier extends StateNotifier<LiveAttendanceState> {
  final ProfessorRepository _repository;
  final String lectureId;
  Timer? _pollingTimer;

  LiveAttendanceNotifier(this._repository, this.lectureId)
      : super(const LiveAttendanceState(isLoading: true)) {
    initSession();
  }

  Future<void> initSession() async {
    state = state.copyWith(isLoading: true);
    try {
      final session = await _repository.startAttendanceSession(lectureId);

      state = state.copyWith(
        isLoading: false,
        session: session,
        currentQrToken: session.token,
        sequenceNumber: session.sequenceNumber,
        expiresAt: session.expiresAt,
      );

      // Start live sync timer to pull latest rotating QR token and attendee list
      _startLivePolling(session.sessionId);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  void _startLivePolling(String sessionId) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) async {
      if (state.isEnded) return;
      try {
        final liveData = await _repository.getLiveSession(sessionId);
        final currentToken = liveData['currentToken'];
        final attendees = liveData['presentStudents'] as List<PresentStudentModel>;

        if (currentToken != null) {
          final nextGen = (currentToken['generation'] ?? currentToken['sequence_number'] as num?)?.toInt() ?? state.sequenceNumber;
          final nextExpiresStr = currentToken['expiresAt'] ?? currentToken['expires_at'];
          final nextExpires = nextExpiresStr != null ? DateTime.tryParse(nextExpiresStr.toString()) : state.expiresAt;

          state = state.copyWith(
            currentQrToken: currentToken['token'] as String?,
            sequenceNumber: nextGen,
            expiresAt: nextExpires,
            presentStudents: attendees,
          );
        } else {
          state = state.copyWith(presentStudents: attendees);
        }
      } catch (_) {}
    });
  }

  Future<void> endAttendance() async {
    final sessionId = state.session?.sessionId;
    if (sessionId == null) return;

    _pollingTimer?.cancel();
    state = state.copyWith(isLoading: true);
    try {
      await _repository.endAttendanceSession(sessionId);
      state = state.copyWith(isLoading: false, isEnded: true);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }
}

final liveAttendanceProvider = StateNotifierProvider.family<LiveAttendanceNotifier,
    LiveAttendanceState, String>((ref, lectureId) {
  final repo = ref.watch(professorRepositoryProvider);
  return LiveAttendanceNotifier(repo, lectureId);
});
