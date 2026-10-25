import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:percent_indicator/percent_indicator.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/app_constants.dart';
import '../utils/app_routes.dart';
import '../widgets/loading_widgets.dart';
import '../widgets/glass_card.dart';

/// Live GPS verification screen with 20-second countdown
class LiveVerificationScreen extends StatefulWidget {
  const LiveVerificationScreen({super.key});

  @override
  State<LiveVerificationScreen> createState() => _LiveVerificationScreenState();
}

class _LiveVerificationScreenState extends State<LiveVerificationScreen>
    with TickerProviderStateMixin {
  static const int _totalSeconds = 20;
  int _remaining = _totalSeconds;
  Timer? _timer;
  late final AnimationController _pulseCtrl;
  _VerificationStep _step = _VerificationStep.scanning;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _startVerification();
  }

  void _startVerification() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        _remaining--;
        if (_remaining <= 14 && _step == _VerificationStep.scanning) {
          _step = _VerificationStep.locating;
        }
        if (_remaining <= 8 && _step == _VerificationStep.locating) {
          _step = _VerificationStep.verifying;
        }
        if (_remaining <= 0) {
          t.cancel();
          _navigateToSuccess();
        }
      });
    });
  }

  void _navigateToSuccess() {
    Navigator.pushReplacementNamed(context, AppRoutes.success);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  double get _progress => (_totalSeconds - _remaining) / _totalSeconds;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: AppColors.heroGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // ── App bar ──────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.pagePaddingH, vertical: 12),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: Colors.white.withOpacity(0.25)),
                        ),
                        child: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white, size: 20),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      'Live Verification',
                      style: AppTextStyles.headlineMedium.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppConstants.pagePaddingH),
                  child: Column(
                    children: [
                      const SizedBox(height: 24),

                      // ── GPS scanning animation ───────────────────────────
                      _ScanningSection(
                        pulseCtrl: _pulseCtrl,
                        remaining: _remaining,
                        progress: _progress,
                        step: _step,
                      ),

                      const SizedBox(height: 32),

                      // ── Status steps ─────────────────────────────────────
                      _VerificationStepsCard(currentStep: _step),

                      const SizedBox(height: 20),

                      // ── GPS info card ────────────────────────────────────
                      _GpsInfoCard(),

                      const SizedBox(height: 20),

                      // ── Cancel button ────────────────────────────────────
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                                color: Colors.white.withOpacity(0.4),
                                width: 1.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            'Cancel Verification',
                            style: AppTextStyles.buttonText.copyWith(
                              color: Colors.white.withOpacity(0.8),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Scanning section ──────────────────────────────────────────────────────────

class _ScanningSection extends StatelessWidget {
  const _ScanningSection({
    required this.pulseCtrl,
    required this.remaining,
    required this.progress,
    required this.step,
  });

  final AnimationController pulseCtrl;
  final int remaining;
  final double progress;
  final _VerificationStep step;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Circular progress with GPS scanner
        Stack(
          alignment: Alignment.center,
          children: [
            // Outer scanning rings
            GpsScanningWidget(
              size: 220,
              color: Colors.white.withOpacity(0.4),
            ),

            // Circular progress indicator
            CircularPercentIndicator(
              radius: 80,
              lineWidth: 8,
              percent: progress.clamp(0.0, 1.0),
              backgroundColor: Colors.white.withOpacity(0.2),
              progressColor: Colors.white,
              circularStrokeCap: CircularStrokeCap.round,
              center: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$remaining',
                    style: AppTextStyles.displayLarge.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 40,
                    ),
                  ),
                  Text(
                    'seconds',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Colors.white.withOpacity(0.8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        Text(
          _stepTitle(step),
          style: AppTextStyles.headlineMedium.copyWith(color: Colors.white),
          textAlign: TextAlign.center,
        )
            .animate(key: ValueKey(step))
            .fadeIn(duration: 400.ms)
            .slideY(begin: 0.2, end: 0),

        const SizedBox(height: 8),

        Text(
          _stepSubtitle(step),
          style: AppTextStyles.bodyMedium.copyWith(
            color: Colors.white.withOpacity(0.75),
          ),
          textAlign: TextAlign.center,
        )
            .animate(key: ValueKey('sub_$step'))
            .fadeIn(duration: 400.ms),
      ],
    );
  }

  String _stepTitle(_VerificationStep s) {
    switch (s) {
      case _VerificationStep.scanning:
        return 'Scanning GPS Signal...';
      case _VerificationStep.locating:
        return 'Locating Position...';
      case _VerificationStep.verifying:
        return 'Verifying Location...';
    }
  }

  String _stepSubtitle(_VerificationStep s) {
    switch (s) {
      case _VerificationStep.scanning:
        return 'Please stay still while we detect\nyour GPS coordinates';
      case _VerificationStep.locating:
        return 'Pinpointing your exact location\nwithin campus boundaries';
      case _VerificationStep.verifying:
        return 'Confirming you are within the\nauthorized geofence zone';
    }
  }
}

// ── Verification steps card ───────────────────────────────────────────────────

class _VerificationStepsCard extends StatelessWidget {
  const _VerificationStepsCard({required this.currentStep});

  final _VerificationStep currentStep;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      opacity: 0.12,
      borderOpacity: 0.2,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Verification Steps',
            style: AppTextStyles.titleMedium.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 16),
          _StepRow(
            icon: Icons.gps_fixed_rounded,
            label: 'GPS Signal Acquired',
            isDone: currentStep.index >= 0,
            isActive: currentStep == _VerificationStep.scanning,
          ),
          const SizedBox(height: 12),
          _StepRow(
            icon: Icons.my_location_rounded,
            label: 'Location Detected',
            isDone: currentStep.index >= 1,
            isActive: currentStep == _VerificationStep.locating,
          ),
          const SizedBox(height: 12),
          _StepRow(
            icon: Icons.verified_rounded,
            label: 'Geofence Verified',
            isDone: currentStep.index >= 2,
            isActive: currentStep == _VerificationStep.verifying,
          ),
          const SizedBox(height: 12),
          _StepRow(
            icon: Icons.check_circle_rounded,
            label: 'Attendance Marked',
            isDone: false,
            isActive: false,
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.icon,
    required this.label,
    required this.isDone,
    required this.isActive,
  });

  final IconData icon;
  final String label;
  final bool isDone;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = isDone
        ? AppColors.success
        : isActive
            ? Colors.white
            : Colors.white.withOpacity(0.4);

    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isDone
                ? AppColors.success.withOpacity(0.2)
                : isActive
                    ? Colors.white.withOpacity(0.15)
                    : Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            isDone ? Icons.check_rounded : icon,
            color: color,
            size: 16,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: AppTextStyles.bodyMedium.copyWith(color: color),
        ),
        const Spacer(),
        if (isActive)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white.withOpacity(0.8),
            ),
          ),
        if (isDone)
          Icon(Icons.check_circle_rounded,
              color: AppColors.success, size: 16),
      ],
    );
  }
}

// ── GPS info card ─────────────────────────────────────────────────────────────

class _GpsInfoCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      opacity: 0.12,
      borderOpacity: 0.2,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: _InfoItem(
              icon: Icons.location_on_rounded,
              label: 'Location',
              value: 'Block A, Room 301',
            ),
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.white.withOpacity(0.2),
          ),
          Expanded(
            child: _InfoItem(
              icon: Icons.gps_fixed_rounded,
              label: 'Accuracy',
              value: '±4.2 meters',
            ),
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.white.withOpacity(0.2),
          ),
          Expanded(
            child: _InfoItem(
              icon: Icons.signal_cellular_alt_rounded,
              label: 'Signal',
              value: '95%',
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.white.withOpacity(0.7), size: 18),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyles.titleSmall.copyWith(color: Colors.white),
          textAlign: TextAlign.center,
        ),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: Colors.white.withOpacity(0.6),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

enum _VerificationStep { scanning, locating, verifying }
