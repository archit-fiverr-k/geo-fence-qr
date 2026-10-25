import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../utils/app_constants.dart';
import '../../domain/attendance_session_model.dart';
import '../providers/professor_provider.dart';

class AttendanceReviewScreen extends ConsumerStatefulWidget {
  final String lectureId;

  const AttendanceReviewScreen({super.key, required this.lectureId});

  @override
  ConsumerState<AttendanceReviewScreen> createState() => _AttendanceReviewScreenState();
}

class _AttendanceReviewScreenState extends ConsumerState<AttendanceReviewScreen> {
  Timer? _countdownTimer;
  int _secondsRemaining = 15;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final state = ref.read(liveAttendanceProvider(widget.lectureId));
      if (state.expiresAt != null) {
        final diff = state.expiresAt!.difference(DateTime.now()).inSeconds;
        setState(() {
          _secondsRemaining = diff > 0 ? diff : 0;
        });
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final liveState = ref.watch(liveAttendanceProvider(widget.lectureId));
    final liveNotifier = ref.read(liveAttendanceProvider(widget.lectureId).notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Live Attendance Hub'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: liveState.isLoading && liveState.session == null
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppColors.primary),
                  SizedBox(height: 16),
                  Text('Initializing secure attendance session...'),
                ],
              ),
            )
          : liveState.errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 48),
                        const SizedBox(height: 16),
                        Text('Session Error', style: AppTextStyles.headlineMedium),
                        const SizedBox(height: 8),
                        Text(liveState.errorMessage!, textAlign: TextAlign.center),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: () => liveNotifier.initSession(),
                          child: const Text('Retry Session'),
                        ),
                      ],
                    ),
                  ),
                )
              : liveState.isEnded
                  ? _buildSessionEndedView(context, liveState)
                  : _buildActiveSessionView(context, liveState, liveNotifier),
    );
  }

  Widget _buildActiveSessionView(
    BuildContext context,
    LiveAttendanceState liveState,
    LiveAttendanceNotifier liveNotifier,
  ) {
    final qrData = liveState.currentQrToken != null
        ? 'attendance://scan?token=${liveState.currentQrToken}'
        : null;

    final timerFraction = (_secondsRemaining / 15.0).clamp(0.0, 1.0);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.pagePaddingH),
      child: Column(
        children: [
          // ── Realtime Status Bar ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: const [AppColors.softShadow],
            ),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.success,
                    boxShadow: [
                      BoxShadow(color: Color(0x6610B981), blurRadius: 6, spreadRadius: 2),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'BROADCASTING ACTIVE',
                  style: AppTextStyles.overline.copyWith(
                    color: AppColors.successDark,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'TOKEN #${liveState.sequenceNumber.toString().padLeft(3, '0')}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Dynamic QR Presentation Card ──
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [AppColors.cardShadow],
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Text('Dynamic Attendance QR', style: AppTextStyles.headlineLarge),
                const SizedBox(height: 4),
                Text(
                  'Each code is single-use and valid for a short window',
                  style: AppTextStyles.bodySmall,
                ),
                const SizedBox(height: 24),

                // QR Box with corner glow
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.primaryLight, width: 2.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1A4F46E5),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: qrData != null
                        ? QrImageView(
                            key: ValueKey(liveState.currentQrToken),
                            data: qrData,
                            version: QrVersions.auto,
                            size: 230.0,
                            backgroundColor: Colors.white,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: AppColors.primaryDark,
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: AppColors.textPrimary,
                            ),
                          )
                        : const SizedBox(
                            width: 230,
                            height: 230,
                            child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                          ),
                  ),
                ),
                const SizedBox(height: 20),

                // Linear TTL Progress Bar
                Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Auto-Rotation Window', style: AppTextStyles.caption),
                        Text(
                          '${_secondsRemaining}s remaining',
                          style: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w700,
                            color: _secondsRemaining < 5 ? AppColors.error : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: timerFraction,
                        minHeight: 6,
                        backgroundColor: AppColors.surfaceSecondary,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _secondsRemaining < 5 ? AppColors.error : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Students Present Counter Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: AppColors.primaryGradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [AppColors.floatingShadow],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.people_alt_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        'Students Present: ${liveState.presentCount}',
                        style: AppTextStyles.headlineSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Live Attendees Card ──
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border),
              boxShadow: const [AppColors.softShadow],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Verified Attendees', style: AppTextStyles.headlineMedium),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.successContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${liveState.presentCount} Confirmed',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.successDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppColors.divider),
                if (liveState.presentStudents.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.qr_code_scanner_rounded, size: 40, color: AppColors.textTertiary),
                          const SizedBox(height: 10),
                          Text(
                            'Waiting for students to scan...',
                            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textTertiary),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: liveState.presentStudents.length,
                    separatorBuilder: (_, __) => const Divider(height: 14, color: AppColors.divider),
                    itemBuilder: (context, index) {
                      final s = liveState.presentStudents[index];
                      final timeStr =
                          '${s.markedAt.hour.toString().padLeft(2, '0')}:${s.markedAt.minute.toString().padLeft(2, '0')}';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.successContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check_rounded, color: AppColors.successDark, size: 22),
                        ),
                        title: Text(s.fullName, style: AppTextStyles.titleMedium),
                        subtitle: Text('Roll No: ${s.rollNumber} • Scanned at $timeStr', style: AppTextStyles.caption),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.successContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'PRESENT',
                            style: AppTextStyles.overline.copyWith(
                              color: AppColors.successDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── END ATTENDANCE ACTION ──
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    title: Text('End Attendance Session?', style: AppTextStyles.headlineLarge),
                    content: const Text(
                      'Terminating this session will immediately invalidate active QR tokens and lock attendance for this lecture.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('End Session', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await liveNotifier.endAttendance();
                }
              },
              icon: const Icon(Icons.stop_circle_rounded, size: 22),
              label: const Text('END ATTENDANCE', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSessionEndedView(BuildContext context, LiveAttendanceState liveState) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: AppColors.successContainer,
                shape: BoxShape.circle,
                boxShadow: [AppColors.glowSuccess],
              ),
              child: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 54),
            ),
            const SizedBox(height: 24),
            Text('Session Completed', style: AppTextStyles.displaySmall),
            const SizedBox(height: 8),
            Text(
              '${liveState.presentCount} students successfully marked attendance.',
              style: AppTextStyles.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => context.pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('Back to Dashboard', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}
