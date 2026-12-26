import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/app_theme.dart';
import '../../../../theme/components.dart';
import '../../../permissions/permission_list.dart';
import '../../domain/user_model.dart';
import '../providers/auth_provider.dart';

/// Who is signed in, the app's permissions, and sign-out. A tab on both home screens.
class ProfileTab extends ConsumerStatefulWidget {
  const ProfileTab({super.key});

  @override
  ConsumerState<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<ProfileTab> with WidgetsBindingObserver, PermissionStates<ProfileTab> {
  Future<void> _confirmSignOut() async {
    final ok = await confirmAction(
      context,
      title: 'Sign out?',
      message: 'You’ll need your email or ID and password to sign in again.',
      cancelLabel: 'Stay signed in',
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (ok) ref.read(authNotifierProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).user;
    if (user == null) return const SizedBox.shrink();

    final isStudent = user.role == UserRole.student;
    final details = <(String, String?)>[
      (isStudent ? 'Roll number' : 'Employee ID', isStudent ? user.rollNumber : user.employeeId),
      if (isStudent) ('Class', user.batch),
      ('Department', user.departmentName),
      ('Email', user.email.isEmpty ? null : user.email),
    ].where((r) => r.$2 != null && r.$2!.isNotEmpty).toList();

    return RefreshIndicator(
      onRefresh: refreshPermissions,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 24),
        children: [
          Row(
            children: [
              Initials(user.fullName, size: 64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.fullName, style: AppText.pageTitle),
                    const SizedBox(height: 2),
                    Text(isStudent ? 'Student' : 'Faculty', style: AppText.bodyMuted),
                  ],
                ),
              ),
            ],
          ),
          const SectionHeader('Details'),
          ListPanel(
            children: [
              for (final d in details)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 112, child: Text(d.$1, style: AppText.label)),
                      Expanded(child: Text(d.$2!, style: AppText.body)),
                    ],
                  ),
                ),
            ],
          ),
          SectionHeader(
            'Permissions',
            trailing: allGranted ? null : Text('Needed for attendance', style: AppText.small.copyWith(color: AppColors.open)),
          ),
          PermissionList(states: states, onAllow: allowOne, locationServiceOn: locationServiceOn),
          const SizedBox(height: 28),
          OutlinedButton.icon(
            style: AppTheme.destructive,
            icon: const Icon(Icons.logout, size: 20),
            label: const Text('Sign out'),
            onPressed: _confirmSignOut,
          ),
          const SizedBox(height: 12),
          const Text(
            'Forgot your password or details wrong? The department office can update them.',
            style: AppText.small,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
