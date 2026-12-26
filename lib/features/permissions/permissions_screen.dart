import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/permission_service.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/components.dart';
import 'permission_list.dart';

/// Shown once, on first launch: explains and requests every permission the app uses.
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen>
    with WidgetsBindingObserver, PermissionStates<PermissionsScreen> {
  bool _asking = false;
  bool _askedOnce = false;

  Future<void> _allowAll() async {
    setState(() => _asking = true);
    await PermissionService.instance.requestAll();
    await refreshPermissions();
    if (!mounted) return;
    setState(() {
      _asking = false;
      _askedOnce = true;
    });
    if (allGranted) await _finish();
  }

  Future<void> _finish() async {
    await PermissionService.instance.markIntroDone();
    // The router moves on to sign-in once this flips.
    ref.read(permissionsIntroDoneProvider.notifier).state = true;
  }

  @override
  Widget build(BuildContext context) {
    final missing = PermissionService.all.where((p) => states[p.permission] != PermissionState.granted).toList();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(kGutter, 32, kGutter, 24),
              children: [
                const Text('Before you start', style: AppText.pageTitle),
                const SizedBox(height: 6),
                const Text(
                  'Attendence needs a few permissions to work. Your location is only checked while you mark attendance.',
                  style: AppText.bodyMuted,
                ),
                const SizedBox(height: 24),
                PermissionList(states: states, onAllow: allowOne, locationServiceOn: locationServiceOn),
                if (_askedOnce && missing.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Notice(
                    '${missing.map((p) => p.title).join(' and ')} ${missing.length == 1 ? 'isn’t' : 'aren’t'} allowed yet. '
                    'Attendance may not work without ${missing.length == 1 ? 'it' : 'them'}. You can allow ${missing.length == 1 ? 'it' : 'them'} later from your profile.',
                    tone: Tone.open,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (allGranted)
                FilledButton(onPressed: _finish, child: const Text('Continue'))
              else if (_askedOnce)
                FilledButton(onPressed: _finish, child: const Text('Continue anyway'))
              else
                FilledButton(
                  onPressed: _asking || states.isEmpty ? null : _allowAll,
                  child: _asking
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Allow access'),
                ),
              if (!_askedOnce && !allGranted) ...[
                const SizedBox(height: 4),
                TextButton(onPressed: _finish, child: const Text('Not now')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
