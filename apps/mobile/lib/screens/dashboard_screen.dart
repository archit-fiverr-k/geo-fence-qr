import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/app_constants.dart';
import '../utils/app_routes.dart';
import '../models/dummy_data.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/status_badge.dart';

/// Main dashboard / home screen matching the reference design
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _navIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _navIndex,
        children: [
          _HomeTab(onNavTap: (i) => setState(() => _navIndex = i)),
          _PlaceholderTab(
              icon: Icons.check_circle_outline_rounded,
              label: 'Attendance',
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.history)),
          _PlaceholderTab(
              icon: Icons.calendar_today_rounded, label: 'Timetable'),
          _PlaceholderTab(icon: Icons.bar_chart_rounded, label: 'Reports'),
          _PlaceholderTab(
              icon: Icons.person_outline_rounded,
              label: 'Profile',
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.profile)),
        ],
      ),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _navIndex,
        onTap: (i) => setState(() => _navIndex = i),
      ),
    );
  }
}

// ── Home tab ─────────────────────────────────────────────────────────────────

class _HomeTab extends StatelessWidget {
  const _HomeTab({required this.onNavTap});

  final ValueChanged<int> onNavTap;

  @override
  Widget build(BuildContext context) {
    final student = DummyData.student;
    final gps = DummyData.gpsStatus;
    final overview = DummyData.todayOverview;

    return CustomScrollView(
      slivers: [
        // ── App bar ──────────────────────────────────────────────────────
        SliverToBoxAdapter(
          child: _DashboardAppBar(studentName: student['firstName'] as String),
        ),

        // ── GPS Status hero card ─────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppConstants.pagePaddingH, 0, AppConstants.pagePaddingH, 0),
            child: _GpsHeroCard(gps: gps),
          ),
        ),

        const SliverToBoxAdapter(child: SizedBox(height: 24)),

        // ── Today's overview ─────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.pagePaddingH),
            child: _TodayOverviewSection(overview: overview),
          ),
        ),

        const SliverToBoxAdapter(child: SizedBox(height: 24)),

        // ── Recent attendance ────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.pagePaddingH),
            child: _RecentAttendanceSection(),
          ),
        ),

        // ── Privacy notice ───────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppConstants.pagePaddingH, 16, AppConstants.pagePaddingH, 24),
            child: _PrivacyNoticeCard(),
          ),
        ),

        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }
}

// ── Dashboard app bar ─────────────────────────────────────────────────────────

class _DashboardAppBar extends StatelessWidget {
  const _DashboardAppBar({required this.studentName});

