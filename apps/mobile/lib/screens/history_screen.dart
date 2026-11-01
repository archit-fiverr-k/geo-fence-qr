import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/app_constants.dart';
import '../models/dummy_data.dart';
import '../widgets/status_badge.dart';
import '../widgets/custom_text_field.dart';

/// Attendance history screen with search and date filter
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'All';

  final _filters = ['All', 'Present', 'Absent', 'Late'];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _filteredHistory {
    return DummyData.attendanceHistory.where((item) {
      final matchesSearch = _searchQuery.isEmpty ||
          (item['subject'] as String)
              .toLowerCase()
              .contains(_searchQuery.toLowerCase()) ||
          (item['code'] as String)
              .toLowerCase()
              .contains(_searchQuery.toLowerCase());
      final matchesFilter = _selectedFilter == 'All' ||
          (item['status'] as String).toLowerCase() ==
              _selectedFilter.toLowerCase();
      return matchesSearch && matchesFilter;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // ── App bar ──────────────────────────────────────────────────
            _HistoryAppBar(),

            // ── Stats summary ────────────────────────────────────────────
            _StatsSummaryRow()
                .animate()
                .fadeIn(delay: 200.ms, duration: 400.ms),

            const SizedBox(height: 16),

            // ── Search bar ───────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppConstants.pagePaddingH),
              child: SearchTextField(
                hint: 'Search subjects...',
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            )
                .animate()
                .fadeIn(delay: 300.ms, duration: 400.ms),

            const SizedBox(height: 12),

            // ── Filter chips ─────────────────────────────────────────────
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.pagePaddingH),
                itemCount: _filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final f = _filters[i];
                  final selected = f == _selectedFilter;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedFilter = f),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primary
                            : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected
                              ? AppColors.primary
                              : AppColors.border,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: AppColors.primary.withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                )
                              ]
                            : null,
                      ),
                      child: Text(
                        f,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: selected
                              ? Colors.white
                              : AppColors.textSecondary,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                },
              ),
            )
                .animate()
                .fadeIn(delay: 350.ms, duration: 400.ms),

            const SizedBox(height: 16),

            // ── Tab bar ──────────────────────────────────────────────────
            Container(
              margin: const EdgeInsets.symmetric(
                  horizontal: AppConstants.pagePaddingH),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: TabBar(
                controller: _tabCtrl,
                indicator: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: Colors.white,
                unselectedLabelColor: AppColors.textSecondary,
                labelStyle: AppTextStyles.labelLarge,
                unselectedLabelStyle: AppTextStyles.labelMedium,
                dividerColor: Colors.transparent,
                tabs: const [
                  Tab(text: 'By Date'),
                  Tab(text: 'By Subject'),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── List ─────────────────────────────────────────────────────
            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  _ByDateList(items: _filteredHistory),
                  _BySubjectList(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryAppBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppConstants.pagePaddingH, 16, AppConstants.pagePaddingH, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(Icons.arrow_back_rounded,
                  color: AppColors.textPrimary, size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Attendance History',
                    style: AppTextStyles.headlineMedium),
                Text('May 2026', style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(Icons.calendar_month_rounded,
                color: AppColors.primary, size: 20),
          ),
        ],
      ),
    );
  }
}

class _StatsSummaryRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(
          horizontal: AppConstants.pagePaddingH),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppColors.primaryGradient,
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(AppConstants.radiusXL),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _SummaryItem(value: '160', label: 'Attended', color: Colors.white),
          _Divider(),
          _SummaryItem(value: '20', label: 'Absent', color: Colors.white),
          _Divider(),
          _SummaryItem(value: '89%', label: 'Overall', color: Colors.white),
          _Divider(),
          _SummaryItem(value: '180', label: 'Total', color: Colors.white),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: AppTextStyles.headlineMedium.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: color.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 32,
      color: Colors.white.withOpacity(0.25),
    );
  }
}

class _ByDateList extends StatelessWidget {
  const _ByDateList({required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_off_rounded,
                size: 48, color: AppColors.textTertiary),
            const SizedBox(height: 12),
            Text('No records found', style: AppTextStyles.bodyMedium),
          ],
        ),
      );
    }

    // Group by date
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in items) {
      final date = item['date'] as String;
      grouped.putIfAbsent(date, () => []).add(item);
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.pagePaddingH),
      itemCount: grouped.length,
      itemBuilder: (_, i) {
        final date = grouped.keys.elementAt(i);
        final dayItems = grouped[date]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(date,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  )),
            ),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius:
                    BorderRadius.circular(AppConstants.radiusXL),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadowCard,
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: List.generate(dayItems.length, (j) {
                  final item = dayItems[j];
                  final isLast = j == dayItems.length - 1;
                  return _HistoryListItem(
                      item: item, showDivider: !isLast);
                }),
              ),
            ),
            const SizedBox(height: 12),
          ],
        )
            .animate()
            .fadeIn(delay: Duration(milliseconds: i * 80), duration: 400.ms)
            .slideY(begin: 0.1, end: 0);
      },
    );
  }
}

class _HistoryListItem extends StatelessWidget {
  const _HistoryListItem({
    required this.item,
    required this.showDivider,
  });

  final Map<String, dynamic> item;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.menu_book_rounded,
                    color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item['subject'] as String,
                        style: AppTextStyles.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${item['code']} • ${item['time']}',
                      style: AppTextStyles.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 11, color: AppColors.textTertiary),
                        const SizedBox(width: 2),
                        Text(
                          item['location'] as String,
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              StatusBadge(status: item['status'] as String),
            ],
          ),
        ),
        if (showDivider)
          const Divider(
              height: 1, indent: 70, endIndent: 16, color: AppColors.divider),
      ],
    );
  }
}

class _BySubjectList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.pagePaddingH),
      itemCount: DummyData.subjects.length,
      itemBuilder: (_, i) {
        final subject = DummyData.subjects[i];
        final percent = (subject['percent'] as int) / 100.0;
        final isLow = (subject['percent'] as int) < 75;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppConstants.radiusXL),
            border: Border.all(
              color: isLow
                  ? AppColors.errorLight
                  : AppColors.border,
            ),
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
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isLow
                          ? AppColors.errorLight
                          : AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: isLow ? AppColors.error : AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(subject['name'] as String,
                            style: AppTextStyles.titleMedium),
                        Text(subject['code'] as String,
                            style: AppTextStyles.bodySmall),
                      ],
                    ),
                  ),
                  Text(
                    '${subject['percent']}%',
                    style: AppTextStyles.headlineSmall.copyWith(
                      color: isLow ? AppColors.error : AppColors.success,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: percent,
                        backgroundColor: AppColors.border,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isLow ? AppColors.error : AppColors.success,
                        ),
                        minHeight: 6,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${subject['attended']}/${subject['total']} classes',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              if (isLow) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.errorLight,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '⚠️ Below 75% attendance threshold',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        )
            .animate()
            .fadeIn(delay: Duration(milliseconds: i * 80), duration: 400.ms)
            .slideY(begin: 0.1, end: 0);
      },
    );
  }
}
