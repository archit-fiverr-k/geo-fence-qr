import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/location_service.dart';
import '../../data/professor_repository.dart';
import '../../domain/attendance_session_model.dart';
import '../../domain/professor_lecture_model.dart';

final professorRepositoryProvider = Provider<ProfessorRepository>((ref) => ProfessorRepository());

String _msg(Object e) => e.toString().replaceAll('Exception: ', '');

// ── Classes ────────────────────────────────────────────────────────────────

class ProfessorDashboardState {
  final bool isLoading;
  final bool hasLoaded;
  final List<ProfessorLectureModel> classes;
  final String? errorMessage;

  const ProfessorDashboardState({
    this.isLoading = false,
    this.hasLoaded = false,
    this.classes = const [],
    this.errorMessage,
  });

  /// Attendance currently running (normally at most one).
  List<ProfessorLectureModel> get open => classes.where((c) => c.isOpen).toList();
  List<ProfessorLectureModel> get today => classes.where((c) => c.isToday && !c.isOpen).toList();
  List<ProfessorLectureModel> get upcoming =>
      classes.where((c) => !c.isToday && !c.isPast && !c.isOpen).toList();
  List<ProfessorLectureModel> get recent =>
      classes.where((c) => c.isPast && !c.isOpen).toList().reversed.toList();

  ProfessorDashboardState copyWith({
    bool? isLoading,
    bool? hasLoaded,
    List<ProfessorLectureModel>? classes,
    String? errorMessage,
  }) {
    return ProfessorDashboardState(
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      classes: classes ?? this.classes,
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
    state = state.copyWith(isLoading: true);
    try {
      final classes = await _repository.getClasses();
      if (!mounted) return;
      state = state.copyWith(isLoading: false, hasLoaded: true, classes: classes);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: _msg(e));
    }
  }

  Future<void> cancelClass(String lectureId) async {
    await _repository.cancelClass(lectureId);
    await loadDashboard();
  }
}

final professorDashboardProvider =
    StateNotifierProvider<ProfessorDashboardNotifier, ProfessorDashboardState>((ref) {
  return ProfessorDashboardNotifier(ref.watch(professorRepositoryProvider));
});

final courseOptionsProvider = FutureProvider.autoDispose<List<CourseOption>>((ref) {
  return ref.watch(professorRepositoryProvider).getCourses();
});

final yearGroupsProvider = FutureProvider.autoDispose<List<YearGroup>>((ref) {
  return ref.watch(professorRepositoryProvider).getYearGroups();
});

final classRegisterProvider = FutureProvider.autoDispose.family<ClassRegister, String>((ref, lectureId) {
  return ref.watch(professorRepositoryProvider).getClassAttendance(lectureId);
});

// ── Live attendance (long-poll keeps the QR in sync) ─────────────────────────

class LiveAttendanceState {
  final bool isLoading;
  final AttendanceSessionModel? session;
  final LiveSessionInfo? info;
  final LiveQrToken? token;
  final List<PresentStudentModel> presentStudents;
  final PresentStudentModel? lastMarked;
  final int eligibleCount;
  final String? errorMessage;
  final bool isEnded;
  final bool isEnding;
  final bool isReconnecting;

  const LiveAttendanceState({
    this.isLoading = false,
    this.session,
    this.info,
    this.token,
    this.presentStudents = const [],
    this.lastMarked,
    this.eligibleCount = 0,
    this.errorMessage,
    this.isEnded = false,
    this.isEnding = false,
    this.isReconnecting = false,
  });

  int get presentCount => presentStudents.length;

