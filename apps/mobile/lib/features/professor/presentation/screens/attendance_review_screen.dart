import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../../../core/services/location_service.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/app_theme.dart';
import '../../../../theme/components.dart';
import '../../domain/attendance_session_model.dart';
import '../providers/professor_provider.dart';

/// Live attendance: one QR code on screen, valid for a single scan.
/// After each scan the student's details appear and a new code is shown.
class AttendanceReviewScreen extends ConsumerStatefulWidget {
  final String lectureId;
  const AttendanceReviewScreen({super.key, required this.lectureId});

  @override
  ConsumerState<AttendanceReviewScreen> createState() => _AttendanceReviewScreenState();
}

class _AttendanceReviewScreenState extends ConsumerState<AttendanceReviewScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable().catchError((_) {});
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  Future<void> _confirmEnd(LiveAttendanceState s) async {
    final absent = (s.eligibleCount - s.presentCount).clamp(0, 1 << 30);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End attendance?'),
        content: Text(
          '${s.presentCount} of ${s.eligibleCount} students are marked present. '
          '${absent == 0 ? 'Everyone has been marked.' : 'The other $absent will be recorded as absent.'} '
          'The QR code stops working immediately.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep open')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.absent),
            child: const Text('End attendance'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await ref.read(liveAttendanceProvider(widget.lectureId).notifier).endAttendance();
    if (done) ref.read(professorDashboardProvider.notifier).loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveAttendanceProvider(widget.lectureId));
    final notifier = ref.read(liveAttendanceProvider(widget.lectureId).notifier);

    ref.listen(liveAttendanceProvider(widget.lectureId).select((v) => v.lastMarked?.attendanceId), (prev, next) {
      if (prev != null && next != null && prev != next) HapticFeedback.lightImpact();
    });

    final title = s.info?.courseName ?? 'Attendance';
    final subtitle = s.info == null ? null : [s.info!.audience, if (s.info!.classroom.isNotEmpty) s.info!.classroom].join(' · ');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, overflow: TextOverflow.ellipsis, style: AppText.heading),
            if (subtitle != null) Text(subtitle, style: AppText.small.copyWith(color: AppColors.inkMuted)),
          ],
        ),
        actions: [
          if (s.session != null && !s.isEnded)
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (_) => notifier.rotateQrToken(),
              itemBuilder: (_) => const [PopupMenuItem(value: 'rotate', child: Text('Show a new code'))],
            ),
        ],
      ),
      bottomNavigationBar: (s.session != null && !s.isEnded)
          ? SafeArea(
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
                padding: const EdgeInsets.fromLTRB(kGutter, 10, kGutter, 10),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.absent,
                    side: const BorderSide(color: AppColors.absent),
                  ),
                  onPressed: s.isEnding ? null : () => _confirmEnd(s),
                  child: Text(s.isEnding ? 'Ending…' : 'End attendance'),
                ),
              ),
            )
          : null,
      body: _body(s, notifier),
    );
  }

  Widget _body(LiveAttendanceState s, LiveAttendanceNotifier notifier) {
    if (s.session == null && s.isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Getting your location and opening attendance…', style: AppText.bodyMuted, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    if (s.session == null) {
      final isLocation = (s.errorMessage ?? '').toLowerCase().contains('location');
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MessageView(
                icon: isLocation ? Icons.location_off_outlined : Icons.error_outline,
                title: 'Attendance could not start',
                message: s.errorMessage,
                actionLabel: 'Try again',
                onAction: notifier.initSession,
              ),
              if (isLocation)
                TextButton(onPressed: LocationService.instance.openSettings, child: const Text('Open location settings')),
            ],
          ),
        ),
      );
    }
    if (s.isEnded) return _EndedView(state: s, lectureId: widget.lectureId);

    return ListView(
      padding: const EdgeInsets.fromLTRB(kGutter, 4, kGutter, 24),
      children: [
        _CountBar(present: s.presentCount, eligible: s.eligibleCount, reconnecting: s.isReconnecting),
        const SizedBox(height: 12),
        _QrPanel(token: s.token, reconnecting: s.isReconnecting),
        const SizedBox(height: 12),
        _JustMarked(student: s.lastMarked),
        SectionHeader('Marked present (${s.presentCount})'),
        if (s.presentStudents.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Text('Students appear here as they scan.', style: AppText.bodyMuted),
          )
        else
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < s.presentStudents.length; i++) ...[
                  if (i > 0) const Divider(indent: 56),
                  _AttendeeRow(student: s.presentStudents[i], number: s.presentStudents.length - i),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _CountBar extends StatelessWidget {
  final int present;
  final int eligible;
  final bool reconnecting;
  const _CountBar({required this.present, required this.eligible, required this.reconnecting});

  @override
  Widget build(BuildContext context) {
    final fraction = eligible == 0 ? 0.0 : (present / eligible).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$present', style: AppText.figure),
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 4),
                child: Text('of $eligible marked present', style: AppText.bodyMuted),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: reconnecting
                    ? const StatusTag('Reconnecting', tone: Tone.open, icon: Icons.sync)
                    : const StatusTag('Live', tone: Tone.present),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 6,
              backgroundColor: AppColors.sunken,
              color: AppColors.present,
            ),
          ),
        ],
      ),
    );
  }
}

