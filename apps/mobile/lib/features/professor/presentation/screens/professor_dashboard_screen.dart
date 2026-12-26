import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/components.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/account_sheet.dart';
import '../../domain/professor_lecture_model.dart';
import '../providers/professor_provider.dart';

class ProfessorDashboardScreen extends ConsumerWidget {
  const ProfessorDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(professorDashboardProvider);
    final user = ref.watch(authNotifierProvider).user;
    final notifier = ref.read(professorDashboardProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Classes'),
        actions: [
          IconButton(
            tooltip: 'Account',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => showAccountSheet(context, ref),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final created = await context.push<bool>('/professor/schedule');
          if (created == true) notifier.loadDashboard();
        },
        icon: const Icon(Icons.add),
        label: const Text('Schedule class'),
      ),
      body: RefreshIndicator(
        onRefresh: notifier.loadDashboard,
        child: _body(context, ref, state, user?.fullName, user?.departmentName),
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, ProfessorDashboardState state, String? name, String? dept) {
    if (!state.hasLoaded && state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!state.hasLoaded && state.errorMessage != null) {
      return ListView(children: [
        MessageView(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load your classes',
          message: state.errorMessage,
          actionLabel: 'Try again',
          onAction: () => ref.read(professorDashboardProvider.notifier).loadDashboard(),
        ),
      ]);
    }

    final today = DateTime.now();
    return ListView(
      padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 112),
      children: [
        if (name != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Text([name, if (dept != null) dept].join(' · '), style: AppText.bodyMuted),
          ),
        if (state.open.isNotEmpty) ...[
          const SectionHeader('Attendance in progress'),
          for (final l in state.open) _ClassCard(lecture: l),
        ],
        SectionHeader('Today · ${Fmt.longDay(Fmt.ymd(today))}'),
        if (state.today.isEmpty)
          const _InlineEmpty('No classes today. Use “Schedule class” to add one.')
        else
          for (final l in state.today) _ClassCard(lecture: l),
        if (state.upcoming.isNotEmpty) ...[
          const SectionHeader('Upcoming'),
          for (final l in state.upcoming) _ClassCard(lecture: l),
        ],
        if (state.recent.isNotEmpty) ...[
          const SectionHeader('Past 7 days'),
          for (final l in state.recent) _ClassCard(lecture: l),
        ],
      ],
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  final String text;
  const _InlineEmpty(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(text, style: AppText.bodyMuted),
    );
  }
}

class _ClassCard extends ConsumerWidget {
  final ProfessorLectureModel lecture;
  const _ClassCard({required this.lecture});

  (String, Tone) get _status {
    if (lecture.isOpen) return ('Attendance open', Tone.open);
    if (lecture.isCompleted) return ('Completed', Tone.neutral);
    if (lecture.isCancelled) return ('Cancelled', Tone.absent);
    if (lecture.isPast) return ('Not taken', Tone.neutral);
    return ('Scheduled', Tone.brand);
  }

  void _open(BuildContext context) {
    if (lecture.isOpen) {
      context.push('/professor/attendance/${lecture.lectureId}');
    } else if (lecture.isCompleted) {
      context.push('/professor/register/${lecture.lectureId}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (label, tone) = _status;
    final muted = lecture.isCancelled;
    final canCancel = lecture.isScheduled && !lecture.isPast;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: EdgeInsets.zero,
        borderColor: lecture.isOpen ? AppColors.open : null,
        onTap: (lecture.isOpen || lecture.isCompleted) ? () => _open(context) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 72,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!lecture.isToday)
                          Text(Fmt.day(lecture.classDate), style: AppText.small.copyWith(color: AppColors.inkMuted)),
                        Text(Fmt.time(lecture.startTime),
                            style: AppText.mono.copyWith(color: muted ? AppColors.inkFaint : AppColors.ink, fontWeight: FontWeight.w600)),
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
                            color: muted ? AppColors.inkFaint : AppColors.ink,
                            decoration: muted ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text('${lecture.courseCode} · ${lecture.audience}', style: AppText.label),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusTag(label, tone: tone),
                            if (lecture.classroom.isNotEmpty)
                              Text(lecture.classroom, style: AppText.small.copyWith(color: AppColors.inkMuted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (canCancel)
                    PopupMenuButton<String>(
                      tooltip: 'More',
                      icon: const Icon(Icons.more_vert, color: AppColors.inkMuted),
                      onSelected: (_) => _confirmCancel(context, ref),
                      itemBuilder: (_) => const [PopupMenuItem(value: 'cancel', child: Text('Cancel class'))],
                    )
                  else
                    const SizedBox(width: 12),
                ],
              ),
            ),
            if (lecture.isOpen || lecture.isCompleted || (lecture.isScheduled && lecture.isToday))
              _CardFooter(lecture: lecture, onOpen: () => _open(context)),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this class?'),
        content: Text(
          '${lecture.courseName}, ${Fmt.day(lecture.classDate)} at ${Fmt.time(lecture.startTime)}. '
          'Students in ${lecture.audience} will see it as cancelled.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep class')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.absent),
            child: const Text('Cancel class'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(professorDashboardProvider.notifier).cancelClass(lecture.lectureId);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messageFrom(e))));
      }
    }
  }
}

class _CardFooter extends StatelessWidget {
  final ProfessorLectureModel lecture;
  final VoidCallback onOpen;
  const _CardFooter({required this.lecture, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final Widget left;
    final Widget action;

    if (lecture.isScheduled) {
      left = Text('${lecture.eligibleCount} students', style: AppText.label);
      action = FilledButton(
        onPressed: () => _confirmStart(context),
        child: const Text('Start attendance'),
      );
    } else if (lecture.isOpen) {
      left = Text('${lecture.presentCount} of ${lecture.eligibleCount} marked', style: AppText.label);
      action = FilledButton(onPressed: onOpen, child: const Text('Show QR code'));
    } else {
      left = Text('${lecture.presentCount} of ${lecture.eligibleCount} present', style: AppText.label);
      action = TextButton(onPressed: onOpen, child: const Text('View register'));
    }

    return Container(
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      child: Row(children: [Expanded(child: left), action]),
    );
  }

  Future<void> _confirmStart(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start attendance?'),
        content: Text(
          'Start this from inside ${lecture.classroom.isEmpty ? 'the classroom' : lecture.classroom}. '
          'Your current location sets the area students must be in to mark attendance.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not yet')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Start')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      context.push('/professor/attendance/${lecture.lectureId}');
    }
  }
}
