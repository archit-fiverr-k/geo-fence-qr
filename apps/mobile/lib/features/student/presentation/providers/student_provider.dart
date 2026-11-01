import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/student_repository.dart';
import '../../domain/scan_result_model.dart';
import '../../domain/student_class_model.dart';

final studentRepositoryProvider = Provider<StudentRepository>((ref) {
  return StudentRepository();
});

class StudentDashboardState {
  final bool isLoading;
  final List<StudentClassModel> todayClasses;
  final StudentStatsModel? stats;
  final String? errorMessage;
  final bool isScanning;
  final ScanResultModel? lastScanResult;

  const StudentDashboardState({
    this.isLoading = false,
    this.todayClasses = const [],
    this.stats,
    this.errorMessage,
    this.isScanning = false,
    this.lastScanResult,
  });

  StudentDashboardState copyWith({
    bool? isLoading,
    List<StudentClassModel>? todayClasses,
    StudentStatsModel? stats,
    String? errorMessage,
    bool? isScanning,
    ScanResultModel? lastScanResult,
  }) {
    return StudentDashboardState(
      isLoading: isLoading ?? this.isLoading,
      todayClasses: todayClasses ?? this.todayClasses,
      stats: stats ?? this.stats,
      errorMessage: errorMessage,
      isScanning: isScanning ?? this.isScanning,
      lastScanResult: lastScanResult,
    );
  }
}

class StudentDashboardNotifier extends StateNotifier<StudentDashboardState> {
  final StudentRepository _repository;

  StudentDashboardNotifier(this._repository) : super(const StudentDashboardState()) {
    loadDashboard();
  }

  Future<void> loadDashboard() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final classes = await _repository.getTodayClasses();
      final stats = await _repository.getStudentStats();
      state = state.copyWith(
        isLoading: false,
        todayClasses: classes,
        stats: stats,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  Future<ScanResultModel> submitScannedToken(String rawToken) async {
    state = state.copyWith(isScanning: true);
    final result = await _repository.submitQrToken(rawToken);
    state = state.copyWith(isScanning: false, lastScanResult: result);
    // Reload classes to reflect marked status immediately
    await loadDashboard();
    return result;
  }
}

final studentDashboardProvider =
    StateNotifierProvider<StudentDashboardNotifier, StudentDashboardState>((ref) {
  final repo = ref.watch(studentRepositoryProvider);
  return StudentDashboardNotifier(repo);
});
