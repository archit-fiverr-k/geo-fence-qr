import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../../core/services/location_service.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/app_theme.dart';
import '../../../../theme/components.dart';
import '../../domain/scan_result_model.dart';
import '../providers/student_provider.dart';

const _qrPrefix = 'attendance://scan?token=';

class QrScannerScreen extends ConsumerStatefulWidget {
  const QrScannerScreen({super.key});

  @override
  ConsumerState<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends ConsumerState<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 150,
  );
  final _random = Random();

  StreamSubscription<Position>? _positionSub;
  Position? _position;
  String? _locationError;

  /// Set once the server says this class checks location. Laptop classes never do.
  bool _needsLocation = false;

  bool _busy = false;
  bool _finished = false;
  bool _torchOn = false;
  String? _lastTried;
  ScanResultModel? _result;
  String _status = 'Point your camera at the QR code on the professor\'s screen.';
  _StatusTone _tone = _StatusTone.info;

  @override
  void initState() {
    super.initState();
    _startLocation();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _startLocation() async {
    setState(() => _locationError = null);
    try {
      await LocationService.instance.ensurePermission();
      _positionSub?.cancel();
      _positionSub = LocationService.instance.watchPosition().listen(
        (p) {
          if (mounted) setState(() => _position = p);
        },
        onError: (Object e) {
          if (mounted) setState(() => _locationError = e.toString());
        },
      );
      final first = await LocationService.instance.getCurrentLocation();
      if (mounted) setState(() => _position ??= first);
    } catch (e) {
      if (mounted) setState(() => _locationError = e.toString().replaceAll('Exception: ', ''));
    }
  }

  void _setStatus(String text, _StatusTone tone) {
    if (!mounted) return;
    setState(() {
      _status = text;
      _tone = tone;
    });
  }

  Future<void> _onCode(String raw) async {
    if (_busy || _finished) return;
    final code = raw.trim();

    if (!code.startsWith(_qrPrefix)) {
      _setStatus('That is not an attendance QR code.', _StatusTone.warning);
      return;
    }
    if (code == _lastTried) return; // same code we already tried; wait for the next one

    final position = _position;
    if (position == null && _needsLocation) {
      _setStatus(_locationError ?? 'Getting your location… hold on a moment.', _StatusTone.warning);
      return;
    }

    _busy = true;
    _lastTried = code;
    _setStatus('Checking…', _StatusTone.info);

    final result = await ref.read(studentDashboardProvider.notifier).submitScannedToken(code, position);
    if (!mounted) return;

    if (result.success) {
      _finished = true;
      HapticFeedback.heavyImpact();
      await _controller.stop();
      setState(() => _result = result);
      return;
    }

    if (result.errorCode == 'LOCATION_REQUIRED' && position == null) {
      _needsLocation = true;
      _lastTried = null; // the code was not used up, so try it again once we have a location
      _setStatus(_locationError ?? 'Getting your location… hold on a moment.', _StatusTone.warning);
      _busy = false;
      return;
    }

    if (result.isRetryable) {
      HapticFeedback.selectionClick();
      if (result.isAlreadyUsed || result.isExpired) {
        _setStatus('Someone scanned that code first. Hold steady for the next one…', _StatusTone.info);
        // Small random pause spreads out retries when the whole class is scanning.
        await Future<void>.delayed(Duration(milliseconds: 150 + _random.nextInt(450)));
      } else {
        _lastTried = null; // network / weak GPS: allow retrying the same code
        _setStatus(result.message ?? 'Retrying…', _StatusTone.warning);
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      _busy = false;
      return;
    }

    if (result.errorCode == 'SCAN_RATE_LIMIT_EXCEEDED') {
      _setStatus(result.message ?? 'Too many attempts. Waiting a few seconds…', _StatusTone.warning);
      await Future<void>.delayed(const Duration(seconds: 5));
      _lastTried = null;
      _busy = false;
      return;
    }

    // Final outcome (already marked, not enrolled, outside classroom, closed…)
    _finished = true;
    HapticFeedback.vibrate();
    await _controller.stop();
    if (mounted) setState(() => _result = result);
  }

  void _resumeScanning() {
    setState(() {
      _finished = false;
      _busy = false;
      _lastTried = null;
      _result = null;
      _status = 'Point your camera at the QR code on the professor\'s screen.';
      _tone = _StatusTone.info;
    });
    _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Scan attendance code', style: AppText.title.copyWith(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: _torchOn ? 'Turn off flashlight' : 'Turn on flashlight',
            icon: Icon(_torchOn ? Icons.flashlight_on : Icons.flashlight_off_outlined, color: Colors.white),
            onPressed: () {
              _controller.toggleTorch();
              setState(() => _torchOn = !_torchOn);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  errorBuilder: (context, error) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 36),
                          const SizedBox(height: 12),
                          Text('Camera access is needed', style: AppText.heading.copyWith(color: Colors.white)),
                          const SizedBox(height: 6),
                          Text(
                            'Allow camera access for this app to scan the code on the professor\'s screen.',
                            style: AppText.bodyMuted.copyWith(color: Colors.white70),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.white24,
                            ),
                            onPressed: () => _controller.start(),
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  onDetect: (capture) {
                    for (final barcode in capture.barcodes) {
                      final value = barcode.rawValue;
                      if (value != null) {
                        _onCode(value);
                        break;
                      }
                    }
                  },
                ),
                IgnorePointer(child: CustomPaint(painter: _WindowPainter(dim: _result != null))),
              ],
            ),
          ),
          _BottomPanel(
            child: _result == null ? _scanningPanel() : _resultPanel(_result!),
          ),
        ],
      ),
    );
  }

  Widget _scanningPanel() {
    final warn = _tone == _StatusTone.warning;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: _busy
                  ? const Padding(padding: EdgeInsets.all(2), child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(warn ? Icons.error_outline : Icons.qr_code_scanner, size: 22,
                      color: warn ? AppColors.open : AppColors.brand),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(_status, style: AppText.body)),
          ],
        ),
        const SizedBox(height: 14),
        const Divider(),
        const SizedBox(height: 10),
        _LocationLine(error: _locationError, accuracy: _position?.accuracy, onRetry: _startLocation),
      ],
    );
  }

  Widget _resultPanel(ScanResultModel r) {
    final positive = r.success;
    final neutral = r.isAlreadyMarked;
    final canRetry = r.isOutsideGeofence || r.isLocationProblem || r.errorCode == 'INVALID_QR';
    final tone = positive ? Tone.present : (neutral ? Tone.brand : Tone.absent);
    final icon = positive ? Icons.check_circle : (neutral ? Icons.info_outline : Icons.error_outline);

    final detail = positive
        ? [
            if (r.courseName != null) '${r.courseName}${r.courseCode != null ? ' (${r.courseCode})' : ''}',
            if (r.markedAt != null) 'Recorded at ${Fmt.clock(r.markedAt)}',
          ].join('\n')
        : (r.message ?? 'Attendance could not be recorded.');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: tone.bg, shape: BoxShape.circle),
              child: Icon(icon, color: tone.fg, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(r.title, style: AppText.title)),
          ],
        ),
        const SizedBox(height: 10),
        Text(detail, style: AppText.bodyMuted),
        const SizedBox(height: 18),
        if (canRetry)
          FilledButton(
            onPressed: () {
              if (r.isLocationProblem) _startLocation();
              _resumeScanning();
            },
            child: const Text('Scan again'),
          )
        else
          FilledButton(onPressed: () => context.pop(), child: const Text('Done')),
        if (r.errorCode == 'LOCATION_REQUIRED')
          TextButton(onPressed: LocationService.instance.openSettings, child: const Text('Open location settings')),
        if (canRetry)
          TextButton(onPressed: () => context.pop(), child: const Text('Back to classes')),
      ],
    );
  }
}

