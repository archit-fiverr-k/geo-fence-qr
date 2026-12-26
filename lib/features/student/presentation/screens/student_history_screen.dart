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
      return const ListSkeleton(sections: 2, rows: 4);
    }

    final subjects = summary.valueOrNull ?? const <SubjectSummary>[];
    final entries = history.valueOrNull ?? const <HistoryEntry>[];

    // History arrives newest first; keep that order within each month.
    final byMonth = <String, List<HistoryEntry>>{};
    for (final e in entries) {
      byMonth.putIfAbsent(Fmt.month(e.date), () => []).add(e);
    }

    return RefreshIndicator(
      onRefresh: () => _refresh(ref),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 24),
        children: [
          if (stats != null) _Overall(stats: stats),
          if (subjects.isNotEmpty) ...[
            const SectionHeader('By subject'),
            ListPanel(children: [for (final s in subjects) _SubjectRow(s: s)]),
          ],
          if (entries.isEmpty) ...[
            const SectionHeader('History'),
            const MessageView(
              icon: Icons.event_available_outlined,
              title: 'No attendance yet',
              message: 'Classes appear here once your professor has taken attendance.',
              compact: true,
            ),
          ] else
            for (final m in byMonth.entries) ...[
              SectionHeader(
                m.key,
                trailing: Text(
                  '${m.value.where((e) => e.present).length} of ${m.value.length} present',
                  style: AppText.small,
                ),
              ),
              ListPanel(children: [for (final e in m.value) _HistoryRow(e: e)]),
            ],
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
      padding: const EdgeInsets.all(16),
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
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    pct == null ? 'No classes held yet' : '${stats.attendedClasses} of ${stats.totalClasses} classes attended',
                    style: AppText.bodyMuted,
                  ),
                ),
              ),
            ],
          ),
          if (pct != null) ...[
            const SizedBox(height: 12),
            AppProgress(pct / 100),
          ],
        ],
      ),
    );
  }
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
                    Text(s.courseName, style: AppText.heading),
                    Text('${s.courseCode} · ${s.attended} of ${s.total}', style: AppText.small),
                  ],
                ),
              ),
              Text(s.percentage == null ? '–' : '${s.percentage}%', style: AppText.mono.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600)),
            ],
          ),
          if (s.percentage != null) ...[
            const SizedBox(height: 8),
            AppProgress(s.percentage! / 100),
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
            width: 92,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Fmt.day(e.date), style: AppText.label.copyWith(color: AppColors.ink)),
                Text(Fmt.time(e.startTime), style: AppText.mono.copyWith(fontSize: 13)),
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
