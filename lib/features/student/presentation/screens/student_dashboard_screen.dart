import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/components.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/screens/profile_tab.dart';
import '../../domain/student_class_model.dart';
import '../providers/student_provider.dart';
import 'student_history_screen.dart';

/// Student home: upcoming classes and attendance record.
class StudentDashboardScreen extends ConsumerStatefulWidget {
  final int initialTab;
  const StudentDashboardScreen({super.key, this.initialTab = 0});

  @override
  ConsumerState<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends ConsumerState<StudentDashboardScreen> {
  late int _tab = widget.initialTab;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    // Keeps "starts in 25 min" and "Now" labels current.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(const ['Classes', 'Attendance', 'Profile'][_tab])),
      body: IndexedStack(
        index: _tab,
        children: [
          _ClassesTab(onShowAttendance: () => setState(() => _tab = 1)),
          const AttendanceTab(),
          const ProfileTab(),
        ],
      ),
      bottomNavigationBar: AppBottomBar(
        selectedIndex: _tab,
        onSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note), label: 'Classes'),
          NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: 'Attendance'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _ClassesTab extends ConsumerWidget {
  final VoidCallback onShowAttendance;
  const _ClassesTab({required this.onShowAttendance});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(studentDashboardProvider);
    final user = ref.watch(authNotifierProvider).user;
    final notifier = ref.read(studentDashboardProvider.notifier);

    if (!state.hasLoaded && state.isLoading) return const ListSkeleton();
    if (!state.hasLoaded && state.errorMessage != null) {
      return ListView(children: [
        MessageView(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load your classes',
          message: state.errorMessage,
          actionLabel: 'Try again',
          onAction: notifier.loadDashboard,
        ),
      ]);
    }

    // Group the rest of the week by day.
    final byDay = <String, List<StudentClassModel>>{};
    for (final c in state.later) {
      byDay.putIfAbsent(c.classDate, () => []).add(c);
    }

    return RefreshIndicator(
      onRefresh: notifier.loadDashboard,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 24),
        children: [
          if (user != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Text(
                [user.fullName, if (user.batch != null) user.batch!].join(' · '),
                style: AppText.bodyMuted,
              ),
            ),
          for (final c in state.openNow) ...[
            const SizedBox(height: 12),
            _OpenNowCard(lecture: c),
          ],
          if (state.stats != null) ...[
            const SizedBox(height: 12),
            _AttendanceLine(stats: state.stats!, onTap: onShowAttendance),
          ],
          SectionHeader(Fmt.dayHeading(Fmt.ymd(DateTime.now()))),
          if (state.today.isEmpty)
            InlineNote(state.openNow.isEmpty ? 'No classes scheduled for today.' : 'No other classes today.')
          else
            _ClassList(classes: state.today, nextId: _nextToday(state.today)),
          for (final entry in byDay.entries) ...[
            SectionHeader(Fmt.dayHeading(entry.key)),
            _ClassList(classes: entry.value),
          ],
          if (byDay.isEmpty && state.classes.isNotEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 20, 4, 0),
              child: Text('Nothing else scheduled for the next 7 days.', style: AppText.bodyMuted),
            ),
        ],
      ),
    );
  }

  /// The first of today's classes that hasn't started yet.
  static String? _nextToday(List<StudentClassModel> today) {
    for (final c in today) {
      if (c.isCancelled || c.isCompleted || c.isPresent) continue;
      if (Fmt.startsIn(c.classDate, c.startTime) != null) return c.lectureId;
    }
    return null;
  }
}

/// Attendance is open right now for a class the student hasn't marked.
class _OpenNowCard extends ConsumerWidget {
  final StudentClassModel lecture;
  const _OpenNowCard({required this.lecture});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Panel(
      borderColor: AppColors.open,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(alignment: Alignment.centerLeft, child: StatusTag('Attendance open', tone: Tone.open)),
          const SizedBox(height: 10),
          Text(lecture.courseName, style: AppText.title),
          const SizedBox(height: 2),
          Text(
            [Fmt.range(lecture.startTime, lecture.endTime), if (lecture.classroom.isNotEmpty) lecture.classroom].join(' · '),
            style: AppText.bodyMuted,
          ),
          Text(lecture.professorName, style: AppText.bodyMuted),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () async {
              await context.push('/student/scan');
              ref.read(studentDashboardProvider.notifier).loadDashboard();
            },
            icon: const Icon(Icons.qr_code_scanner, size: 20),
            label: const Text('Scan code'),
          ),
        ],
      ),
    );
  }
}

class _AttendanceLine extends StatelessWidget {
  final StudentStatsModel stats;
  final VoidCallback onTap;
  const _AttendanceLine({required this.stats, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pct = stats.overallPercentage;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your attendance', style: AppText.label),
                const SizedBox(height: 2),
                Text(
                  pct == null
                      ? 'No classes held yet'
                      : '$pct%  ·  ${stats.attendedClasses} of ${stats.totalClasses} classes',
                  style: AppText.heading.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, size: 20, color: AppColors.inkFaint),
        ],
      ),
    );
  }
}

class _ClassList extends StatelessWidget {
  final List<StudentClassModel> classes;
  final String? nextId;
  const _ClassList({required this.classes, this.nextId});

  @override
  Widget build(BuildContext context) {
    return ListPanel(
      children: [for (final c in classes) _ClassRow(lecture: c, isNext: c.lectureId == nextId)],
    );
  }
}

class _ClassRow extends StatelessWidget {
  final StudentClassModel lecture;
  final bool isNext;
  const _ClassRow({required this.lecture, this.isNext = false});

  (String, Tone)? get _status {
    if (lecture.isCancelled) return ('Cancelled', Tone.absent);
    if (lecture.isPresent) return ('Present', Tone.present);
    if (lecture.isOpen) return ('Attendance open', Tone.open);
    if (lecture.isCompleted) return ('Absent', Tone.absent);
    if (lecture.isToday && Fmt.isHappening(lecture.classDate, lecture.startTime, lecture.endTime)) {
      return ('Now · attendance not open yet', Tone.neutral);
    }
    if (isNext) {
      final when = Fmt.startsIn(lecture.classDate, lecture.startTime);
      if (when != null) return ('Next · starts $when', Tone.brand);
    }
    return null; // scheduled: the time says enough
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final cancelled = lecture.isCancelled;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Fmt.time(lecture.startTime),
                    style: AppText.mono.copyWith(color: cancelled ? AppColors.inkFaint : AppColors.ink, fontWeight: FontWeight.w600)),
                Text(Fmt.time(lecture.endTime), style: AppText.mono.copyWith(fontSize: 13, color: AppColors.inkFaint)),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lecture.courseName,
                  style: AppText.heading.copyWith(
                    color: cancelled ? AppColors.inkFaint : AppColors.ink,
                    decoration: cancelled ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [lecture.professorName, if (lecture.classroom.isNotEmpty) lecture.classroom].join(' · '),
                  style: AppText.label,
                ),
                if (status != null) ...[
                  const SizedBox(height: 8),
                  StatusTag(status.$1, tone: status.$2),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
