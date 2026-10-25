import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/permission_helper.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../utils/app_constants.dart';
import '../../../../widgets/status_badge.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/student_class_model.dart';
import '../providers/student_provider.dart';

class StudentDashboardScreen extends ConsumerStatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  ConsumerState<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends ConsumerState<StudentDashboardScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Proactively check and prompt for needed permissions (Camera, Location, Notifications)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PermissionHelper.requestAllCorePermissions(context);
    });

    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      ref.read(studentDashboardProvider.notifier).loadDashboard();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final dashboardState = ref.watch(studentDashboardProvider);
    final studentName = authState.user?.fullName ?? 'Student';
    final rollNumber = authState.user?.rollNumber ?? 'CS2026';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Student Portal', style: AppTextStyles.titleMedium),
            Text(
              'Hi, $studentName 👋',
              style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: IconButton(
              icon: const Icon(Icons.history_rounded, size: 20),
              tooltip: 'Attendance History',
              onPressed: () => context.push('/student/history'),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: IconButton(
              icon: const Icon(Icons.logout_rounded, size: 20),
              tooltip: 'Logout',
              onPressed: () => ref.read(authNotifierProvider.notifier).logout(),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.read(studentDashboardProvider.notifier).loadDashboard(),
        child: dashboardState.isLoading && dashboardState.todayClasses.isEmpty
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : ListView(
                padding: const EdgeInsets.all(AppConstants.pagePaddingH),
                children: [
                  // ── Hero Attendance Analytics Card ──
                  if (dashboardState.stats != null) ...[
                    _OverallAttendanceCard(
                      stats: dashboardState.stats!,
                      rollNumber: rollNumber,
                    ),
                    const SizedBox(height: 24),
                  ],

                  // ── Today's Scheduled Lectures ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Today's Classes", style: AppTextStyles.displaySmall),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${dashboardState.todayClasses.length} Enrolled',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  if (dashboardState.todayClasses.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(36),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.border),
                        boxShadow: const [AppColors.softShadow],
                      ),
                      child: Center(
                        child: Column(
                          children: [
                            const Icon(Icons.calendar_month_outlined, size: 48, color: AppColors.textTertiary),
                            const SizedBox(height: 16),
                            Text('No enrolled classes today', style: AppTextStyles.headlineSmall),
                            const SizedBox(height: 8),
                            Text(
                              'When your professor starts attendance, this screen will update in real-time.',
                              style: AppTextStyles.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...dashboardState.todayClasses.map((item) => _ClassCard(classItem: item)),
                ],
              ),
      ),
    );
  }
}

class _OverallAttendanceCard extends StatelessWidget {
  final StudentStatsModel stats;
  final String rollNumber;

  const _OverallAttendanceCard({
    required this.stats,
    required this.rollNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppColors.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [AppColors.floatingShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'ROLL: $rollNumber',
                  style: AppTextStyles.overline.copyWith(
                    color: Colors.white,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.insights_rounded, color: Colors.white, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${stats.overallPercentage}%',
                style: AppTextStyles.displayLarge.copyWith(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Overall Attendance',
                    style: AppTextStyles.titleMedium.copyWith(color: Colors.white.withValues(alpha: 0.9)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (stats.overallPercentage / 100.0).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${stats.attendedClasses} of ${stats.totalClasses} lectures attended this semester',
            style: AppTextStyles.caption.copyWith(color: Colors.white.withValues(alpha: 0.85)),
          ),
        ],
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  final StudentClassModel classItem;

  const _ClassCard({required this.classItem});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: classItem.isAttendanceOpen ? AppColors.success : AppColors.border,
          width: classItem.isAttendanceOpen ? 2 : 1,
        ),
        boxShadow: const [AppColors.softShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  classItem.courseName,
                  style: AppTextStyles.headlineMedium,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  classItem.courseCode,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.schedule_rounded, size: 16, color: AppColors.textTertiary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${classItem.startTime} - ${classItem.endTime} • Room ${classItem.classroom}',
                  style: AppTextStyles.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.person_outline_rounded, size: 16, color: AppColors.textTertiary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Prof. ${classItem.professorName}',
                  style: AppTextStyles.caption,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Divider(height: 24, color: AppColors.divider),

          if (classItem.hasSubmitted) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.successContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_rounded, color: AppColors.success, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Attendance Marked',
                          style: AppTextStyles.titleSmall.copyWith(
                            color: AppColors.successDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'You are recorded as PRESENT for this lecture',
                          style: AppTextStyles.caption.copyWith(color: AppColors.successDark),
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(status: classItem.attendance!.status),
                ],
              ),
            ),
          ] else if (classItem.isAttendanceOpen) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.successContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Attendance is OPEN NOW',
                          style: AppTextStyles.titleSmall.copyWith(
                            color: AppColors.successDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Scan the rotating QR code on professor\'s screen',
                          style: AppTextStyles.caption.copyWith(color: AppColors.successDark),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final granted = await PermissionHelper.requestCameraPermission(context);
                  if (granted && context.mounted) {
                    context.push('/student/scan');
                  }
                },
                icon: const Icon(Icons.camera_alt_rounded, size: 20),
                label: const Text('SCAN QR CODE', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
              ),
            ),
          ] else ...[
            Row(
              children: [
                Icon(
                  classItem.isLocked ? Icons.lock_clock_rounded : Icons.lock_rounded,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    classItem.isLocked
                        ? 'Waiting for professor to open attendance session'
                        : 'Attendance window has closed',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: classItem.isLocked ? AppColors.textSecondary : AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
