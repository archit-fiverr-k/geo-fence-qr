import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../theme/components.dart';
import '../../domain/professor_lecture_model.dart';
import '../providers/professor_provider.dart';

enum _Filter { all, present, absent }

/// Everyone the class was for, present or absent.
class ClassRegisterScreen extends ConsumerStatefulWidget {
  final String lectureId;
  const ClassRegisterScreen({super.key, required this.lectureId});

  @override
  ConsumerState<ClassRegisterScreen> createState() => _ClassRegisterScreenState();
}

class _ClassRegisterScreenState extends ConsumerState<ClassRegisterScreen> {
  _Filter _filter = _Filter.all;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final register = ref.watch(classRegisterProvider(widget.lectureId));

    return Scaffold(
      appBar: AppBar(title: const Text('Register')),
      body: register.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(children: [
          MessageView(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load the register',
            message: messageFrom(e),
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(classRegisterProvider(widget.lectureId)),
          ),
        ]),
        data: (r) => _content(r),
      ),
    );
  }

  Widget _content(ClassRegister r) {
    final l = r.lecture;
    final absent = r.eligibleCount - r.presentCount;
    final q = _q.toLowerCase();
    final rows = r.roster.where((e) {
      if (_filter == _Filter.present && !e.present) return false;
      if (_filter == _Filter.absent && e.present) return false;
      return q.isEmpty || e.fullName.toLowerCase().contains(q) || e.rollNumber.toLowerCase().contains(q);
    }).toList();

    return RefreshIndicator(
      onRefresh: () => ref.refresh(classRegisterProvider(widget.lectureId).future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.courseName, style: AppText.pageTitle),
                const SizedBox(height: 4),
                Text(
                  '${l.courseCode} · ${l.audience}\n${Fmt.longDay(l.classDate)}, ${Fmt.range(l.startTime, l.endTime)}'
                  '${l.classroom.isEmpty ? '' : ' · ${l.classroom}'}',
                  style: AppText.bodyMuted,
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text('All ${r.eligibleCount}'),
                selected: _filter == _Filter.all,
                onSelected: (_) => setState(() => _filter = _Filter.all),
              ),
              ChoiceChip(
                label: Text('Present ${r.presentCount}'),
                selected: _filter == _Filter.present,
                onSelected: (_) => setState(() => _filter = _Filter.present),
              ),
              ChoiceChip(
                label: Text('Absent $absent'),
                selected: _filter == _Filter.absent,
                onSelected: (_) => setState(() => _filter = _Filter.absent),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) => setState(() => _q = v.trim()),
            decoration: const InputDecoration(
              hintText: 'Search name or roll number',
              prefixIcon: Icon(Icons.search, size: 20),
            ),
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            const MessageView(icon: Icons.person_search_outlined, title: 'No students match', compact: true)
          else
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const Divider(),
                    _RegisterRow(entry: rows[i]),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RegisterRow extends StatelessWidget {
  final RosterEntry entry;
  const _RegisterRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          SizedBox(width: 92, child: Text(entry.rollNumber, style: AppText.mono.copyWith(fontSize: 13))),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.fullName, style: AppText.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (entry.present && entry.markedAt != null)
                  Text('Marked ${Fmt.clock(entry.markedAt)}', style: AppText.small),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusTag(entry.present ? 'Present' : 'Absent', tone: entry.present ? Tone.present : Tone.absent),
        ],
      ),
    );
  }
}
