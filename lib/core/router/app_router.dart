import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/domain/user_model.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/student/presentation/screens/student_dashboard_screen.dart';
import '../../features/student/presentation/qr_scanner/qr_scanner_screen.dart';
import '../../features/professor/presentation/screens/professor_dashboard_screen.dart';
import '../../features/professor/presentation/screens/schedule_class_screen.dart';
import '../../features/professor/presentation/screens/attendance_review_screen.dart';
import '../../features/professor/presentation/screens/class_register_screen.dart';
import '../../features/permissions/permission_list.dart';
import '../../features/permissions/permissions_screen.dart';

// One router for the app's lifetime. Rebuilding it on every auth change would
// reset the open screen (e.g. wipe the sign-in form after a failed attempt).
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/login',
    refreshListenable: _AuthStateListenable(ref),
    redirect: (context, state) {
      // First launch: explain and request permissions before anything else.
      final onIntro = state.matchedLocation == '/permissions';
      if (!ref.read(permissionsIntroDoneProvider)) return onIntro ? null : '/permissions';
      if (onIntro) return '/login';

      final authState = ref.read(authNotifierProvider);
      final isLoggingIn = state.matchedLocation == '/login';

      if (!authState.isAuthenticated) {
        return isLoggingIn ? null : '/login';
      }

      // If user is authenticated and navigating to /login, automatically route by role
      if (isLoggingIn) {
        final role = authState.user?.role;
        switch (role) {
          case UserRole.professor:
            return '/professor/dashboard';
          case UserRole.admin:
            return '/professor/dashboard';
          case UserRole.student:
          default:
            return '/student/dashboard';
        }
      }

      // Route authorization guards based on authenticated role
      final userRole = authState.user?.role;
      final target = state.matchedLocation;

      if (userRole == UserRole.student && target.startsWith('/professor')) {
        return '/student/dashboard';
      }

      if ((userRole == UserRole.professor || userRole == UserRole.admin) &&
          target.startsWith('/student')) {
        return '/professor/dashboard';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/permissions',
        builder: (context, state) => const PermissionsScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      // Student Routes
      GoRoute(
        path: '/student/dashboard',
        builder: (context, state) => const StudentDashboardScreen(),
      ),
      GoRoute(
        path: '/student/history',
        builder: (context, state) => const StudentDashboardScreen(initialTab: 1),
      ),
      GoRoute(
        path: '/student/scan',
        builder: (context, state) => const QrScannerScreen(),
      ),
      // Professor Routes
      GoRoute(
        path: '/professor/dashboard',
        builder: (context, state) => const ProfessorDashboardScreen(),
      ),
      GoRoute(
        path: '/professor/schedule',
        builder: (context, state) => const ScheduleClassScreen(),
      ),
      GoRoute(
        path: '/professor/attendance/:lectureId',
        builder: (context, state) {
          final lectureId = state.pathParameters['lectureId']!;
          return AttendanceReviewScreen(lectureId: lectureId);
        },
      ),
      GoRoute(
        path: '/professor/register/:lectureId',
        builder: (context, state) => ClassRegisterScreen(lectureId: state.pathParameters['lectureId']!),
      ),
    ],
  );
});

class _AuthStateListenable extends ChangeNotifier {
  _AuthStateListenable(Ref ref) {
    // Re-run redirects only when someone signs in or out, not on loading/error changes.
    ref.listen(authNotifierProvider.select((s) => s.user?.id), (_, __) => notifyListeners());
    ref.listen(permissionsIntroDoneProvider, (_, __) => notifyListeners());
  }
}