  LiveAttendanceState copyWith({
    bool? isLoading,
    AttendanceSessionModel? session,
    LiveSessionInfo? info,
    LiveQrToken? token,
    List<PresentStudentModel>? presentStudents,
    PresentStudentModel? lastMarked,
    int? eligibleCount,
    String? errorMessage,
    bool? isEnded,
    bool? isEnding,
    bool? isReconnecting,
  }) {
    return LiveAttendanceState(
      isLoading: isLoading ?? this.isLoading,
      session: session ?? this.session,
      info: info ?? this.info,
      token: token ?? this.token,
      presentStudents: presentStudents ?? this.presentStudents,
      lastMarked: lastMarked ?? this.lastMarked,
      eligibleCount: eligibleCount ?? this.eligibleCount,
      errorMessage: errorMessage,
      isEnded: isEnded ?? this.isEnded,
      isEnding: isEnding ?? this.isEnding,
      isReconnecting: isReconnecting ?? this.isReconnecting,
    );
  }
}

class LiveAttendanceNotifier extends StateNotifier<LiveAttendanceState> {
  final ProfessorRepository _repository;
  final String lectureId;
  bool _polling = false;
  bool _disposed = false;

  LiveAttendanceNotifier(this._repository, this.lectureId) : super(const LiveAttendanceState(isLoading: true)) {
    initSession();
  }

  Future<void> initSession() async {
    state = const LiveAttendanceState(isLoading: true);
    try {
      final position = await LocationService.instance.getCurrentLocation();
      final session = await _repository.startAttendanceSession(lectureId, position);
      if (_disposed) return;
      state = state.copyWith(
        isLoading: false,
        session: session,
        token: session.token,
        eligibleCount: session.eligibleCount,
      );
      // First snapshot without waiting so the header and any resumed list appear at once.
      await _apply(() => _repository.getLiveSession(session.sessionId));
      _pollLoop(session.sessionId);
    } catch (e) {
      if (_disposed) return;
      state = state.copyWith(isLoading: false, errorMessage: _msg(e));
    }
  }

  Future<void> _apply(Future<LiveSessionSnapshot> Function() fetch) async {
    final snap = await fetch();
    if (_disposed) return;
    state = state.copyWith(
      info: snap.info,
      token: snap.token,
      presentStudents: snap.presentStudents,
      lastMarked: snap.lastMarked,
      eligibleCount: snap.eligibleCount,
      isEnded: snap.status != 'ACTIVE',
      isReconnecting: false,
    );
  }

  /// Each request returns as soon as the QR changes, so the next code appears
  /// on screen a fraction of a second after a student scans.
  Future<void> _pollLoop(String sessionId) async {
    if (_polling) return;
    _polling = true;
    var failures = 0;
    while (!_disposed && !state.isEnded) {
      try {
        await _apply(() => _repository.getLiveSession(sessionId, since: state.token?.sequenceNumber, wait: true));
        failures = 0;
      } catch (_) {
        if (_disposed) break;
        failures++;
        state = state.copyWith(isReconnecting: true);
        await Future<void>.delayed(Duration(milliseconds: 500 * failures.clamp(1, 6)));
      }
    }
    _polling = false;
  }

  Future<void> rotateQrToken() async {
    final sessionId = state.session?.sessionId;
    if (sessionId == null || state.isEnded) return;
    try {
      final token = await _repository.rotateQr(sessionId);
      if (!_disposed && token != null) state = state.copyWith(token: token);
    } catch (_) {}
  }

  Future<bool> endAttendance() async {
    final sessionId = state.session?.sessionId;
    if (sessionId == null) return false;
    state = state.copyWith(isEnding: true);
    try {
      await _repository.endAttendanceSession(sessionId);
      try {
        await _apply(() => _repository.getLiveSession(sessionId));
      } catch (_) {}
      if (!_disposed) state = state.copyWith(isEnding: false, isEnded: true);
      return true;
    } catch (e) {
      if (!_disposed) state = state.copyWith(isEnding: false, errorMessage: _msg(e));
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final liveAttendanceProvider =
    StateNotifierProvider.autoDispose.family<LiveAttendanceNotifier, LiveAttendanceState, String>((ref, lectureId) {
  return LiveAttendanceNotifier(ref.watch(professorRepositoryProvider), lectureId);
});
