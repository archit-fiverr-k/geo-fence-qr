import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../utils/app_constants.dart';
import '../../../../widgets/custom_button.dart';
import '../../../../widgets/custom_text_field.dart';
import '../providers/professor_provider.dart';

class ScheduleClassScreen extends ConsumerStatefulWidget {
  const ScheduleClassScreen({super.key});

  @override
  ConsumerState<ScheduleClassScreen> createState() => _ScheduleClassScreenState();
}

class _ScheduleClassScreenState extends ConsumerState<ScheduleClassScreen> {
  final _formKey = GlobalKey<FormState>();
  final _classroomCtrl = TextEditingController(text: 'CSE-201');

  // Hardcoded standard university options matching seed data
  final String _selectedDate = DateTime.now().toIso8601String().split('T')[0];
  String _selectedYear = '1st Year';
  String _selectedSectionId = '44444444-4444-4444-4444-444444444444'; // Section A
  String _selectedCourseId = '66666666-6666-6666-6666-666666666661'; // CS301
  String _selectedGeofenceId = '55555555-5555-5555-5555-555555555555'; // CS Department

  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 11, minute: 0);

  bool _isLoading = false;

  final List<Map<String, String>> _courses = [
    {'id': '66666666-6666-6666-6666-666666666661', 'name': 'Computer Networks (CS301)'},
    {'id': '66666666-6666-6666-6666-666666666662', 'name': 'Database Management (CS302)'},
    {'id': '66666666-6666-6666-6666-666666666663', 'name': 'Operating Systems (CS303)'},
  ];

  final List<Map<String, String>> _sections = [
    {'id': '44444444-4444-4444-4444-444444444444', 'name': 'Section A'},
  ];

  String _formatTime(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m:00';
  }

  String _calculateAttendanceWindow() {
    int totalMinutes = _endTime.hour * 60 + _endTime.minute - 15;
    if (totalMinutes < 0) totalMinutes += 24 * 60;
    final openH = (totalMinutes ~/ 60).toString().padLeft(2, '0');
    final openM = (totalMinutes % 60).toString().padLeft(2, '0');
    final endH = _endTime.hour.toString().padLeft(2, '0');
    final endM = _endTime.minute.toString().padLeft(2, '0');
    return '$openH:$openM - $endH:$endM';
  }

  void _handleSubmit() async {
    if (_formKey.currentState?.validate() ?? false) {
      // Validate end time > start time
      final startMins = _startTime.hour * 60 + _startTime.minute;
      final endMins = _endTime.hour * 60 + _endTime.minute;

      if (endMins <= startMins) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('End time must be after start time'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      setState(() => _isLoading = true);

      try {
        final repo = ref.read(professorRepositoryProvider);
        await repo.scheduleClass(
          courseId: _selectedCourseId,
          sectionId: _selectedSectionId,
          classDate: _selectedDate,
          startTime: _formatTime(_startTime),
          endTime: _formatTime(_endTime),
          classroom: _classroomCtrl.text.trim(),
          geofenceId: _selectedGeofenceId,
        );

        // Refresh dashboard
        await ref.read(professorDashboardProvider.notifier).loadDashboard();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Class scheduled successfully! Enrolled students notified.'),
              backgroundColor: AppColors.success,
            ),
          );
          context.pop();
        }
      } catch (e) {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll('Exception: ', '')),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Schedule Today\'s Class', style: AppTextStyles.headlineMedium),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppConstants.pagePaddingH),
          children: [
            // ── Date Card ──────────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppConstants.radiusLG),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_rounded, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Class Date', style: AppTextStyles.caption),
                      Text(_selectedDate, style: AppTextStyles.titleMedium),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.successLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('Today', style: AppTextStyles.caption.copyWith(color: AppColors.success, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Subject Dropdown ───────────────────────────────────────────
            _DropdownField(
              label: 'Subject',
              value: _selectedCourseId,
              items: _courses.map((c) => DropdownMenuItem(value: c['id'], child: Text(c['name']!))).toList(),
              onChanged: (v) => setState(() => _selectedCourseId = v!),
            ),
            const SizedBox(height: 16),

            // ── Year & Section Row ─────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _DropdownField(
                    label: 'Academic Year',
                    value: _selectedYear,
                    items: const [
                      DropdownMenuItem(value: '1st Year', child: Text('1st Year')),
                      DropdownMenuItem(value: '2nd Year', child: Text('2nd Year')),
                      DropdownMenuItem(value: '3rd Year', child: Text('3rd Year')),
                      DropdownMenuItem(value: '4th Year', child: Text('4th Year')),
                    ],
                    onChanged: (v) => setState(() => _selectedYear = v!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DropdownField(
                    label: 'Section',
                    value: _selectedSectionId,
                    items: _sections.map((s) => DropdownMenuItem(value: s['id'], child: Text(s['name']!))).toList(),
                    onChanged: (v) => setState(() => _selectedSectionId = v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Classroom ──────────────────────────────────────────────────
            CustomTextField(
              label: 'Classroom',
              hint: 'e.g. CSE-201',
              controller: _classroomCtrl,
              prefixIcon: Icons.meeting_room_outlined,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter classroom' : null,
            ),
            const SizedBox(height: 16),

            // ── Time Pickers ───────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _TimePickerButton(
                    label: 'Start Time',
                    time: _startTime,
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: _startTime);
                      if (t != null) setState(() => _startTime = t);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _TimePickerButton(
                    label: 'End Time',
                    time: _endTime,
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: _endTime);
                      if (t != null) setState(() => _endTime = t);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Geofence ───────────────────────────────────────────────────
            _DropdownField(
              label: 'Geofence Zone',
              value: _selectedGeofenceId,
              items: const [
                DropdownMenuItem(
                  value: '55555555-5555-5555-5555-555555555555',
                  child: Text('CS Department – Main Block (100m)'),
                ),
              ],
              onChanged: (v) => setState(() => _selectedGeofenceId = v!),
            ),
            const SizedBox(height: 20),

            // ── Automatic 15-Minute Attendance Window Banner ──────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'AUTOMATIC ATTENDANCE WINDOW',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Attendance opens: ${_calculateAttendanceWindow()}',
                    style: AppTextStyles.headlineSmall.copyWith(color: AppColors.primary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Students will be allowed to submit GPS attendance strictly during the last 15 minutes of class.',
                    style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // ── Submit Button ──────────────────────────────────────────────
            PrimaryButton(
              label: 'CREATE CLASS & NOTIFY STUDENTS',
              onPressed: _handleSubmit,
              isLoading: _isLoading,
              icon: Icons.check_circle_rounded,
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _DropdownField extends StatelessWidget {
  final String label;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;

  const _DropdownField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelLarge),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppConstants.radiusLG),
            border: Border.all(color: AppColors.border, width: 1.5),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: value,
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _TimePickerButton extends StatelessWidget {
  final String label;
  final TimeOfDay time;
  final VoidCallback onTap;

  const _TimePickerButton({
    required this.label,
    required this.time,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelLarge),
        const SizedBox(height: 8),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppConstants.radiusLG),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppConstants.radiusLG),
              border: Border.all(color: AppColors.border, width: 1.5),
            ),
            child: Row(
              children: [
                const Icon(Icons.access_time_rounded, size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(time.format(context), style: AppTextStyles.titleMedium),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
