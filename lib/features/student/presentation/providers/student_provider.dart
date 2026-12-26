import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../data/student_repository.dart';
import '../../domain/scan_result_model.dart';
import '../../domain/student_class_model.dart';

final studentRepositoryProvider = Provider<StudentRepository>((ref) => StudentRepository());

class StudentDashboardState {
  final bool isLoading;
  final bool hasLoaded;
  final List<StudentClassModel> classes;
  final StudentStatsModel? stats;
  final String? errorMessage;

  const StudentDashboardState({
    this.isLoading = false,
    this.hasLoaded = false,
    this.classes = const [],
    this.stats,
    this.errorMessage,
  });

  List<StudentClassModel> get openNow => classes.where((c) => c.canScan).toList();
  List<StudentClassModel> get today => classes.where((c) => c.isToday && !c.canScan).toList();
  List<StudentClassModel> get later => classes.where((c) => !c.isToday && !c.canScan).toList();

  StudentDashboardState copyWith({
    bool? isLoading,
    bool? hasLoaded,
    List<StudentClassModel>? classes,
    StudentStatsModel? stats,
    String? errorMessage,
  }) {
    return StudentDashboardState(
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      classes: classes ?? this.classes,
      stats: stats ?? this.stats,
      errorMessage: errorMessage,
    );
  }
}

class StudentDashboardNotifier extends StateNotifier<StudentDashboardState> {
  final StudentRepository _repository;

  StudentDashboardNotifier(this._repository) : super(const StudentDashboardState()) {
    loadDashboard();
  }

  Future<void> loadDashboard() async {
    state = state.copyWith(isLoading: true);
    try {
      final data = await _repository.getDashboard();
      if (!mounted) return;
      state = state.copyWith(isLoading: false, hasLoaded: true, classes: data.classes, stats: data.stats);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<ScanResultModel> submitScannedToken(String qrData, Position? position) async {
    final result = await _repository.submitQrToken(qrData, position);
    // Only refresh on a final outcome; retries while the class queues up must stay cheap.
    if (result.success || result.isAlreadyMarked) unawaited(loadDashboard());
    return result;
  }
}

final studentDashboardProvider = StateNotifierProvider<StudentDashboardNotifier, StudentDashboardState>((ref) {
  return StudentDashboardNotifier(ref.watch(studentRepositoryProvider));
});

final attendanceHistoryProvider = FutureProvider.autoDispose<List<HistoryEntry>>((ref) {
  return ref.watch(studentRepositoryProvider).getAttendanceHistory();
});

final attendanceSummaryProvider = FutureProvider.autoDispose<List<SubjectSummary>>((ref) {
  return ref.watch(studentRepositoryProvider).getAttendanceSummary();
});
