/// Static dummy data used across all screens
class DummyData {
  DummyData._();

  // ── Student ───────────────────────────────────────────────────────────────
  static const Map<String, dynamic> student = {
    'name': 'Tiyasha Dewan',
    'firstName': 'Tiyasha',
    'id': 'STU2024001',
    'email': 'tiyasha.dewan@university.edu',
    'department': 'Computer Science & Engineering',
    'semester': '6th Semester',
    'section': 'Section A',
    'rollNumber': 'CS21B001',
    'phone': '+91 98765 43210',
    'avatarInitials': 'TR',
    'attendancePercent': 89,
    'thisMonthPercent': 92,
    'totalClasses': 180,
    'attendedClasses': 160,
  };

  // ── GPS / Location ────────────────────────────────────────────────────────
  static const Map<String, dynamic> gpsStatus = {
    'isInRange': true,
    'accuracy': 'High',
    'accuracyMeters': 4.2,
    'latitude': 28.6139,
    'longitude': 77.2090,
    'locationName': 'Main Campus, Block A',
    'department': 'CS Department – Room 301',
    'signalStrength': 95,
    'lastUpdated': '2 sec ago',
  };

  // ── Today's overview ─────────────────────────────────────────────────────
  static const Map<String, dynamic> todayOverview = {
    'classesToday': 4,
    'upcomingClasses': 2,
    'attendanceThisMonth': 92,
    'overallSemester': 89,
  };

  // ── Recent attendance ─────────────────────────────────────────────────────
  static const List<Map<String, dynamic>> recentAttendance = [
    {
      'subject': 'Data Structures',
      'code': 'CS301',
      'time': '9:00 AM',
      'status': 'present',
      'markedAt': 'Today, 9:05 AM',
      'icon': 'book',
    },
    {
      'subject': 'Database Management',
      'code': 'CS302',
      'time': '11:00 AM',
      'status': 'present',
      'markedAt': 'Today, 11:03 AM',
      'icon': 'database',
    },
    {
      'subject': 'Discrete Mathematics',
      'code': 'MA201',
      'time': '1:00 PM',
      'status': 'upcoming',
      'markedAt': 'Today, 1:00 PM',
      'icon': 'math',
    },
    {
      'subject': 'Operating Systems',
      'code': 'CS303',
      'time': '3:00 PM',
      'status': 'upcoming',
      'markedAt': 'Today, 3:00 PM',
      'icon': 'computer',
    },
  ];

  // ── Full attendance history ───────────────────────────────────────────────
  static const List<Map<String, dynamic>> attendanceHistory = [
    {
      'date': 'Mon, 13 May 2026',
      'subject': 'Data Structures',
      'code': 'CS301',
      'time': '9:00 AM',
      'status': 'present',
      'location': 'Room 301, Block A',
    },
    {
      'date': 'Mon, 13 May 2026',
      'subject': 'Database Management',
      'code': 'CS302',
      'time': '11:00 AM',
      'status': 'present',
      'location': 'Room 205, Block B',
    },
    {
      'date': 'Fri, 10 May 2026',
      'subject': 'Operating Systems',
      'code': 'CS303',
      'time': '9:00 AM',
      'status': 'absent',
      'location': 'Room 102, Block A',
    },
    {
      'date': 'Fri, 10 May 2026',
      'subject': 'Computer Networks',
      'code': 'CS304',
      'time': '11:00 AM',
      'status': 'present',
      'location': 'Lab 3, Block C',
    },
    {
      'date': 'Thu, 9 May 2026',
      'subject': 'Discrete Mathematics',
      'code': 'MA201',
      'time': '1:00 PM',
      'status': 'present',
      'location': 'Room 401, Block D',
    },
    {
      'date': 'Thu, 9 May 2026',
      'subject': 'Data Structures',
      'code': 'CS301',
      'time': '9:00 AM',
      'status': 'late',
      'location': 'Room 301, Block A',
    },
    {
      'date': 'Wed, 8 May 2026',
      'subject': 'Database Management',
      'code': 'CS302',
      'time': '11:00 AM',
      'status': 'present',
      'location': 'Room 205, Block B',
    },
    {
      'date': 'Wed, 8 May 2026',
      'subject': 'Operating Systems',
      'code': 'CS303',
      'time': '3:00 PM',
      'status': 'present',
      'location': 'Room 102, Block A',
    },
  ];

  // ── Subjects ─────────────────────────────────────────────────────────────
  static const List<Map<String, dynamic>> subjects = [
    {
      'name': 'Data Structures',
      'code': 'CS301',
      'attended': 22,
      'total': 24,
      'percent': 92,
    },
    {
      'name': 'Database Management',
      'code': 'CS302',
      'attended': 20,
      'total': 22,
      'percent': 91,
    },
    {
      'name': 'Operating Systems',
      'code': 'CS303',
      'attended': 18,
      'total': 24,
      'percent': 75,
    },
    {
      'name': 'Computer Networks',
      'code': 'CS304',
      'attended': 21,
      'total': 23,
      'percent': 91,
    },
    {
      'name': 'Discrete Mathematics',
      'code': 'MA201',
      'attended': 19,
      'total': 20,
      'percent': 95,
    },
  ];

  // ── Onboarding ────────────────────────────────────────────────────────────
  static const List<Map<String, dynamic>> onboardingPages = [
    {
      'title': 'Smart GPS Attendance',
      'subtitle':
          'Mark your attendance automatically when you step into the campus zone. No manual entry needed.',
      'emoji': '📍',
      'gradient': [0xFF3B6FE8, 0xFF6B9BFF],
    },
    {
      'title': 'Real-Time Verification',
      'subtitle':
          'Our geofencing technology verifies your location in real-time with high accuracy and security.',
      'emoji': '🛡️',
      'gradient': [0xFF00C896, 0xFF5DFFC8],
    },
    {
      'title': 'Track Your Progress',
      'subtitle':
          'View detailed attendance reports, subject-wise stats, and stay on top of your academic performance.',
      'emoji': '📊',
      'gradient': [0xFFFF6B6B, 0xFFFF9E9E],
    },
  ];
}
