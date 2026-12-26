import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../storage/secure_storage.dart';

/// A permission the app asks for, with the plain-language reason shown to people.
class AppPermission {
  final Permission permission;
  final String title;
  final String reason;
  final IconData icon;

  const AppPermission({required this.permission, required this.title, required this.reason, required this.icon});
}

enum PermissionState { granted, denied, blocked }

class PermissionService {
  PermissionService._();
  static final PermissionService instance = PermissionService._();

  static const _keyIntroDone = 'permissions_intro_done';

  static const List<AppPermission> all = [
    AppPermission(
      permission: Permission.locationWhenInUse,
      title: 'Location',
      reason: 'Confirms you are in the classroom when attendance is taken.',
      icon: Icons.location_on_outlined,
    ),
    AppPermission(
      permission: Permission.camera,
      title: 'Camera',
      reason: 'Scans the attendance QR code on the professor’s screen.',
      icon: Icons.photo_camera_outlined,
    ),
    AppPermission(
      permission: Permission.notification,
      title: 'Notifications',
      reason: 'Tells you when a class is cancelled or attendance opens.',
      icon: Icons.notifications_none_outlined,
    ),
  ];

  Future<PermissionState> stateOf(Permission p) async {
    final s = await p.status;
    if (s.isGranted || s.isLimited || s.isProvisional) return PermissionState.granted;
    if (s.isPermanentlyDenied || s.isRestricted) return PermissionState.blocked;
    return PermissionState.denied;
  }

  Future<Map<Permission, PermissionState>> states() async => {
        for (final p in all) p.permission: await stateOf(p.permission),
      };

  /// Asks for one permission. Android shows its dialog only while the
  /// permission is not blocked; a blocked one needs the system settings.
  Future<PermissionState> request(Permission p) async {
    await p.request();
    return stateOf(p);
  }

  /// Asks for every permission not yet granted, one system dialog after another.
  Future<Map<Permission, PermissionState>> requestAll() async {
    final result = <Permission, PermissionState>{};
    for (final p in all) {
      final current = await stateOf(p.permission);
      result[p.permission] = current == PermissionState.denied ? await request(p.permission) : current;
    }
    return result;
  }

  Future<bool> isLocationServiceOn() => Permission.locationWhenInUse.serviceStatus.isEnabled;

  Future<void> openSettings() => openAppSettings();

  Future<bool> introDone() async => (await SecureStorageService.instance.read(_keyIntroDone)) == 'true';

  Future<void> markIntroDone() => SecureStorageService.instance.write(_keyIntroDone, 'true');
}
