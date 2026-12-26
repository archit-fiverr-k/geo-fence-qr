import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/app_theme.dart';
import '../../../../theme/components.dart';
import '../../domain/professor_lecture_model.dart';
import '../providers/professor_provider.dart';

class ScheduleClassScreen extends ConsumerStatefulWidget {
  const ScheduleClassScreen({super.key});

  @override
  ConsumerState<ScheduleClassScreen> createState() => _ScheduleClassScreenState();
}

class _ScheduleClassScreenState extends ConsumerState<ScheduleClassScreen> {
  final _room = TextEditingController();
  CourseOption? _course;
  String? _year;
  String? _section; // null = whole year
  late DateTime _date;
  TimeOfDay? _start;
  TimeOfDay? _end;
  bool _submitting = false;
  bool _triedSubmit = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _room.dispose();
    super.dispose();
  }

  String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  int _mins(TimeOfDay t) => t.hour * 60 + t.minute;

  String? get _timeError {
    if (_start == null || _end == null) return null;
    if (_mins(_end!) <= _mins(_start!)) return 'End time must be after the start time.';
    return null;
  }

  bool get _valid =>
      _course != null && _year != null && _start != null && _end != null && _timeError == null && _room.text.trim().isNotEmpty;

  Future<void> _pickCourse(List<CourseOption> courses) async {
    final picked = await showModalBottomSheet<CourseOption>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CoursePicker(courses: courses, selected: _course),
    );
    if (picked != null) setState(() => _course = picked);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: first,
      lastDate: first.add(const Duration(days: 180)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime({required bool start}) async {
    final initial = start ? (_start ?? const TimeOfDay(hour: 9, minute: 0)) : (_end ?? _plusHour(_start) ?? const TimeOfDay(hour: 10, minute: 0));
    final t = await showTimePicker(context: context, initialTime: initial);
    if (t == null) return;
    setState(() {
      if (start) {
        _start = t;
        if (_end == null || _mins(_end!) <= _mins(t)) _end = _plusHour(t);
      } else {
        _end = t;
      }
    });
  }

  TimeOfDay? _plusHour(TimeOfDay? t) {
    if (t == null) return null;
    final m = (_mins(t) + 60).clamp(0, 23 * 60 + 59);
    return TimeOfDay(hour: m ~/ 60, minute: m % 60);
  }

  Future<void> _submit() async {
    setState(() {
      _triedSubmit = true;
      _serverError = null;
    });
    if (!_valid) return;
    setState(() => _submitting = true);
    try {
      final lecture = await ref.read(professorRepositoryProvider).scheduleClass(
            courseId: _course!.id,
            targetYear: _year!,
            targetSection: _section,
            classDate: Fmt.ymd(_date),
            startTime: _hhmm(_start!),
            endTime: _hhmm(_end!),
            classroom: _room.text.trim(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Scheduled for ${lecture.audience}, ${Fmt.day(lecture.classDate)} at ${Fmt.time(lecture.startTime)}')),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _serverError = messageFrom(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = ref.watch(courseOptionsProvider);
    final years = ref.watch(yearGroupsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Schedule class')),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          padding: const EdgeInsets.fromLTRB(kGutter, 12, kGutter, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_serverError != null) ...[
                _ErrorBanner(_serverError!),
                const SizedBox(height: 10),
              ],
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Schedule class'),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(kGutter, 4, kGutter, 24),
        children: [
          const _FieldLabel('Subject'),
          courses.when(
            loading: () => const _PickerField(text: 'Loading subjects…', enabled: false),
            error: (e, _) => _RetryRow(message: messageFrom(e), onRetry: () => ref.invalidate(courseOptionsProvider)),
            data: (list) => _PickerField(
              text: _course == null ? 'Choose a subject' : '${_course!.code} · ${_course!.name}',
              placeholder: _course == null,
              error: _triedSubmit && _course == null ? 'Choose a subject.' : null,
              icon: Icons.unfold_more,
              onTap: () => _pickCourse(list),
            ),
          ),
          const _FieldLabel('Class for'),
          years.when(
            loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => _RetryRow(message: messageFrom(e), onRetry: () => ref.invalidate(yearGroupsProvider)),
            data: (groups) => _YearPicker(
              groups: groups,
              year: _year,
              section: _section,
              showError: _triedSubmit && _year == null,
              onYear: (y) => setState(() {
                _year = y;
                _section = null;
              }),
              onSection: (s) => setState(() => _section = s),
            ),
          ),
          const _FieldLabel('Date and time'),
          _PickerField(
            text: Fmt.longDay(Fmt.ymd(_date)),
            icon: Icons.calendar_today_outlined,
            onTap: _pickDate,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _PickerField(
                  label: 'Starts',
                  text: _start == null ? 'Select' : Fmt.time(_hhmm(_start!)),
                  placeholder: _start == null,
                  error: _triedSubmit && _start == null ? 'Required' : null,
                  icon: Icons.schedule,
                  onTap: () => _pickTime(start: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PickerField(
                  label: 'Ends',
                  text: _end == null ? 'Select' : Fmt.time(_hhmm(_end!)),
                  placeholder: _end == null,
                  error: _triedSubmit && _end == null ? 'Required' : null,
                  icon: Icons.schedule,
                  onTap: () => _pickTime(start: false),
                ),
              ),
            ],
          ),
          if (_timeError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(_timeError!, style: AppText.small.copyWith(color: AppColors.absent)),
            ),
          const _FieldLabel('Room'),
          TextField(
            controller: _room,
            maxLength: 60,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'e.g. Lab 2, Room 204',
              counterText: '',
              errorText: _triedSubmit && _room.text.trim().isEmpty ? 'Enter the room.' : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 20, 2, 8),
        child: Text(text, style: AppText.sectionLabel),
      );
}

/// Looks like a text field, opens a picker.
class _PickerField extends StatelessWidget {
  final String? label;
  final String text;
  final bool placeholder;
  final bool enabled;
  final String? error;
  final IconData? icon;
  final VoidCallback? onTap;

  const _PickerField({
    this.label,
    required this.text,
    this.placeholder = false,
    this.enabled = true,
    this.error,
    this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      child: InputDecorator(
        isEmpty: false,
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          suffixIcon: icon == null ? null : Icon(icon, size: 20, color: AppColors.inkMuted),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: placeholder || !enabled ? AppText.body.copyWith(color: AppColors.inkFaint) : AppText.body,
        ),
      ),
    );
  }
}

class _YearPicker extends StatelessWidget {
  final List<YearGroup> groups;
  final String? year;
  final String? section;
  final bool showError;
  final ValueChanged<String> onYear;
  final ValueChanged<String?> onSection;

  const _YearPicker({
    required this.groups,
    required this.year,
    required this.section,
    required this.showError,
    required this.onYear,
    required this.onSection,
  });

  @override
  Widget build(BuildContext context) {
    final selected = groups.where((g) => g.year == year).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.6,
          children: [
            for (final g in groups)
              _YearTile(
                year: g.year,
                count: g.studentCount,
                selected: g.year == year,
                onTap: () => onYear(g.year),
              ),
          ],
        ),
        if (showError)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text('Choose the year this class is for.', style: AppText.small.copyWith(color: AppColors.absent)),
          ),
        if (selected != null && selected.sections.length > 1) ...[
          const SizedBox(height: 14),
          const Text('Section', style: AppText.label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text('Whole year · ${selected.studentCount}'),
                selected: section == null,
                onSelected: (_) => onSection(null),
              ),
              for (final s in selected.sections)
                ChoiceChip(
                  label: Text('Section ${s.section} · ${s.studentCount}'),
                  selected: section == s.section,
                  onSelected: (_) => onSection(s.section),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _YearTile extends StatelessWidget {
  final String year;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _YearTile({required this.year, required this.count, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.brandTint : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          side: BorderSide(color: selected ? AppColors.brand : AppColors.lineStrong, width: selected ? 1.6 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(year, style: AppText.heading.copyWith(color: selected ? AppColors.brand : AppColors.ink)),
                Text(count == 0 ? 'No students yet' : count == 1 ? '1 student' : '$count students', style: AppText.small),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CoursePicker extends StatefulWidget {
  final List<CourseOption> courses;
  final CourseOption? selected;
  const _CoursePicker({required this.courses, this.selected});

  @override
  State<_CoursePicker> createState() => _CoursePickerState();
}

class _CoursePickerState extends State<_CoursePicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final list = widget.courses
        .where((c) => q.isEmpty || c.name.toLowerCase().contains(q) || c.code.toLowerCase().contains(q))
        .toList();
    final mine = list.where((c) => c.assigned).toList();
    final rest = list.where((c) => !c.assigned).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, controller) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 8),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _q = v.trim()),
              decoration: const InputDecoration(
                hintText: 'Search by name or code',
                prefixIcon: Icon(Icons.search, size: 20),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const MessageView(icon: Icons.search_off, title: 'No matching subjects', compact: true)
                : ListView(
                    controller: controller,
                    children: [
                      if (mine.isNotEmpty) ...[
                        const Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 4), child: Text('Your subjects', style: AppText.sectionLabel)),
                        for (final c in mine) _tile(c),
                      ],
                      if (rest.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                          child: Text(mine.isEmpty ? 'All subjects' : 'Other subjects', style: AppText.sectionLabel),
                        ),
                        for (final c in rest) _tile(c),
                      ],
                      const SizedBox(height: 16),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tile(CourseOption c) {
    final sel = widget.selected?.id == c.id;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      title: Text(c.name, style: AppText.body),
      subtitle: Text([c.code, if (c.year != null) c.year!].join(' · '), style: AppText.small),
      trailing: sel ? const Icon(Icons.check, color: AppColors.brand) : null,
      onTap: () => Navigator.pop(context, c),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String text;
  const _ErrorBanner(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.absentTint, borderRadius: BorderRadius.circular(AppTheme.controlRadius)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 20, color: AppColors.absent),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.bodyMuted.copyWith(color: AppColors.ink))),
        ],
      ),
    );
  }
}

class _RetryRow extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _RetryRow({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(message, style: AppText.bodyMuted)),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }
}
