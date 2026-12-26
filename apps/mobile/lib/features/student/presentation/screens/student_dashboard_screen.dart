import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/components.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/account_sheet.dart';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tab == 0 ? 'Classes' : 'Attendance'),
        actions: [
          IconButton(
            tooltip: 'Account',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => showAccountSheet(context, ref),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _ClassesTab(onShowAttendance: () => setState(() => _tab = 1)),
          const AttendanceTab(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note), label: 'Classes'),
            NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: 'Attendance'),
          ],
        ),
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

    if (!state.hasLoaded && state.isLoading) return const Center(child: CircularProgressIndicator());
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
          SectionHeader('Today · ${Fmt.longDay(Fmt.ymd(DateTime.now()))}'),
          if (state.today.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
              child: Text(
                state.openNow.isEmpty ? 'No classes scheduled for today.' : 'No other classes today.',
                style: AppText.bodyMuted,
              ),
            )
          else
            _ClassList(classes: state.today),
          for (final entry in byDay.entries) ...[
            SectionHeader(Fmt.day(entry.key) == 'Tomorrow' ? 'Tomorrow · ${Fmt.longDay(entry.key)}' : Fmt.longDay(entry.key)),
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
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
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
          const Icon(Icons.chevron_right, color: AppColors.inkFaint),
        ],
      ),
    );
  }
}

class _ClassList extends StatelessWidget {
  final List<StudentClassModel> classes;
  const _ClassList({required this.classes});

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < classes.length; i++) ...[
            if (i > 0) const Divider(),
            _ClassRow(lecture: classes[i]),
          ],
        ],
      ),
    );
  }
}

class _ClassRow extends StatelessWidget {
  final StudentClassModel lecture;
  const _ClassRow({required this.lecture});

  (String, Tone)? get _status {
    if (lecture.isCancelled) return ('Cancelled', Tone.absent);
    if (lecture.isPresent) return ('Present', Tone.present);
    if (lecture.isOpen) return ('Attendance open', Tone.open);
    if (lecture.isCompleted) return ('Absent', Tone.absent);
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
