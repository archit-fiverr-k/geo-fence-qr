const fs = require('fs');

const files = [
  'lib/features/professor/presentation/screens/schedule_class_screen.dart',
  'apps/mobile/lib/features/professor/presentation/screens/schedule_class_screen.dart',
];

for (const f of files) {
  let content = fs.readFileSync(f, 'utf8');

  const oldCoursesPattern = /final List<Map<String, String>> _courses = \[[\s\S]*?\];/;

  const newCoursesCode = `List<Map<String, String>> _courses = [
    {'id': '66666666-6666-6666-6666-666666666661', 'name': 'Data Structures & Algorithms (CS301)'},
    {'id': '66666666-6666-6666-6666-666666666662', 'name': 'Database Management Systems (CS302)'},
    {'id': '66666666-6666-6666-6666-666666666663', 'name': 'Operating Systems & Architecture (CS303)'},
    {'id': '66666666-6666-6666-6666-666666666664', 'name': 'Discrete Mathematics & Graph Theory (MA201)'},
    {'id': '66666666-6666-6666-6666-666666666665', 'name': 'Computer Networks & Protocols (CS305)'},
    {'id': '66666666-6666-6666-6666-666666666666', 'name': 'AI & Machine Learning (CS401)'},
    {'id': '66666666-6666-6666-6666-666666666667', 'name': 'Cloud Computing & DevOps (CS402)'},
    {'id': '66666666-6666-6666-6666-666666666668', 'name': 'Cybersecurity & Cryptography (CS405)'},
  ];

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  Future<void> _loadCourses() async {
    try {
      final list = await ref.read(professorRepositoryProvider).getCourses();
      if (list.isNotEmpty && mounted) {
        setState(() {
          _courses = list;
          if (!_courses.any((item) => item['id'] == _selectedCourseId)) {
            _selectedCourseId = _courses.first['id']!;
          }
        });
      }
    } catch (_) {}
  }`;

  if (oldCoursesPattern.test(content)) {
    content = content.replace(oldCoursesPattern, newCoursesCode);
    fs.writeFileSync(f, content);
    console.log(`Updated courses in ${f}`);
  } else {
    console.log(`Pattern not found in ${f}`);
  }
}