enum _StatusTone { info, warning }

class _BottomPanel extends StatelessWidget {
  final Widget child;
  const _BottomPanel({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.pageRadius)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
          child: AnimatedSize(duration: const Duration(milliseconds: 180), alignment: Alignment.topCenter, child: child),
        ),
      ),
    );
  }
}

/// Darkens everything outside a square scan window.
class _WindowPainter extends CustomPainter {
  final bool dim;
  _WindowPainter({required this.dim});

  @override
  void paint(Canvas canvas, Size size) {
    final side = (size.shortestSide * 0.68).clamp(200.0, 300.0);
    final rect = Rect.fromCenter(center: size.center(Offset.zero), width: side, height: side);
    final window = RRect.fromRectAndRadius(rect, const Radius.circular(AppTheme.pageRadius));
    final shade = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(window)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(shade, Paint()..color = Colors.black.withValues(alpha: dim ? 0.75 : 0.5));
    canvas.drawRRect(
      window,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: dim ? 0.3 : 0.9),
    );
  }

  @override
  bool shouldRepaint(_WindowPainter old) => old.dim != dim;
}

class _LocationLine extends StatelessWidget {
  final String? error;
  final double? accuracy;
  final VoidCallback onRetry;

  const _LocationLine({required this.error, required this.accuracy, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color color;
    if (error != null) {
      label = error!;
      color = AppColors.absent;
    } else if (accuracy == null) {
      label = 'Finding your location…';
      color = AppColors.inkMuted;
    } else {
      label = 'Location found, accurate to ${accuracy!.round()} m';
      color = accuracy! <= 50 ? AppColors.present : AppColors.open;
    }
    return Row(
      children: [
        Icon(error != null ? Icons.location_off_outlined : Icons.location_on_outlined, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: AppText.label.copyWith(color: color))),
        if (error != null) TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }
}
