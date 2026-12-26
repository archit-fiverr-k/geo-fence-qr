// Renders the redesigned screens with fake data at phone size and fails on
// any layout overflow or build exception. No network.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:smart_geofence_attendance/features/permissions/permissions_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_geofence_attendance/features/auth/data/auth_repository.dart';
import 'package:smart_geofence_attendance/features/auth/domain/user_model.dart';
import 'package:smart_geofence_attendance/features/auth/presentation/providers/auth_provider.dart';
import 'package:smart_geofence_attendance/features/professor/data/professor_repository.dart';
import 'package:smart_geofence_attendance/features/professor/domain/professor_lecture_model.dart';
import 'package:smart_geofence_attendance/features/professor/presentation/providers/professor_provider.dart';
import 'package:smart_geofence_attendance/features/professor/presentation/screens/professor_dashboard_screen.dart';
import 'package:smart_geofence_attendance/features/student/data/student_repository.dart';
import 'package:smart_geofence_attendance/features/student/domain/student_class_model.dart';
import 'package:smart_geofence_attendance/features/student/presentation/providers/student_provider.dart';
import 'package:smart_geofence_attendance/features/student/presentation/screens/student_dashboard_screen.dart';
import 'package:smart_geofence_attendance/theme/app_theme.dart';
import 'package:smart_geofence_attendance/theme/components.dart';

String _ymd(int addDays) => Fmt.ymd(DateTime.now().add(Duration(days: addDays)));
String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// An hour after [start], but never past midnight (classes don't cross days).
String _end(DateTime start) {
  final e = start.add(const Duration(hours: 1));
  return e.day == start.day ? _hm(e) : '23:59';
}

