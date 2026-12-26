import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/components.dart';
import '../../domain/user_model.dart';
import '../providers/auth_provider.dart';

/// Who is signed in, with the sign-out action.
Future<void> showAccountSheet(BuildContext context, WidgetRef ref) {
  final user = ref.read(authNotifierProvider).user;
  if (user == null) return Future.value();

  final isStudent = user.role == UserRole.student;
  final rows = <(String, String?)>[
    (isStudent ? 'Roll number' : 'Employee ID', isStudent ? user.rollNumber : user.employeeId),
    if (isStudent) ('Batch', user.batch),
    ('Department', user.departmentName),
    ('Email', user.email.isEmpty ? null : user.email),
  ].where((r) => r.$2 != null && r.$2!.isNotEmpty).toList();

  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Initials(user.fullName, size: 48, tone: Tone.brand),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.fullName, style: AppText.title),
                      Text(isStudent ? 'Student' : 'Faculty', style: AppText.bodyMuted),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 110, child: Text(r.$1, style: AppText.label)),
                    Expanded(child: Text(r.$2!, style: AppText.body)),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.absent),
              icon: const Icon(Icons.logout, size: 20),
              label: const Text('Sign out'),
              onPressed: () {
                Navigator.pop(ctx);
                ref.read(authNotifierProvider.notifier).logout();
              },
            ),
          ],
        ),
      ),
    ),
  );
}
