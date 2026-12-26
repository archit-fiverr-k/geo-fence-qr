import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/services/permission_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/components.dart';

/// Whether the first-launch permissions screen has been finished. Loaded in main().
final permissionsIntroDoneProvider = StateProvider<bool>((ref) => true);

/// Keeps permission states current, including after the person returns from system settings.
mixin PermissionStates<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  Map<Permission, PermissionState> states = const {};
  bool locationServiceOn = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshPermissions();
  }

  Future<void> refreshPermissions() async {
    final svc = PermissionService.instance;
    final next = await svc.states();
    final gps = await svc.isLocationServiceOn().catchError((_) => true);
    if (mounted) {
      setState(() {
        states = next;
        locationServiceOn = gps;
      });
    }
  }

  Future<void> allowOne(Permission p) async {
    final svc = PermissionService.instance;
    if (states[p] == PermissionState.blocked) {
      await svc.openSettings();
      return; // refreshed on resume
    }
    await svc.request(p);
    await refreshPermissions();
  }

  bool get allGranted =>
      states.length == PermissionService.all.length && states.values.every((s) => s == PermissionState.granted);
}

/// One row per permission: what it is, why, and its state or the action to grant it.
class PermissionList extends StatelessWidget {
  final Map<Permission, PermissionState> states;
  final ValueChanged<Permission> onAllow;
  final bool locationServiceOn;

  const PermissionList({super.key, required this.states, required this.onAllow, this.locationServiceOn = true});

  @override
  Widget build(BuildContext context) {
    return ListPanel(
      children: [
        for (final p in PermissionService.all)
          _Row(
            p: p,
            state: states[p.permission],
            note: p.permission == Permission.locationWhenInUse && !locationServiceOn
                ? 'Location is turned off on this phone. Turn it on from quick settings.'
                : null,
            onAllow: () => onAllow(p.permission),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  final AppPermission p;
  final PermissionState? state;
  final String? note;
  final VoidCallback onAllow;

  const _Row({required this.p, required this.state, required this.onAllow, this.note});

  static final _compact = OutlinedButton.styleFrom(
    minimumSize: const Size(48, 36),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    textStyle: AppText.label,
  );

  @override
  Widget build(BuildContext context) {
    final Widget trailing = switch (state) {
      null => const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
      PermissionState.granted => const StatusTag('Allowed', tone: Tone.present, icon: Icons.check),
      PermissionState.denied => OutlinedButton(style: _compact, onPressed: onAllow, child: const Text('Allow')),
      PermissionState.blocked => OutlinedButton(style: _compact, onPressed: onAllow, child: const Text('Open settings')),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(p.icon, size: 22, color: AppColors.inkMuted),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.title, style: AppText.heading),
                const SizedBox(height: 2),
                Text(p.reason, style: AppText.bodyMuted),
                if (state == PermissionState.blocked) ...[
                  const SizedBox(height: 4),
                  Text('Turned off for this app. Allow it in system settings.',
                      style: AppText.small.copyWith(color: AppColors.absent)),
                ],
                if (note != null) ...[
                  const SizedBox(height: 4),
                  Text(note!, style: AppText.small.copyWith(color: AppColors.open)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: EdgeInsets.only(top: state == PermissionState.granted ? 2 : 0),
            child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 24), child: trailing),
          ),
        ],
      ),
    );
  }
}
