import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/app_constants.dart';

/// Attendance status badge (present / absent / late / upcoming)
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final config = _statusConfig(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: config['bg'] as Color,
        borderRadius: BorderRadius.circular(AppConstants.radiusCircle),
      ),
      child: Text(
        config['label'] as String,
        style: AppTextStyles.labelSmall.copyWith(
          color: config['text'] as Color,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }

  Map<String, dynamic> _statusConfig(String s) {
    switch (s.toLowerCase()) {
      case 'present':
        return {
          'label': 'Present',
          'bg': AppColors.successLight,
          'text': AppColors.success,
        };
      case 'absent':
        return {
          'label': 'Absent',
          'bg': AppColors.errorLight,
          'text': AppColors.error,
        };
      case 'late':
        return {
          'label': 'Late',
          'bg': AppColors.warningLight,
          'text': AppColors.warning,
        };
      case 'upcoming':
        return {
          'label': 'Upcoming',
          'bg': AppColors.primaryContainer,
          'text': AppColors.primary,
        };
      default:
        return {
          'label': s,
          'bg': AppColors.border,
          'text': AppColors.textSecondary,
        };
    }
  }
}

/// GPS accuracy badge
class AccuracyBadge extends StatelessWidget {
  const AccuracyBadge({super.key, required this.accuracy});

  final String accuracy;

  @override
  Widget build(BuildContext context) {
    final isHigh = accuracy.toLowerCase() == 'high';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: isHigh ? AppColors.success : AppColors.warning,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          accuracy,
          style: AppTextStyles.labelSmall.copyWith(
            color: isHigh ? AppColors.success : AppColors.warning,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
