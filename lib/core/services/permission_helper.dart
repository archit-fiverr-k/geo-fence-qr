import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

class PermissionHelper {
  /// Request camera permission before opening QR scanner
  static Future<bool> requestCameraPermission(BuildContext context) async {
    if (kIsWeb) return true; // Web browsers prompt natively via getUserMedia
    try {
      final status = await Permission.camera.status;

      if (status.isGranted) {
        return true;
      }

      if (status.isDenied) {
        final requested = await Permission.camera.request();
        return requested.isGranted;
      }

      if (status.isPermanentlyDenied) {
        if (context.mounted) {
          _showPermissionDialog(
            context: context,
            title: 'Camera Permission Needed',
            message:
                'Camera access is required to scan attendance QR codes. Please enable Camera in your device settings.',
            onOpenSettings: () => openAppSettings(),
          );
        }
        return false;
      }
    } catch (_) {
      return true;
    }

    return false;
  }

  /// Request location permission for geofenced campus verification
  static Future<bool> requestLocationPermission(BuildContext context) async {
    if (kIsWeb) return true; // Web browsers prompt natively via Geolocation API
    try {
      final status = await Permission.locationWhenInUse.status;

      if (status.isGranted) {
        return true;
      }

      if (status.isDenied) {
        final requested = await Permission.locationWhenInUse.request();
        return requested.isGranted;
      }

      if (status.isPermanentlyDenied) {
        if (context.mounted) {
          _showPermissionDialog(
            context: context,
            title: 'Location Permission Needed',
            message:
                'Location access is required to verify your presence on campus during class. Please enable Location in your device settings.',
            onOpenSettings: () => openAppSettings(),
          );
        }
        return false;
      }
    } catch (_) {
      return true;
    }

    return false;
  }

  /// Request notification permission for class attendance alerts
  static Future<bool> requestNotificationPermission(BuildContext context) async {
    if (kIsWeb) return true;
    try {
      final status = await Permission.notification.status;

      if (status.isGranted) {
        return true;
      }

      if (status.isDenied) {
        final requested = await Permission.notification.request();
        return requested.isGranted;
      }
    } catch (_) {
      return true;
    }

    return false;
  }

  /// Request all core permissions needed upon login / dashboard setup
  static Future<void> requestAllCorePermissions(BuildContext context) async {
    if (kIsWeb) return;
    try {
      await requestCameraPermission(context);
      if (context.mounted) {
        await requestLocationPermission(context);
      }
    } catch (_) {}
  }

  static void _showPermissionDialog({
    required BuildContext context,
    required String title,
    required String message,
    required VoidCallback onOpenSettings,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.security_rounded, color: AppColors.primary, size: 26),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: AppTextStyles.headlineSmall)),
          ],
        ),
        content: Text(message, style: AppTextStyles.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CANCEL', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              onOpenSettings();
            },
            child: const Text('OPEN SETTINGS'),
          ),
        ],
      ),
    );
  }
}