class _FakeAuthRepo implements AuthRepository {
  final UserModel user;
  _FakeAuthRepo(this.user);
  @override
  Future<UserModel?> checkCurrentUser() async => user;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeStudentRepo implements StudentRepository {
  final bool hang;
  _FakeStudentRepo({this.hang = false});

  StudentClassModel _c(String id, String name, int day, DateTime start, String status, {String? att}) => StudentClassModel(
        lectureId: id,
        courseCode: 'CS$id',
        courseName: name,
        professorName: 'Dr. Anita Rao',
        classroom: 'Lab 2',
        audience: '1st Year',
        classDate: _ymd(day),
        isToday: day == 0,
        startTime: _hm(start),
        endTime: _end(start),
        status: status,
        attendanceStatus: att,
      );

  @override
  Future<StudentDashboardData> getDashboard() async {
    if (hang) return Completer<StudentDashboardData>().future;
    final now = DateTime.now();
    return StudentDashboardData(
      classes: [
        _c('101', 'Programming Fundamentals', 0, now.subtract(const Duration(minutes: 20)), 'ATTENDANCE_OPEN'),
        _c('102', 'Discrete Mathematics', 0, now.subtract(const Duration(minutes: 10)), 'SCHEDULED'),
        _c('103', 'Data Structures and Algorithms with a Very Long Course Title', 0, now.add(const Duration(minutes: 25)), 'SCHEDULED'),
        _c('104', 'Computer Networks', 0, now.add(const Duration(hours: 3)), 'CANCELLED'),
        _c('105', 'Operating Systems', 1, now, 'SCHEDULED'),
        _c('106', 'Databases', 3, now, 'SCHEDULED'),
      ],
      stats: const StudentStatsModel(totalClasses: 24, attendedClasses: 19, overallPercentage: 79),
    );
  }

  @override
  Future<List<HistoryEntry>> getAttendanceHistory() async => [
        for (var i = 0; i < 8; i++)
          HistoryEntry(
            lectureId: 'h$i',
            courseCode: 'CS10$i',
            courseName: 'Subject $i',
            professorName: 'Dr. Rao',
            date: _ymd(-i * 9),
            startTime: '09:00',
            endTime: '10:00',
            present: i % 3 != 0,
          ),
      ];

  @override
  Future<List<SubjectSummary>> getAttendanceSummary() async => const [
        SubjectSummary(courseCode: 'CS101', courseName: 'Programming Fundamentals', total: 10, attended: 9, percentage: 90),
        SubjectSummary(courseCode: 'CS201', courseName: 'Data Structures', total: 0, attended: 0),
      ];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeProfRepo implements ProfessorRepository {
  ProfessorLectureModel _l(String id, int day, DateTime start, String status, {int present = 0}) => ProfessorLectureModel(
        lectureId: id,
        courseId: 'c$id',
        courseCode: 'CS$id',
        courseName: 'Programming Fundamentals $id',
        audience: '1st Year · Section A',
        classDate: _ymd(day),
        isToday: day == 0,
        classroom: 'Lab 2',
        startTime: _hm(start),
        endTime: _end(start),
        status: status,
        presentCount: present,
        eligibleCount: 42,
      );

  @override
  Future<List<ProfessorLectureModel>> getClasses() async {
    final now = DateTime.now();
    return [
      _l('1', 0, now.subtract(const Duration(minutes: 5)), 'ATTENDANCE_OPEN', present: 17),
      _l('2', 0, now.subtract(const Duration(minutes: 10)), 'SCHEDULED'),
      _l('3', 0, now.add(const Duration(minutes: 40)), 'SCHEDULED'),
      _l('4', 1, now, 'SCHEDULED'),
      _l('5', 1, now.add(const Duration(hours: 2)), 'SCHEDULED'),
      _l('6', 4, now, 'CANCELLED'),
      _l('7', -1, now, 'COMPLETED', present: 38),
      _l('8', -2, now, 'SCHEDULED'),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _student = UserModel(
  id: 'u1', universityId: 'STU-1', email: 's@test.com', fullName: 'Test Student', role: UserRole.student,
  departmentName: 'CSE', yearName: '1st Year', sectionName: 'A', rollNumber: 'STU-1',
);
const _prof = UserModel(
  id: 'u2', universityId: 'FAC-1', email: 'p@test.com', fullName: 'Test Professor', role: UserRole.professor,
  departmentName: 'Computer Science & Engineering', employeeId: 'FAC-1',
);

Future<void> _pump(WidgetTester t, Widget screen, List<Override> overrides) async {
  t.view.physicalSize = const Size(360 * 3, 740 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp(theme: AppTheme.light, home: screen),
  ));
  await t.pump(const Duration(milliseconds: 100));
  await t.pump(const Duration(milliseconds: 100));
}

/// Fakes the permission plugin: camera granted, location denied, notifications blocked.
void _fakePermissions() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('flutter.baseflow.com/permissions/methods'),
    (call) async => switch (call.method) {
      'checkPermissionStatus' => switch (call.arguments as int) {
          1 => 1, // camera: granted
          17 => 4, // notification: permanently denied
          _ => 0, // location: denied
        },
      'checkServiceStatus' => 1,
      _ => null,
    },
  );
}

void main() {
  setUp(_fakePermissions);

  testWidgets('first-launch permissions screen', (t) async {
    await _pump(t, const PermissionsScreen(), []);
    expect(find.text('Before you start'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Allowed'), findsOneWidget); // camera
    expect(find.text('Allow'), findsOneWidget); // location
    expect(find.text('Open settings'), findsOneWidget); // notifications
    expect(find.text('Allow access'), findsOneWidget);
    expect(find.text('Not now'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('student profile tab on the rounded bar', (t) async {
    await _pump(t, const StudentDashboardScreen(), [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(_student)),
      studentRepositoryProvider.overrideWithValue(_FakeStudentRepo()),
    ]);
    expect(find.byType(AppBottomBar), findsOneWidget);
    await t.tap(find.text('Profile'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Test Student'), findsOneWidget);
    expect(find.text('1st Year · Section A'), findsOneWidget);
    expect(find.text('Permissions'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Sign out'), 200);
    expect(t.takeException(), isNull);
  });

  testWidgets('professor profile tab hides schedule button', (t) async {
    await _pump(t, const ProfessorDashboardScreen(), [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(_prof)),
      professorRepositoryProvider.overrideWithValue(_FakeProfRepo()),
    ]);
    expect(find.text('Schedule class'), findsOneWidget);
    await t.tap(find.text('Profile'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(seconds: 1)); // let the button's exit animation finish
    expect(find.text('Schedule class'), findsNothing);
    expect(find.text('FAC-1'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('student classes: open card, Now, Next, grouped days', (t) async {
    await _pump(t, const StudentDashboardScreen(), [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(_student)),
      studentRepositoryProvider.overrideWithValue(_FakeStudentRepo()),
    ]);
    expect(find.text('Scan code'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Now · attendance not open yet'), 200);
    if (DateTime.now().hour < 23) await t.scrollUntilVisible(find.textContaining('Next · starts in 2'), 200);
    await t.scrollUntilVisible(find.textContaining('Tomorrow · '), 300);
    expect(t.takeException(), isNull);
  });

  testWidgets('student loading shows skeleton', (t) async {
    await _pump(t, const StudentDashboardScreen(), [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(_student)),
      studentRepositoryProvider.overrideWithValue(_FakeStudentRepo(hang: true)),
    ]);
    expect(find.byType(ListSkeleton), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('student attendance: history grouped by month', (t) async {
    await _pump(t, const StudentDashboardScreen(initialTab: 1), [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(_student)),
      studentRepositoryProvider.overrideWithValue(_FakeStudentRepo()),
    ]);
    expect(find.text('By subject'), findsOneWidget);
    expect(find.text(Fmt.month(_ymd(0))), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('professor dashboard: in progress, countdown, day groups', (t) async {
    await _pump(t, const ProfessorDashboardScreen(), [
      authRepositoryProvider.overrideWithValue(_FakeAuthRepo(_prof)),
      professorRepositoryProvider.overrideWithValue(_FakeProfRepo()),
    ]);
    expect(find.text('Attendance in progress'), findsOneWidget);
    await t.scrollUntilVisible(find.text('In progress · 42 students'), 200);
    // The fake class starts 40 min from now; after 23:00 that falls on the next day.
    if (DateTime.now().hour < 23) await t.scrollUntilVisible(find.textContaining('Starts in '), 200);
    await t.scrollUntilVisible(find.text('Past 7 days'), 300);
    await t.scrollUntilVisible(find.textContaining('Yesterday · '), 200);
    expect(t.takeException(), isNull);
  });
}
