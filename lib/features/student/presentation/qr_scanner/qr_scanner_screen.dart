import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../domain/scan_result_model.dart';
import '../providers/student_provider.dart';

class QrScannerScreen extends ConsumerStatefulWidget {
  const QrScannerScreen({super.key});

  @override
  ConsumerState<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends ConsumerState<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();
  final TextEditingController _manualInputCtrl = TextEditingController();
  bool _isProcessing = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _controller.dispose();
    _manualInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleScannedValue(String code) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      final trimmed = code.trim();
      // Ensure the QR code was generated specifically for the university attendance system
      if (!trimmed.startsWith('attendance://scan?token=') && !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(trimmed)) {
        if (!mounted) return;
        _showResultDialog(const ScanResultModel(
          success: false,
          errorCode: 'INVALID_QR_FORMAT',
          message: 'Invalid QR Code. Please scan the official attendance QR displayed on the professor\'s screen.',
        ));
        return;
      }

      final result = await ref.read(studentDashboardProvider.notifier).submitScannedToken(trimmed);
      if (!mounted) return;
      _showResultDialog(result);
    } catch (e) {
      if (!mounted) return;
      _showResultDialog(ScanResultModel(
        success: false,
        errorCode: 'ERROR',
        message: e.toString(),
      ));
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _showResultDialog(ScanResultModel result) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.all(28),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: result.success
                    ? AppColors.successContainer
                    : (result.isAlreadyMarked ? AppColors.primaryContainer : AppColors.errorContainer),
                shape: BoxShape.circle,
                boxShadow: [
                  if (result.success) AppColors.glowSuccess,
                ],
              ),
              child: Icon(
                result.success
                    ? Icons.check_circle_rounded
                    : (result.isAlreadyMarked ? Icons.info_rounded : Icons.error_outline_rounded),
                color: result.success
                    ? AppColors.success
                    : (result.isAlreadyMarked ? AppColors.primary : AppColors.error),
                size: 48,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              result.success
                  ? 'Attendance Marked'
                  : (result.isAlreadyMarked
                      ? 'Already Marked'
                      : (result.isExpired
                          ? 'QR Code Expired'
                          : (result.isAlreadyUsed ? 'QR Already Used' : 'Scan Failed'))),
              style: AppTextStyles.displaySmall.copyWith(
                fontWeight: FontWeight.w700,
                color: result.success ? AppColors.successDark : AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              result.success
                  ? '${result.courseName ?? "Course"}\nStatus: PRESENT'
                  : (result.message ?? 'Attendance could not be recorded.'),
              style: AppTextStyles.bodyMedium,
              textAlign: TextAlign.center,
            ),
            if (result.success && result.markedAt != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSecondary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Marked at: ${result.markedAt!.hour.toString().padLeft(2, '0')}:${result.markedAt!.minute.toString().padLeft(2, '0')}',
                  style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: result.success ? AppColors.success : AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  if (result.success || result.isAlreadyMarked) {
                    context.pop();
                  }
                },
                child: Text(
                  result.success ? 'CONTINUE' : 'TRY AGAIN',
                  style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ── Camera Feed ──
          MobileScanner(
            controller: _controller,
            errorBuilder: (context, error) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.videocam_off_rounded, color: Colors.white70, size: 54),
                      const SizedBox(height: 16),
                      Text('Camera Access Required', style: AppTextStyles.headlineMedium.copyWith(color: Colors.white)),
                      const SizedBox(height: 8),
                      Text(
                        'Please allow camera permission to scan attendance QR codes.',
                        style: AppTextStyles.bodyMedium.copyWith(color: Colors.white70),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                        onPressed: () => _controller.start(),
                        child: const Text('Try Again', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              );
            },
            onDetect: (capture) {
              final barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null) {
                  _handleScannedValue(barcode.rawValue!);
                  break;
                }
              }
            },
          ),

          // ── Dark Vignette Overlay ──
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.5),
            ),
          ),

          // ── Cutout Scanner Window ──
          Center(
            child: SizedBox(
              width: 270,
              height: 270,
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white24, width: 1.5),
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),

                  // Clean Static Center Reticle Target (No animation)
                  Center(
                    child: Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.primaryLight.withValues(alpha: 0.35),
                          width: 1,
                        ),
                      ),
                    ),
                  ),

                  // 4 Corner Brackets
                  Positioned(
                    top: 0,
                    left: 0,
                    child: _buildCorner(top: true, left: true),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: _buildCorner(top: true, left: false),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    child: _buildCorner(top: false, left: true),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: _buildCorner(top: false, left: false),
                  ),
                ],
              ),
            ),
          ),

          // ── Header Controls ──
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.5),
                    ),
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    onPressed: () => context.pop(),
                  ),
                  Text(
                    'Scan Professor QR',
                    style: AppTextStyles.titleMedium.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  Row(
                    children: [
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.5),
                        ),
                        icon: Icon(
                          _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                          color: _torchOn ? AppColors.accentLight : Colors.white,
                        ),
                        onPressed: () {
                          _controller.toggleTorch();
                          setState(() => _torchOn = !_torchOn);
                        },
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.5),
                        ),
                        icon: const Icon(Icons.flip_camera_ios_rounded, color: Colors.white),
                        onPressed: () => _controller.switchCamera(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ── Instruction Pill ──
          Positioned(
            bottom: 110,
            left: 24,
            right: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_outlined, color: AppColors.accentLight, size: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Hold camera steady. Each QR code is single-use and consumed immediately upon scan.',
                      style: TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Manual Input Tray (Desktop / Emulator / Fallback) ──
          Positioned(
            bottom: 24,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [AppColors.cardShadow],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _manualInputCtrl,
                      style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                      decoration: const InputDecoration(
                        hintText: 'Paste token or attendance URL...',
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      if (_manualInputCtrl.text.trim().isNotEmpty) {
                        _handleScannedValue(_manualInputCtrl.text.trim());
                      }
                    },
                    child: const Text('SUBMIT', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),

          // ── Loading Overlay ──
          if (_isProcessing)
            Container(
              color: Colors.black87,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppColors.accentLight),
                    SizedBox(height: 18),
                    Text(
                      'Validating single-use token on server...',
                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCorner({required bool top, required bool left}) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        border: Border(
          top: top ? const BorderSide(color: AppColors.primaryLight, width: 4) : BorderSide.none,
          bottom: !top ? const BorderSide(color: AppColors.primaryLight, width: 4) : BorderSide.none,
          left: left ? const BorderSide(color: AppColors.primaryLight, width: 4) : BorderSide.none,
          right: !left ? const BorderSide(color: AppColors.primaryLight, width: 4) : BorderSide.none,
        ),
      ),
    );
  }
}
