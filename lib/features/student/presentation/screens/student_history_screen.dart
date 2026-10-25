import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../../../utils/app_constants.dart';
import '../../../../widgets/status_badge.dart';
import '../providers/student_provider.dart';

class StudentHistoryScreen extends ConsumerStatefulWidget {
  const StudentHistoryScreen({super.key});

  @override
  ConsumerState<StudentHistoryScreen> createState() => _StudentHistoryScreenState();
}

class _StudentHistoryScreenState extends ConsumerState<StudentHistoryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _summary = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final repo = ref.read(studentRepositoryProvider);
    final history = await repo.getAttendanceHistory();
    final summary = await repo.getAttendanceSummary();

    if (mounted) {
      setState(() {
        _history = history;
        _summary = summary;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Attendance History', style: AppTextStyles.headlineMedium),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(text: 'By Subject'),
            Tab(text: 'All Records'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: By Subject
                _buildSubjectTab(),
                // Tab 2: All Records
                _buildRecordsTab(),
              ],
            ),
    );
  }

  Widget _buildSubjectTab() {
    if (_summary.isEmpty) {
      return Center(
        child: Text('No enrolled subjects found', style: AppTextStyles.bodyMedium),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppConstants.pagePaddingH),
      itemCount: _summary.length,
      itemBuilder: (_, i) {
        final item = _summary[i];
        final percent = item['percent'] as int? ?? 100;
        final isBelow = item['isBelowThreshold'] as bool? ?? false;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppConstants.radiusXL),
            border: Border.all(color: isBelow ? AppColors.errorLight : AppColors.border),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowCard,
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item['name'] ?? '', style: AppTextStyles.titleMedium),
                        Text(item['code'] ?? '', style: AppTextStyles.caption),
                      ],
                    ),
                  ),
                  Text(
                    '$percent%',
                    style: AppTextStyles.headlineMedium.copyWith(
                      color: isBelow ? AppColors.error : AppColors.success,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (percent / 100.0).clamp(0.0, 1.0),
                  backgroundColor: AppColors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isBelow ? AppColors.error : AppColors.success,
                  ),
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${item['attended']}/${item['total']} classes attended',
                    style: AppTextStyles.caption,
                  ),
                  if (isBelow)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.errorLight,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '⚠️ Below 75% threshold',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecordsTab() {
    if (_history.isEmpty) {
      return Center(
        child: Text('No attendance records yet', style: AppTextStyles.bodyMedium),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppConstants.pagePaddingH),
      itemCount: _history.length,
      itemBuilder: (_, i) {
        final record = _history[i];
        final date = record['date'] != null
            ? record['date'].toString().split('T')[0]
            : 'Recent';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppConstants.radiusLG),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(record['courseName'] ?? '', style: AppTextStyles.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      '$date • ${record['startTime']} - ${record['endTime']}',
                      style: AppTextStyles.caption,
                    ),
                    if (record['distance'] != null)
                      Text(
                        'Distance: ${record['distance']}m • Accuracy: ${record['accuracy']}m',
                        style: AppTextStyles.caption.copyWith(color: AppColors.textTertiary),
                      ),
                    if (record['rejectionReason'] != null)
                      Text(
                        'Reason: ${record['rejectionReason']}',
                        style: AppTextStyles.caption.copyWith(color: AppColors.error),
                      ),
                  ],
                ),
              ),
              StatusBadge(status: record['status'] ?? 'PENDING'),
            ],
          ),
        );
      },
    );
  }
}
