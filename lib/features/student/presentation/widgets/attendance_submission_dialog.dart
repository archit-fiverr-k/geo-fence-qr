import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/location_service.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../widgets/custom_button.dart';
import '../../domain/student_class_model.dart';
import '../providers/student_provider.dart';

class AttendanceSubmissionDialog extends ConsumerStatefulWidget {
  final StudentClassModel classItem;

  const AttendanceSubmissionDialog({super.key, required this.classItem});

  static Future<void> show(BuildContext context, StudentClassModel classItem) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AttendanceSubmissionDialog(classItem: classItem),
    );
  }

  @override
  ConsumerState<AttendanceSubmissionDialog> createState() =>
      _AttendanceSubmissionDialogState();
}

class _AttendanceSubmissionDialogState
    extends ConsumerState<AttendanceSubmissionDialog> {
  bool _isLoading = false;
  String? _errorMessage;
  Map<String, dynamic>? _submissionResult;

  @override
  void initState() {
    super.initState();
    _fetchAndSubmit();
  }

  Future<void> _fetchAndSubmit() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Fetch real device GPS coordinates
      final position = await LocationService.instance.getCurrentLocation();

      // 2. Submit to backend API
      final repo = ref.read(studentRepositoryProvider);
      final result = await repo.submitAttendance(
        lectureId: widget.classItem.lectureId,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
      );

      // 3. Refresh dashboard
      ref.read(studentDashboardProvider.notifier).loadDashboard();

      setState(() {
        _isLoading = false;
        _submissionResult = result;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          if (_isLoading) ...[
            const SizedBox(height: 24),
            const CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 20),
            Text('Acquiring GPS Signal...', style: AppTextStyles.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Verifying location against ${widget.classItem.geofence?.name ?? "Campus"} geofence...',
              style: AppTextStyles.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
          ] else if (_errorMessage != null) ...[
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                color: AppColors.errorLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.location_off_rounded, color: AppColors.error, size: 32),
            ),
            const SizedBox(height: 16),
            Text('Submission Failed', style: AppTextStyles.headlineSmall),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Try Again',
              onPressed: _fetchAndSubmit,
              icon: Icons.refresh_rounded,
            ),
          ] else if (_submissionResult != null) ...[
            // Section 19: Student Confirmation Layout
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                color: AppColors.successLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_rounded, color: AppColors.success, size: 36),
            ),
            const SizedBox(height: 16),
            Text('Attendance Submitted', style: AppTextStyles.displaySmall),
            const SizedBox(height: 6),
            Text(
              '✓ Your location has been verified.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 20),

            // Metrics Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _MetricRow(
                    label: 'Distance from permitted area:',
                    value: '${_submissionResult!['distance'] ?? 0} meters',
                  ),
                  const Divider(height: 16, color: AppColors.divider),
                  _MetricRow(
                    label: 'GPS accuracy:',
                    value: '${_submissionResult!['accuracy'] ?? 0} meters',
                  ),
                  const Divider(height: 16, color: AppColors.divider),
                  const _MetricRow(
                    label: 'Status:',
                    value: 'Waiting for Professor Approval',
                    valueColor: AppColors.warning,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Done',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _MetricRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodySmall),
        Text(
          value,
          style: AppTextStyles.labelMedium.copyWith(
            color: valueColor ?? AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
