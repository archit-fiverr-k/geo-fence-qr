import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../utils/app_constants.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/professor_lecture_model.dart';
import '../providers/professor_provider.dart';

class ProfessorDashboardScreen extends ConsumerWidget {
  const ProfessorDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    final dashboardState = ref.watch(professorDashboardProvider);
    final profName = authState.user?.fullName ?? 'Professor';
    final empId = authState.user?.employeeId ?? 'EMP001';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Faculty Portal', style: AppTextStyles.titleMedium),
            Text(
              'Welcome, $profName 👋',
              style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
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
        onRefresh: () => ref.read(professorDashboardProvider.notifier).loadDashboard(),
        child: dashboardState.isLoading && dashboardState.todayClasses.isEmpty
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : ListView(
                padding: const EdgeInsets.all(AppConstants.pagePaddingH),
                children: [
                  // ── Faculty Profile Summary Card ──
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: AppColors.heroGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [AppColors.floatingShadow],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                          ),
                          child: const Icon(Icons.account_balance_rounded, color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'FACULTY ID: $empId',
                                style: AppTextStyles.overline.copyWith(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                profName,
                                style: AppTextStyles.headlineMedium.copyWith(color: Colors.white),
                              ),
                              Text(
                                'Department of Computer Science',
                                style: AppTextStyles.caption.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── Today's Classes Header ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Today's Lectures", style: AppTextStyles.displaySmall),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${dashboardState.todayClasses.length} Scheduled',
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
                            const Icon(Icons.school_outlined, size: 48, color: AppColors.textTertiary),
                            const SizedBox(height: 16),
                            Text('No classes scheduled for today', style: AppTextStyles.headlineSmall),
                            const SizedBox(height: 8),
                            Text(
                              'Assigned university courses will appear here automatically.',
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

class _ClassCard extends StatelessWidget {
  final ProfessorLectureModel classItem;

  const _ClassCard({required this.classItem});

  @override
  Widget build(BuildContext context) {
    final isActive = classItem.attendanceState == 'ACTIVE';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isActive ? AppColors.success : AppColors.border,
          width: isActive ? 2 : 1,
        ),
        boxShadow: const [AppColors.softShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Course Name & Code Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  classItem.courseName,
                  style: AppTextStyles.headlineMedium,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
          const SizedBox(height: 8),

          // Section & Room Row
          Row(
            children: [
              const Icon(Icons.meeting_room_outlined, size: 16, color: AppColors.textTertiary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${classItem.sectionName} • ${classItem.classroom}',
                  style: AppTextStyles.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Schedule & Active Status Row (using Wrap to prevent overflow on narrow screens)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.access_time_rounded, size: 16, color: AppColors.textTertiary),
                  const SizedBox(width: 6),
                  Text(
                    '${classItem.startTime} - ${classItem.endTime}',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              if (isActive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.successContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'LIVE',
                        style: AppTextStyles.overline.copyWith(
                          color: AppColors.successDark,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const Divider(height: 24, color: AppColors.divider),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                context.push('/professor/attendance/${classItem.lectureId}');
              },
              icon: Icon(
                isActive ? Icons.fullscreen_rounded : Icons.qr_code_scanner_rounded,
                size: 20,
              ),
              label: Text(
                isActive ? 'OPEN ATTENDANCE SCREEN' : 'START ATTENDANCE',
                style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: isActive ? AppColors.success : AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
