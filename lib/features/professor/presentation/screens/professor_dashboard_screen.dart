import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/components.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/screens/profile_tab.dart';
import '../../domain/professor_lecture_model.dart';
import '../providers/professor_provider.dart';

class ProfessorDashboardScreen extends ConsumerStatefulWidget {
  const ProfessorDashboardScreen({super.key});

  @override
  ConsumerState<ProfessorDashboardScreen> createState() => _ProfessorDashboardScreenState();
}

class _ProfessorDashboardScreenState extends ConsumerState<ProfessorDashboardScreen> {
  Timer? _clock;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // Keeps "starts in 25 min" current.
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
    final state = ref.watch(professorDashboardProvider);
    final user = ref.watch(authNotifierProvider).user;
    final notifier = ref.read(professorDashboardProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(_tab == 0 ? 'Classes' : 'Profile')),
      floatingActionButton: _tab != 0
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                final created = await context.push<bool>('/professor/schedule');
                if (created == true) notifier.loadDashboard();
              },
              icon: const Icon(Icons.add),
              label: const Text('Schedule class'),
            ),
      body: IndexedStack(
        index: _tab,
        children: [
          RefreshIndicator(
            onRefresh: notifier.loadDashboard,
            child: _body(context, ref, state, user?.fullName, user?.departmentName),
          ),
          const ProfileTab(),
        ],
      ),
      bottomNavigationBar: AppBottomBar(
        selectedIndex: _tab,
        onSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note), label: 'Classes'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, ProfessorDashboardState state, String? name, String? dept) {
    if (!state.hasLoaded && state.isLoading) {
      return const ListSkeleton(leadingSummary: false);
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
      padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 96),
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
        SectionHeader(Fmt.dayHeading(Fmt.ymd(today))),
        if (state.today.isEmpty)
          const InlineNote('No classes today. Use “Schedule class” to add one.')
        else
          for (final l in state.today) _ClassCard(lecture: l, isNext: l.lectureId == _nextToday(state.today)),
        ..._byDay(state.upcoming),
        if (state.recent.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 28, 4, 0),
            child: Text('Past 7 days', style: AppText.title),
          ),
          ..._byDay(state.recent),
        ],
      ],
    );
  }

  /// One section per day, so each card doesn't repeat its date.
  List<Widget> _byDay(List<ProfessorLectureModel> lectures) {
    final groups = <String, List<ProfessorLectureModel>>{};
    for (final l in lectures) {
      groups.putIfAbsent(l.classDate, () => []).add(l);
    }
    return [
      for (final g in groups.entries) ...[
        SectionHeader(Fmt.dayHeading(g.key)),
        for (final l in g.value) _ClassCard(lecture: l),
      ],
    ];
  }

  static String? _nextToday(List<ProfessorLectureModel> today) {
    for (final l in today) {
      if (l.isScheduled && Fmt.startsIn(l.classDate, l.startTime) != null) return l.lectureId;
    }
    return null;
  }
}

class _ClassCard extends ConsumerWidget {
  final ProfessorLectureModel lecture;
  final bool isNext;
  const _ClassCard({required this.lecture, this.isNext = false});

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
      padding: const EdgeInsets.only(bottom: 8),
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
                              Text(lecture.classroom, style: AppText.small),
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
              _CardFooter(lecture: lecture, isNext: isNext, onOpen: () => _open(context)),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: 'Cancel this class?',
      message: '${lecture.courseName}, ${Fmt.day(lecture.classDate)} at ${Fmt.time(lecture.startTime)}. '
          'Students in ${lecture.audience} will see it as cancelled.',
      cancelLabel: 'Keep class',
      confirmLabel: 'Cancel class',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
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
  final bool isNext;
  final VoidCallback onOpen;
  const _CardFooter({required this.lecture, required this.onOpen, this.isNext = false});

  @override
  Widget build(BuildContext context) {
    final Widget left;
    final Widget action;

    if (lecture.isScheduled) {
      final students = lecture.eligibleCount == 1 ? '1 student' : '${lecture.eligibleCount} students';
      final when = isNext ? Fmt.startsIn(lecture.classDate, lecture.startTime) : null;
      final now = Fmt.isHappening(lecture.classDate, lecture.startTime, lecture.endTime);
      left = Text(
        [if (now) 'In progress' else if (when != null) 'Starts $when', students].join(' · '),
        style: AppText.label.copyWith(color: now ? AppColors.open : null),
      );
      // Only the class that is on now or up next gets the primary button.
      const label = Text('Start attendance');
      action = now || isNext
          ? FilledButton(onPressed: () => _confirmStart(context), child: label)
          : OutlinedButton(onPressed: () => _confirmStart(context), child: label);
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
      // Large system text leaves no room beside the button, so it gets its own line.
      child: MediaQuery.textScalerOf(context).scale(16) > 21
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [left, const SizedBox(height: 8), action],
            )
          : Row(children: [Expanded(child: left), const SizedBox(width: 8), action]),
    );
  }

  Future<void> _confirmStart(BuildContext context) async {
    final ok = await confirmAction(
      context,
      title: 'Start attendance?',
      message: 'Start this from inside ${lecture.classroom.isEmpty ? 'the classroom' : lecture.classroom}. '
          'Your current location sets the area students must be in to mark attendance.',
      cancelLabel: 'Not yet',
      confirmLabel: 'Start',
    );
    if (ok && context.mounted) {
      context.push('/professor/attendance/${lecture.lectureId}');
    }
  }
}