class _QrPanel extends StatelessWidget {
  final LiveQrToken? token;
  final bool reconnecting;
  const _QrPanel({required this.token, required this.reconnecting});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final size = (width - 2 * kGutter - 48).clamp(200.0, 360.0);
    final t = token;
    final remainingMs = t == null ? 0 : t.expiresAt.difference(DateTime.now()).inMilliseconds.clamp(0, t.ttlSeconds * 1000);
    final secs = (remainingMs / 1000).ceil();

    return Panel(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        children: [
          SizedBox(
            width: size,
            height: size,
            child: t == null
                ? const Center(child: CircularProgressIndicator())
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: QrImageView(
                      key: ValueKey(t.sequenceNumber),
                      data: t.qrData,
                      version: QrVersions.auto,
                      size: size,
                      padding: EdgeInsets.zero,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                      eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.ink),
                      dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: AppColors.ink),
                    ),
                  ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'One scan per code. A new code appears after each student.',
                  style: AppText.small.copyWith(color: AppColors.inkMuted),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                t == null ? '' : 'Code ${t.sequenceNumber} · ${secs}s',
                style: AppText.mono.copyWith(fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: t == null ? 0 : remainingMs / (t.ttlSeconds * 1000),
              minHeight: 3,
              backgroundColor: AppColors.sunken,
              color: secs <= 5 ? AppColors.open : AppColors.brand,
            ),
          ),
        ],
      ),
    );
  }
}

/// The student who scanned most recently, large enough to read from a step away.
class _JustMarked extends StatelessWidget {
  final PresentStudentModel? student;
  const _JustMarked({required this.student});

  @override
  Widget build(BuildContext context) {
    final s = student;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(anim),
          child: child,
        ),
      ),
      child: s == null
          ? Container(
              key: const ValueKey('none'),
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radius),
                border: Border.all(color: AppColors.line),
              ),
              child: const Text('Waiting for the first scan.', style: AppText.bodyMuted),
            )
          : Container(
              key: ValueKey(s.attendanceId),
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.presentTint,
                borderRadius: BorderRadius.circular(AppTheme.radius),
                border: Border.all(color: AppColors.present.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Initials(s.fullName, size: 52, tone: Tone.present),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Marked present · ${Fmt.clock(s.markedAt)}',
                            style: AppText.small.copyWith(color: AppColors.present, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(s.fullName, style: AppText.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Text(
                          [s.rollNumber, if (s.batch.isNotEmpty) s.batch].join(' · '),
                          style: AppText.mono.copyWith(color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _AttendeeRow extends StatelessWidget {
  final PresentStudentModel student;
  final int number;
  const _AttendeeRow({required this.student, required this.number});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text('$number', style: AppText.mono.copyWith(fontSize: 13, color: AppColors.inkFaint)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(student.fullName, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(student.rollNumber, style: AppText.mono.copyWith(fontSize: 13)),
              ],
            ),
          ),
          Text(Fmt.clock(student.markedAt), style: AppText.mono.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

class _EndedView extends StatelessWidget {
  final LiveAttendanceState state;
  final String lectureId;
  const _EndedView({required this.state, required this.lectureId});

  @override
  Widget build(BuildContext context) {
    final absent = (state.eligibleCount - state.presentCount).clamp(0, 1 << 30);
    return ListView(
      padding: const EdgeInsets.all(kGutter),
      children: [
        Panel(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const StatusTag('Attendance closed', tone: Tone.neutral, icon: Icons.lock_outline),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _Figure(label: 'Present', value: state.presentCount, color: AppColors.present)),
                  Expanded(child: _Figure(label: 'Absent', value: absent, color: AppColors.absent)),
                  Expanded(child: _Figure(label: 'In class list', value: state.eligibleCount, color: AppColors.ink)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => context.pushReplacement('/professor/register/$lectureId'),
          child: const Text('View register'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => context.pop(), child: const Text('Back to classes')),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _Figure({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$value', style: AppText.figure.copyWith(color: color)),
        const SizedBox(height: 2),
        Text(label, style: AppText.label),
      ],
    );
  }
}