  final String studentName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 12,
        left: AppConstants.pagePaddingH,
        right: AppConstants.pagePaddingH,
        bottom: 20,
      ),
      decoration: const BoxDecoration(color: AppColors.background),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Menu + greeting
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Menu icon
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.shadowDark,
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.menu_rounded,
                      color: AppColors.textPrimary, size: 20),
                ),
                const SizedBox(height: 16),
                Text(
                  'Good Morning,',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                Row(
                  children: [
                    Text(
                      studentName,
                      style: AppTextStyles.displaySmall,
                    ),
                    const SizedBox(width: 6),
                    const Text('👋', style: TextStyle(fontSize: 22)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  "Let's keep your attendance perfect today!",
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),

          // University illustration placeholder + notification
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Notification bell
              Stack(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.shadowDark,
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.notifications_outlined,
                        color: AppColors.textPrimary, size: 20),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.error,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // University building illustration placeholder
              Container(
                width: 110,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.account_balance_rounded,
                      size: 48,
                      color: AppColors.primary,
                    ),
                    Positioned(
                      bottom: 6,
                      child: Text(
                        'Campus',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms);
  }
}

// ── GPS hero card ─────────────────────────────────────────────────────────────

class _GpsHeroCard extends StatelessWidget {
  const _GpsHeroCard({required this.gps});

  final Map<String, dynamic> gps;

  @override
  Widget build(BuildContext context) {
    final isInRange = gps['isInRange'] as bool;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppColors.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppConstants.radiusXXL),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.35),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Status row
          Row(
            children: [
              // GPS icon with pulse
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                  )
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .scale(
                        begin: const Offset(1, 1),
                        end: const Offset(1.15, 1.15),
                        duration: 1500.ms,
                        curve: Curves.easeInOut,
                      ),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  // Green check
                  if (isInRange)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check,
                            color: Colors.white, size: 11),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ATTENDANCE STATUS',
                      style: AppTextStyles.overline.copyWith(
                        color: Colors.white.withOpacity(0.7),
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          isInRange ? 'You are in range' : 'Out of range',
                          style: AppTextStyles.headlineSmall.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (isInRange)
                          const Icon(Icons.check_circle_rounded,
                              color: AppColors.success, size: 18),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isInRange
                          ? 'You can mark your attendance\nwithin the campus.'
                          : 'Move closer to campus to mark attendance.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: Colors.white.withOpacity(0.8),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Mark attendance button
          GestureDetector(
            onTap: () =>
                Navigator.pushNamed(context, AppRoutes.liveVerification),
            child: Container(
              width: double.infinity,
              height: 50,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  'MARK ATTENDANCE',
                  style: AppTextStyles.buttonText.copyWith(
                    color: AppColors.primary,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Footer info
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.shield_outlined,
                  color: Colors.white70, size: 14),
              const SizedBox(width: 4),
              Text(
                'Protected by Geo Fencing',
                style: AppTextStyles.caption.copyWith(color: Colors.white70),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 1,
                height: 12,
                color: Colors.white30,
              ),
              Text(
                'Accuracy: ',
                style: AppTextStyles.caption.copyWith(color: Colors.white70),
              ),
              Text(
                gps['accuracy'] as String,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(delay: 200.ms, duration: 500.ms)
        .slideY(begin: 0.1, end: 0);
  }
}

// ── Today's overview ──────────────────────────────────────────────────────────

class _TodayOverviewSection extends StatelessWidget {
  const _TodayOverviewSection({required this.overview});

  final Map<String, dynamic> overview;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text("Today's Overview", style: AppTextStyles.headlineSmall),
            TextButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.chevron_right_rounded,
                  size: 18, color: AppColors.primary),
              label: Text('View Timetable',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  )),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _OverviewCard(
                icon: Icons.calendar_today_rounded,
                iconBg: AppColors.primaryContainer,
                iconColor: AppColors.primary,
                value: '${overview['classesToday']}',
                label: 'Classes Today',
                subtitle: 'Upcoming: ${overview['upcomingClasses']}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _OverviewCard(
                icon: Icons.check_circle_outline_rounded,
                iconBg: AppColors.successLight,
                iconColor: AppColors.success,
                value: '${overview['attendanceThisMonth']}%',
                label: 'Attendance',
                subtitle: 'This Month',
                valueColor: AppColors.success,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _OverviewCard(
                icon: Icons.trending_up_rounded,
                iconBg: const Color(0xFFEDE7FF),
                iconColor: const Color(0xFF7C4DFF),
                value: '${overview['overallSemester']}%',
                label: 'Overall',
                subtitle: 'This Semester',
                valueColor: const Color(0xFF7C4DFF),
              ),
            ),
          ],
        ),
      ],
    ).animate().fadeIn(delay: 300.ms, duration: 500.ms);
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.value,
    required this.label,
    required this.subtitle,
    this.valueColor,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String value;
  final String label;
  final String subtitle;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppConstants.radiusLG),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowCard,
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
          const SizedBox(height: 10),
          Text(
            value,
            style: AppTextStyles.headlineMedium.copyWith(
              color: valueColor ?? AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: AppTextStyles.caption),
          Text(
            subtitle,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Recent attendance ─────────────────────────────────────────────────────────

class _RecentAttendanceSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Recent Attendance', style: AppTextStyles.headlineSmall),
            TextButton.icon(
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.history),
              icon: const Icon(Icons.chevron_right_rounded,
                  size: 18, color: AppColors.primary),
              label: Text('View All',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  )),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppConstants.radiusXL),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowCard,
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: List.generate(
              DummyData.recentAttendance.length,
              (i) {
                final item = DummyData.recentAttendance[i];
                final isLast = i == DummyData.recentAttendance.length - 1;
                return _AttendanceListItem(
                  item: item,
                  showDivider: !isLast,
                );
              },
            ),
          ),
        ),
      ],
    ).animate().fadeIn(delay: 400.ms, duration: 500.ms);
  }
}

class _AttendanceListItem extends StatelessWidget {
  const _AttendanceListItem({
    required this.item,
    required this.showDivider,
  });

  final Map<String, dynamic> item;
  final bool showDivider;

  IconData _subjectIcon(String icon) {
    switch (icon) {
      case 'database':
        return Icons.storage_rounded;
      case 'math':
        return Icons.functions_rounded;
      case 'computer':
        return Icons.computer_rounded;
      default:
        return Icons.menu_book_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              // Subject icon
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _subjectIcon(item['icon'] as String),
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),

              // Subject info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['subject'] as String,
                      style: AppTextStyles.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item['code']} • ${item['time']}',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),

              // Status + time
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusBadge(status: item['status'] as String),
                  const SizedBox(height: 4),
                  Text(
                    item['markedAt'] as String,
                    style: AppTextStyles.caption,
                  ),
                ],
              ),

              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.textTertiary, size: 18),
            ],
          ),
        ),
        if (showDivider)
          const Divider(
            height: 1,
            indent: 70,
            endIndent: 16,
            color: AppColors.divider,
          ),
      ],
    );
  }
}

// ── Privacy notice ────────────────────────────────────────────────────────────

class _PrivacyNoticeCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer.withOpacity(0.5),
        borderRadius: BorderRadius.circular(AppConstants.radiusLG),
        border: Border.all(color: AppColors.primaryContainer),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.shield_rounded,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your privacy is our priority',
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Location is used only to mark attendance within campus boundaries and is never shared.',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary.withOpacity(0.7),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded,
              color: AppColors.primary, size: 18),
        ],
      ),
    ).animate().fadeIn(delay: 500.ms, duration: 500.ms);
  }
}

// ── Placeholder tab ───────────────────────────────────────────────────────────

class _PlaceholderTab extends StatelessWidget {
  const _PlaceholderTab({
    required this.icon,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: AppColors.textTertiary),
          const SizedBox(height: 12),
          Text(label, style: AppTextStyles.headlineSmall),
          const SizedBox(height: 8),
          if (onTap != null)
            TextButton(
              onPressed: onTap,
              child: Text('Open $label Screen'),
            ),
        ],
      ),
    );
  }
}
