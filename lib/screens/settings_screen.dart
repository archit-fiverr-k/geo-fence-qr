import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/app_constants.dart';

/// App settings screen
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _darkMode = false;
  bool _locationAlways = true;
  bool _locationWhileUsing = true;
  bool _attendanceNotif = true;
  bool _reminderNotif = true;
  bool _reportNotif = false;
  bool _biometric = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // ── App bar ──────────────────────────────────────────────────
            _SettingsAppBar(),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.pagePaddingH),
                children: [
                  const SizedBox(height: 8),

                  // ── Appearance ───────────────────────────────────────
                  _SectionHeader(title: 'Appearance'),
                  _SettingsCard(
                    children: [
                      _ToggleTile(
                        icon: Icons.dark_mode_outlined,
                        iconColor: const Color(0xFF7C4DFF),
                        iconBg: const Color(0xFFEDE7FF),
                        title: 'Dark Mode',
                        subtitle: 'Switch to dark theme',
                        value: _darkMode,
                        onChanged: (v) => setState(() => _darkMode = v),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // ── Location ─────────────────────────────────────────
                  _SectionHeader(title: 'Location & GPS'),
                  _SettingsCard(
                    children: [
                      _ToggleTile(
                        icon: Icons.location_on_rounded,
                        iconColor: AppColors.primary,
                        iconBg: AppColors.primaryContainer,
                        title: 'Always Allow Location',
                        subtitle: 'Required for background geofencing',
                        value: _locationAlways,
                        onChanged: (v) =>
                            setState(() => _locationAlways = v),
                      ),
                      const Divider(
                          height: 1, indent: 64, color: AppColors.divider),
                      _ToggleTile(
                        icon: Icons.gps_fixed_rounded,
                        iconColor: AppColors.success,
                        iconBg: AppColors.successLight,
                        title: 'High Accuracy GPS',
                        subtitle: 'Uses more battery for better accuracy',
                        value: _locationWhileUsing,
                        onChanged: (v) =>
                            setState(() => _locationWhileUsing = v),
                      ),
                      const Divider(
                          height: 1, indent: 64, color: AppColors.divider),
                      _NavigationTile(
                        icon: Icons.map_outlined,
                        iconColor: AppColors.warning,
                        iconBg: AppColors.warningLight,
                        title: 'Geofence Zones',
                        subtitle: 'View and manage campus zones',
                        onTap: () {},
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // ── Notifications ────────────────────────────────────
                  _SectionHeader(title: 'Notifications'),
                  _SettingsCard(
                    children: [
                      _ToggleTile(
                        icon: Icons.notifications_active_outlined,
                        iconColor: AppColors.primary,
                        iconBg: AppColors.primaryContainer,
                        title: 'Attendance Alerts',
                        subtitle: 'Notify when attendance is marked',
                        value: _attendanceNotif,
                        onChanged: (v) =>
                            setState(() => _attendanceNotif = v),
                      ),
                      const Divider(
                          height: 1, indent: 64, color: AppColors.divider),
                      _ToggleTile(
                        icon: Icons.alarm_outlined,
                        iconColor: AppColors.warning,
                        iconBg: AppColors.warningLight,
                        title: 'Class Reminders',
                        subtitle: '15 minutes before class starts',
                        value: _reminderNotif,
                        onChanged: (v) =>
                            setState(() => _reminderNotif = v),
                      ),
                      const Divider(
                          height: 1, indent: 64, color: AppColors.divider),
                      _ToggleTile(
                        icon: Icons.bar_chart_rounded,
                        iconColor: AppColors.success,
                        iconBg: AppColors.successLight,
                        title: 'Weekly Reports',
                        subtitle: 'Receive weekly attendance summary',
                        value: _reportNotif,
                        onChanged: (v) =>
                            setState(() => _reportNotif = v),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // ── Security ─────────────────────────────────────────
                  _SectionHeader(title: 'Security'),
                  _SettingsCard(
                    children: [
                      _ToggleTile(
                        icon: Icons.fingerprint_rounded,
                        iconColor: AppColors.primary,
                        iconBg: AppColors.primaryContainer,
                        title: 'Biometric Login',
                        subtitle: 'Use fingerprint or face ID',
                        value: _biometric,
                        onChanged: (v) => setState(() => _biometric = v),
                      ),
                      const Divider(
                          height: 1, indent: 64, color: AppColors.divider),
                      _NavigationTile(
                        icon: Icons.lock_outline_rounded,
                        iconColor: AppColors.error,
                        iconBg: AppColors.errorLight,
                        title: 'Change Password',
                        subtitle: 'Update your account password',
                        onTap: () {},
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // ── App info ─────────────────────────────────────────
                  _SectionHeader(title: 'App Information'),
                  _SettingsCard(
                    children: [
                      _InfoTile(
                        icon: Icons.info_outline_rounded,
                        iconColor: AppColors.primary,
                        iconBg: AppColors.primaryContainer,
                        title: 'App Version',
                        value: '1.0.0 (Build 100)',
                      ),
                      const Divider(
                          height: 1, indent: 64, color: AppColors.divider),
                      _InfoTile(
                        icon: Icons.school_rounded,
                        iconColor: AppColors.success,
                        iconBg: AppColors.successLight,
                        title: 'University',
                        value: 'State University of Technology',
                      ),
                      const Divider(
                          height: 1, indent: 64, color: AppColors.divider),
                      _NavigationTile(
                        icon: Icons.privacy_tip_outlined,
                        iconColor: AppColors.textSecondary,
                        iconBg: AppColors.border,
                        title: 'Privacy Policy',
                        subtitle: 'How we handle your data',
                        onTap: () {},
                      ),
                      const Divider(
                          height: 1, indent: 64, color: AppColors.divider),
                      _NavigationTile(
                        icon: Icons.description_outlined,
                        iconColor: AppColors.textSecondary,
                        iconBg: AppColors.border,
                        title: 'Terms of Service',
                        subtitle: 'Usage terms and conditions',
                        onTap: () {},
                      ),
                    ],
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsAppBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppConstants.pagePaddingH, 16, AppConstants.pagePaddingH, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(Icons.arrow_back_rounded,
                  color: AppColors.textPrimary, size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Text('Settings', style: AppTextStyles.headlineMedium),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: AppTextStyles.overline.copyWith(
          color: AppColors.textSecondary,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppConstants.radiusXL),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowCard,
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(children: children),
    )
        .animate()
        .fadeIn(duration: 400.ms)
        .slideY(begin: 0.05, end: 0);
  }
}

class _ToggleTile extends StatelessWidget {
  const _ToggleTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.titleSmall),
                Text(subtitle, style: AppTextStyles.caption),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            trackColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) return AppColors.primary;
              return AppColors.border;
            }),
          ),
        ],
      ),
    );
  }
}

class _NavigationTile extends StatelessWidget {
  const _NavigationTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppConstants.radiusXL),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.titleSmall),
                  Text(subtitle, style: AppTextStyles.caption),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textTertiary, size: 20),
          ],
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: AppTextStyles.titleSmall),
          ),
          Text(value, style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }
}
