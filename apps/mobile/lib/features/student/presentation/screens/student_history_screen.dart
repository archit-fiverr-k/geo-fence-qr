import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/components.dart';
import '../../domain/student_class_model.dart';
import '../providers/student_provider.dart';

/// Attendance record: overall figure, per-subject breakdown, and every held class.
class AttendanceTab extends ConsumerWidget {
  const AttendanceTab({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(attendanceSummaryProvider);
    ref.invalidate(attendanceHistoryProvider);
    await ref.read(studentDashboardProvider.notifier).loadDashboard();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(studentDashboardProvider).stats;
    final summary = ref.watch(attendanceSummaryProvider);
    final history = ref.watch(attendanceHistoryProvider);

    if (summary.hasError && history.hasError) {
      return ListView(children: [
        MessageView(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load your attendance',
          message: messageFrom(summary.error!),
          actionLabel: 'Try again',
          onAction: () => _refresh(ref),
        ),
      ]);
    }
    if (summary.isLoading && history.isLoading && !summary.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final subjects = summary.valueOrNull ?? const <SubjectSummary>[];
    final entries = history.valueOrNull ?? const <HistoryEntry>[];

    return RefreshIndicator(
      onRefresh: () => _refresh(ref),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 24),
        children: [
          if (stats != null) _Overall(stats: stats),
          if (subjects.isNotEmpty) ...[
            const SectionHeader('By subject'),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < subjects.length; i++) ...[
                    if (i > 0) const Divider(),
                    _SubjectRow(s: subjects[i]),
                  ],
                ],
              ),
            ),
          ],
          const SectionHeader('History'),
          if (entries.isEmpty)
            const MessageView(
              icon: Icons.event_available_outlined,
              title: 'No attendance yet',
              message: 'Classes appear here once your professor has taken attendance.',
              compact: true,
            )
          else
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < entries.length; i++) ...[
                    if (i > 0) const Divider(),
                    _HistoryRow(e: entries[i]),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Overall extends StatelessWidget {
  final StudentStatsModel stats;
  const _Overall({required this.stats});

  @override
  Widget build(BuildContext context) {
    final pct = stats.overallPercentage;
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Overall', style: AppText.label),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(pct == null ? '–' : '$pct%', style: AppText.figure),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  pct == null ? 'No classes held yet' : '${stats.attendedClasses} of ${stats.totalClasses} classes attended',
                  style: AppText.bodyMuted,
                ),
              ),
            ],
          ),
          if (pct != null) ...[
            const SizedBox(height: 12),
            _Bar(value: pct / 100),
          ],
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double value;
  const _Bar({required this.value});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: 6,
          backgroundColor: AppColors.sunken,
          color: AppColors.brand,
        ),
      );
}

class _SubjectRow extends StatelessWidget {
  final SubjectSummary s;
  const _SubjectRow({required this.s});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.courseName, style: AppText.body.copyWith(fontWeight: FontWeight.w500)),
                    Text('${s.courseCode} · ${s.attended} of ${s.total}', style: AppText.small),
                  ],
                ),
              ),
              Text(s.percentage == null ? '–' : '${s.percentage}%', style: AppText.mono.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600)),
            ],
          ),
          if (s.percentage != null) ...[
            const SizedBox(height: 8),
            _Bar(value: s.percentage! / 100),
          ],
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final HistoryEntry e;
  const _HistoryRow({required this.e});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Fmt.day(e.date), style: AppText.label.copyWith(color: AppColors.ink)),
                Text(Fmt.time(e.startTime), style: AppText.mono.copyWith(fontSize: 12, color: AppColors.inkFaint)),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.courseName, style: AppText.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                Text(e.courseCode, style: AppText.small),
              ],
            ),
          ),
          StatusTag(e.present ? 'Present' : 'Absent', tone: e.present ? Tone.present : Tone.absent),
        ],
      ),
    );
  }
}
