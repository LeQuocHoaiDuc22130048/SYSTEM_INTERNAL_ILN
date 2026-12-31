import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/app_permission.dart';
import '../models/attendance.dart';
import '../theme/app_colors.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';
import '../utils/backend_data_provider.dart';
import '../widgets/modal_top_bar.dart';

enum _DetailViewMode { calendar, list }

enum _DayFilter { all, late, absent, overtime, fieldWork, manual, holiday }

class EmployeeMonthlyDetailPage extends StatefulWidget {
  final String employeeId;
  final String employeeName;
  final String employeeCode;
  final String department;
  final int initialYear;
  final int initialMonth;

  const EmployeeMonthlyDetailPage({
    super.key,
    required this.employeeId,
    required this.employeeName,
    this.employeeCode = '',
    this.department = '',
    required this.initialYear,
    required this.initialMonth,
  });

  @override
  State<EmployeeMonthlyDetailPage> createState() =>
      _EmployeeMonthlyDetailPageState();
}

class _EmployeeMonthlyDetailPageState extends State<EmployeeMonthlyDetailPage> {
  late int _year;
  late int _month;
  bool _loading = true;
  String? _error;
  EmployeeHistoryData? _history;
  _DetailViewMode _viewMode = _DetailViewMode.calendar;
  _DayFilter _dayFilter = _DayFilter.all;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear;
    _month = widget.initialMonth;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadHistory();
    });
  }

  Future<void> _loadHistory() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context
          .read<BackendDataProvider>()
          .fetchEmployeeMonthlyLogs(
            widget.employeeId,
            year: _year,
            month: _month,
          );
      if (!mounted) return;
      setState(() {
        _history = data;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải chi tiết chấm công tháng $_month/$_year.';
        _loading = false;
      });
    }
  }

  void _changeMonth(int delta) {
    var nextMonth = _month + delta;
    var nextYear = _year;
    if (nextMonth < 1) {
      nextMonth = 12;
      nextYear--;
    } else if (nextMonth > 12) {
      nextMonth = 1;
      nextYear++;
    }
    setState(() {
      _month = nextMonth;
      _year = nextYear;
      _dayFilter = _DayFilter.all;
    });
    _loadHistory();
  }

  List<DailyHistoryLog> get _filteredDays {
    final days = _history?.days ?? const <DailyHistoryLog>[];
    return days.where((day) {
      switch (_dayFilter) {
        case _DayFilter.all:
          return true;
        case _DayFilter.late:
          return day.status == 'LATE';
        case _DayFilter.absent:
          return day.status == 'ABSENT';
        case _DayFilter.overtime:
          return day.status == 'OVERTIME' || day.overtimeHours > 0;
        case _DayFilter.fieldWork:
          return day.status == 'FIELD_WORK';
        case _DayFilter.manual:
          return day.events.any((e) => e.method.toUpperCase() == 'MANUAL');
        case _DayFilter.holiday:
          return day.status == 'HOLIDAY' ||
              (day.holidayName != null && day.holidayName!.isNotEmpty);
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final canEditAttendance =
        auth.can(AppPermission.updateAttendanceRecords) ||
        auth.can(AppPermission.createAttendanceRecords);
    final displayName =
        (_history?.employeeName.isNotEmpty ?? false)
        ? _history!.employeeName
        : widget.employeeName;
    final displayDept =
        (_history?.department.isNotEmpty ?? false)
        ? _history!.department
        : widget.department;

    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_hasChanges);
        }
      },
      child: Scaffold(
        backgroundColor: isDark
            ? AppColors.backgroundDark
            : AppColors.backgroundLight,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Quay lại',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(_hasChanges),
          ),
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (widget.employeeCode.isNotEmpty || displayDept.isNotEmpty)
                Text(
                  [
                    if (widget.employeeCode.isNotEmpty) widget.employeeCode,
                    if (displayDept.isNotEmpty) displayDept,
                  ].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Tải lại',
              onPressed: _loading ? null : _loadHistory,
              icon: const Icon(Icons.refresh_rounded, size: 20),
            ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _loadHistory,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                _buildMonthBar(isDark),
                const SizedBox(height: 12),
                if (_loading && _history == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 64),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null && _history == null)
                  _buildErrorCard(isDark, _error!)
                else if (_history != null) ...[
                  if (_error != null) ...[
                    _buildInlineWarning(isDark, _error!),
                    const SizedBox(height: 10),
                  ],
                  _buildSummaryCard(isDark, _history!),
                  const SizedBox(height: 12),
                  _buildViewModeToggle(isDark),
                  const SizedBox(height: 12),
                  if (_viewMode == _DetailViewMode.calendar)
                    _buildCalendarView(
                      isDark,
                      _history!,
                      canEditAttendance: canEditAttendance,
                    )
                  else
                    _buildListView(
                      isDark,
                      canEditAttendance: canEditAttendance,
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthBar(bool isDark) {
    final now = DateTime.now();
    final isCurrentMonth = _year == now.year && _month == now.month;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('detail-prev-month'),
            tooltip: 'Tháng trước',
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeMonth(-1),
            icon: const Icon(LucideIcons.chevronLeft, size: 18),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Tháng ${_month.toString().padLeft(2, '0')}/$_year',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isCurrentMonth
                        ? AppColors.primary
                        : (isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight),
                  ),
                ),
                if (_history?.shiftName != null &&
                    _history!.shiftName!.isNotEmpty)
                  Text(
                    _history!.shiftName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('detail-next-month'),
            tooltip: 'Tháng sau',
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeMonth(1),
            icon: const Icon(LucideIcons.chevronRight, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(bool isDark, EmployeeHistoryData data) {
    final s = data.summary;
    final items = [
      (
        label: 'Ngày công',
        value: _formatNumber(s.workDays),
        color: const Color(0xFF10B981),
        icon: LucideIcons.calendarCheck,
      ),
      (
        label: 'Tổng giờ',
        value: '${s.totalHours.toStringAsFixed(1)}h',
        color: const Color(0xFF2563EB),
        icon: LucideIcons.clock,
      ),
      (
        label: 'Tăng ca',
        value: '${s.overtimeHours.toStringAsFixed(1)}h',
        color: const Color(0xFF8B5CF6),
        icon: LucideIcons.zap,
      ),
      (
        label: 'Đi muộn',
        value: '${s.lateCount}',
        color: const Color(0xFFEA580C),
        icon: LucideIcons.clockAlert,
      ),
      (
        label: 'Vắng KP',
        value: '${s.absentDays}',
        color: const Color(0xFFEF4444),
        icon: LucideIcons.circleAlert,
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 520;
          if (isWide) {
            return Row(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  Expanded(child: _buildStatTile(isDark, items[i])),
                  if (i < items.length - 1) const SizedBox(width: 8),
                ],
              ],
            );
          }
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildStatTile(isDark, items[0])),
                  const SizedBox(width: 8),
                  Expanded(child: _buildStatTile(isDark, items[1])),
                  const SizedBox(width: 8),
                  Expanded(child: _buildStatTile(isDark, items[2])),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _buildStatTile(isDark, items[3])),
                  const SizedBox(width: 8),
                  Expanded(child: _buildStatTile(isDark, items[4])),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatTile(
    bool isDark,
    ({String label, String value, Color color, IconData icon}) item,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: item.color.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: item.color.withValues(alpha: isDark ? 0.3 : 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(item.icon, size: 13, color: item.color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              item.value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : item.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewModeToggle(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _modeButton(
              key: const ValueKey('detail-mode-calendar'),
              icon: LucideIcons.calendarDays,
              label: 'Lịch tháng',
              selected: _viewMode == _DetailViewMode.calendar,
              isDark: isDark,
              onTap: () => setState(() => _viewMode = _DetailViewMode.calendar),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _modeButton(
              key: const ValueKey('detail-mode-list'),
              icon: LucideIcons.list,
              label: 'Danh sách ngày',
              selected: _viewMode == _DetailViewMode.list,
              isDark: isDark,
              onTap: () => setState(() => _viewMode = _DetailViewMode.list),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeButton({
    required Key key,
    required IconData icon,
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? AppColors.primary : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected && !isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected
                  ? (isDark ? Colors.white : AppColors.primary)
                  : (isDark
                        ? AppColors.textSecondaryDark
                        : const Color(0xFF64748B)),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected
                      ? (isDark ? Colors.white : AppColors.primary)
                      : (isDark
                            ? AppColors.textSecondaryDark
                            : const Color(0xFF64748B)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarView(
    bool isDark,
    EmployeeHistoryData data, {
    required bool canEditAttendance,
  }) {
    final daysInMonth = DateTime(_year, _month + 1, 0).day;
    final firstWeekday = DateTime(_year, _month, 1).weekday; // 1 = Mon .. 7 = Sun
    final leadingSpacers = firstWeekday - 1;
    final dayByNumber = <int, DailyHistoryLog>{
      for (final d in data.days) d.day: d,
    };
    final now = DateTime.now();
    final isCurrentMonth = _year == now.year && _month == now.month;

    final cells = <int?>[
      for (var i = 0; i < leadingSpacers; i++) null,
      for (var d = 1; d <= daysInMonth; d++) d,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    const weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: weekdays.map((w) {
              final isWeekend = w == 'T7' || w == 'CN';
              return Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      w,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isWeekend
                            ? const Color(0xFFEF4444)
                            : (isDark
                                  ? AppColors.textSecondaryDark
                                  : const Color(0xFF64748B)),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cells.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 5,
              mainAxisSpacing: 5,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (context, index) {
              final dayNum = cells[index];
              if (dayNum == null) {
                return const SizedBox.shrink();
              }
              final dayLog = dayByNumber[dayNum];
              final status = dayLog?.status ?? 'FUTURE';
              final style = _detailStatusStyle(status, isDark);
              final isToday = isCurrentMonth && dayNum == now.day;

              return InkWell(
                key: ValueKey('calendar-day-$dayNum'),
                borderRadius: BorderRadius.circular(10),
                onTap: dayLog == null
                    ? null
                    : () => _showDayDetailSheet(
                        dayLog,
                        isDark: isDark,
                        canEditAttendance: canEditAttendance,
                      ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: style.bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isToday ? AppColors.primary : style.border,
                      width: isToday ? 1.8 : 1.0,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isToday
                              ? AppColors.primary
                              : (status == 'FUTURE'
                                    ? (isDark
                                          ? AppColors.textSecondaryDark
                                          : const Color(0xFF94A3B8))
                                    : style.fg),
                        ),
                      ),
                      if (dayLog != null && dayLog.hasCheckIn)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            dayLog.checkIn!,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: style.fg,
                            ),
                          ),
                        )
                      else if (status != 'FUTURE')
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: style.fg,
                            shape: BoxShape.circle,
                          ),
                        )
                      else
                        const SizedBox(height: 6),
                      if (dayLog != null && dayLog.hasCheckOut)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            dayLog.checkOut!,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : const Color(0xFF475569),
                            ),
                          ),
                        )
                      else
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _shortCalendarTag(status),
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w600,
                              color: style.fg,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            'Chạm vào từng ngày để xem giờ vào/ra, nhật ký quét và chỉnh sửa.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListView(bool isDark, {required bool canEditAttendance}) {
    final days = _filteredDays;
    final now = DateTime.now();
    final isCurrentMonth = _year == now.year && _month == now.month;

    const filters = [
      (_DayFilter.all, 'Tất cả'),
      (_DayFilter.late, 'Đi muộn'),
      (_DayFilter.absent, 'Vắng KP'),
      (_DayFilter.overtime, 'Tăng ca'),
      (_DayFilter.fieldWork, 'Công trình'),
      (_DayFilter.manual, 'Thủ công'),
      (_DayFilter.holiday, 'Lễ / CN'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: filters.map((entry) {
              final selected = _dayFilter == entry.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  key: ValueKey('detail-filter-${entry.$1.name}'),
                  label: Text(entry.$2),
                  selected: selected,
                  onSelected: (_) => setState(() => _dayFilter = entry.$1),
                  visualDensity: VisualDensity.compact,
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        if (days.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
            ),
            child: Center(
              child: Text(
                'Không có ngày phù hợp bộ lọc.',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
            ),
            child: Column(
              children: [
                for (var i = 0; i < days.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      color: isDark
                          ? AppColors.borderDark
                          : AppColors.borderLight,
                    ),
                  _buildDayRow(
                    days[i],
                    isDark: isDark,
                    isToday: isCurrentMonth && days[i].day == now.day,
                    canEditAttendance: canEditAttendance,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildDayRow(
    DailyHistoryLog dayLog, {
    required bool isDark,
    required bool isToday,
    required bool canEditAttendance,
  }) {
    final style = _detailStatusStyle(dayLog.status, isDark);
    final hasManual = dayLog.events.any(
      (e) => e.method.toUpperCase() == 'MANUAL',
    );

    return InkWell(
      onTap: () => _showDayDetailSheet(
        dayLog,
        isDark: isDark,
        canEditAttendance: canEditAttendance,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 48,
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                color: isToday
                    ? AppColors.primary.withValues(alpha: 0.14)
                    : (isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF8FAFC)),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isToday
                      ? AppColors.primary
                      : (isDark
                            ? AppColors.borderDark
                            : const Color(0xFFE2E8F0)),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    dayLog.dow.isEmpty ? 'NG' : dayLog.dow,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isToday
                          ? AppColors.primary
                          : (isDark
                                ? AppColors.textSecondaryDark
                                : const Color(0xFF64748B)),
                    ),
                  ),
                  Text(
                    dayLog.day.toString().padLeft(2, '0'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: isToday
                          ? AppColors.primary
                          : (isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (dayLog.hasCheckIn || dayLog.hasCheckOut) ...[
                        Text(
                          'Vào: ${dayLog.checkIn ?? '--:--'}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight,
                          ),
                        ),
                        Text(
                          'Ra: ${dayLog.checkOut ?? '--:--'}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight,
                          ),
                        ),
                      ] else
                        Text(
                          dayLog.holidayName != null &&
                                  dayLog.holidayName!.isNotEmpty
                              ? 'Nghỉ lễ: ${dayLog.holidayName}'
                              : dayLog.statusLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontStyle: FontStyle.italic,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondaryLight,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (dayLog.workDays > 0)
                        _miniMetaChip(
                          '${_formatNumber(dayLog.workDays)} công',
                          const Color(0xFF10B981),
                          isDark,
                        ),
                      if (dayLog.totalHours > 0)
                        _miniMetaChip(
                          '${dayLog.totalHours.toStringAsFixed(1)}h',
                          const Color(0xFF2563EB),
                          isDark,
                        ),
                      if (dayLog.overtimeHours > 0)
                        _miniMetaChip(
                          '+${dayLog.overtimeHours.toStringAsFixed(1)}h OT',
                          const Color(0xFF8B5CF6),
                          isDark,
                        ),
                      if (hasManual)
                        _miniMetaChip(
                          'Thủ công',
                          const Color(0xFF64748B),
                          isDark,
                        ),
                    ],
                  ),
                  if (dayLog.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      dayLog.note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: style.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: style.border),
              ),
              child: Text(
                dayLog.statusLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: style.fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniMetaChip(String text, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white : color,
        ),
      ),
    );
  }

  Future<void> _showDayDetailSheet(
    DailyHistoryLog dayLog, {
    required bool isDark,
    required bool canEditAttendance,
  }) async {
    final style = _detailStatusStyle(dayLog.status, isDark);
    final shiftStart =
        dayLog.shiftStart ??
        _history?.shiftStart ??
        _history?.scheduleConfig?.morningStart ??
        '08:30';
    final shiftEnd =
        dayLog.shiftEnd ??
        _history?.shiftEnd ??
        _history?.scheduleConfig?.afternoonEnd ??
        '17:30';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ModalTopBar(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${dayLog.dow}, ${_formatDateVi(dayLog.date)}',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Ca làm việc: $shiftStart - $shiftEnd',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: style.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: style.border),
                      ),
                      child: Text(
                        dayLog.statusLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: style.fg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.backgroundDark
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? AppColors.borderDark
                          : AppColors.borderLight,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _metricCol(
                          isDark,
                          'Giờ vào',
                          dayLog.checkIn ?? '--:--',
                        ),
                      ),
                      _vDivider(isDark),
                      Expanded(
                        child: _metricCol(
                          isDark,
                          'Giờ ra',
                          dayLog.checkOut ?? '--:--',
                        ),
                      ),
                      _vDivider(isDark),
                      Expanded(
                        child: _metricCol(
                          isDark,
                          'Công / Giờ',
                          '${_formatNumber(dayLog.workDays)}c · ${dayLog.totalHours.toStringAsFixed(1)}h',
                        ),
                      ),
                    ],
                  ),
                ),
                if (dayLog.holidayName != null &&
                    dayLog.holidayName!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _infoBanner(
                    isDark,
                    icon: LucideIcons.sparkles,
                    color: const Color(0xFF2563EB),
                    text: 'Ngày lễ: ${dayLog.holidayName}',
                  ),
                ],
                if (dayLog.note.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _infoBanner(
                    isDark,
                    icon: LucideIcons.stickyNote,
                    color: const Color(0xFFD97706),
                    text: dayLog.note,
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Nhật ký quét trong ngày (${dayLog.events.length})',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                ),
                const SizedBox(height: 8),
                if (dayLog.events.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      dayLog.status == 'FIELD_WORK'
                          ? 'Đi công trình (tính đủ 1 công, không có lượt quét tại trụ sở).'
                          : 'Không ghi nhận lượt quét chấm công trong ngày này.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  )
                else
                  ...dayLog.events.map((event) {
                    final isIn =
                        event.type == 'IN' || event.type == 'CHECK_IN';
                    final isManual = event.method.toUpperCase() == 'MANUAL';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.backgroundDark
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark
                              ? AppColors.borderDark
                              : AppColors.borderLight,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isIn ? LucideIcons.logIn : LucideIcons.logOut,
                                size: 15,
                                color: isIn
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFF2563EB),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isIn ? 'VÀO' : 'RA',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isIn
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF2563EB),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                event.time,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.textPrimaryDark
                                      : AppColors.textPrimaryLight,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF334155)
                                      : const Color(0xFFE2E8F0),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isManual
                                      ? 'Thủ công'
                                      : 'Face ID · ${(event.confidence * 100).round()}%',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.textSecondaryDark
                                        : const Color(0xFF475569),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (event.note.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              'Ghi chú: ${event.note}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
                if (canEditAttendance && dayLog.status != 'FUTURE') ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey('detail-edit-day-button'),
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        _showEditAttendanceSheet(
                          dayLog,
                          isDark: isDark,
                          defaultShiftStart: shiftStart,
                          defaultShiftEnd: shiftEnd,
                        );
                      },
                      icon: const Icon(LucideIcons.squarePen, size: 16),
                      label: const Text('Chỉnh sửa bảng công ngày này'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showEditAttendanceSheet(
    DailyHistoryLog dayLog, {
    required bool isDark,
    required String defaultShiftStart,
    required String defaultShiftEnd,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EditAttendanceDaySheet(
        employeeId: widget.employeeId,
        employeeName: widget.employeeName,
        dayLog: dayLog,
        isDark: isDark,
        defaultShiftStart: defaultShiftStart,
        defaultShiftEnd: defaultShiftEnd,
      ),
    );
    if (saved == true && mounted) {
      _hasChanges = true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã lưu chỉnh sửa bảng công ngày ${_formatDateVi(dayLog.date)}',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      await _loadHistory();
    }
  }

  Widget _metricCol(bool isDark, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: isDark
                ? AppColors.textSecondaryDark
                : AppColors.textSecondaryLight,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
          ),
        ),
      ],
    );
  }

  Widget _vDivider(bool isDark) {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: isDark ? AppColors.borderDark : AppColors.borderLight,
    );
  }

  Widget _infoBanner(
    bool isDark, {
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimaryLight,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(bool isDark, String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.error),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _loadHistory,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineWarning(bool isDark, String message) {
    return _infoBanner(
      isDark,
      icon: LucideIcons.circleAlert,
      color: AppColors.error,
      text: message,
    );
  }

  static String _formatNumber(double val) {
    if (val % 1 == 0) return val.toInt().toString();
    return val.toStringAsFixed(val * 10 % 1 == 0 ? 1 : 2);
  }

  static String _formatDateVi(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length == 3) {
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
    return isoDate;
  }

  static String _shortCalendarTag(String status) {
    switch (status) {
      case 'PRESENT':
        return 'Đủ';
      case 'LATE':
        return 'Muộn';
      case 'OVERTIME':
        return 'OT';
      case 'HALF_DAY_MORNING':
        return 'Sáng';
      case 'HALF_DAY_AFTERNOON':
        return 'Chiều';
      case 'FIELD_WORK':
        return 'CT';
      case 'ABSENT':
        return 'Vắng';
      case 'HOLIDAY':
        return 'Nghỉ';
      default:
        return '';
    }
  }
}

({Color bg, Color fg, Color border}) _detailStatusStyle(
  String status,
  bool isDark,
) {
  switch (status) {
    case 'OVERTIME':
      return (
        bg: isDark
            ? const Color(0xFF8B5CF6).withValues(alpha: 0.2)
            : const Color(0xFFF3E8FF),
        fg: isDark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED),
        border: isDark
            ? const Color(0xFF8B5CF6).withValues(alpha: 0.45)
            : const Color(0xFFD8B4FE),
      );
    case 'PRESENT':
    case 'WORKING':
      return (
        bg: isDark
            ? const Color(0xFF10B981).withValues(alpha: 0.18)
            : const Color(0xFFECFDF5),
        fg: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
        border: isDark
            ? const Color(0xFF10B981).withValues(alpha: 0.4)
            : const Color(0xFFA7F3D0),
      );
    case 'LATE':
    case 'EARLY_LEAVE':
      return (
        bg: isDark
            ? const Color(0xFFEA580C).withValues(alpha: 0.18)
            : const Color(0xFFFFF7ED),
        fg: isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
        border: isDark
            ? const Color(0xFFFB923C).withValues(alpha: 0.4)
            : const Color(0xFFFED7AA),
      );
    case 'FIELD_WORK':
      return (
        bg: isDark
            ? const Color(0xFFD97706).withValues(alpha: 0.2)
            : const Color(0xFFFFFBEB),
        fg: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
        border: isDark
            ? const Color(0xFFFBBF24).withValues(alpha: 0.4)
            : const Color(0xFFFDE68A),
      );
    case 'HALF_DAY_MORNING':
    case 'HALF_DAY_AFTERNOON':
      return (
        bg: isDark
            ? const Color(0xFF2563EB).withValues(alpha: 0.2)
            : const Color(0xFFEFF6FF),
        fg: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
        border: isDark
            ? const Color(0xFF60A5FA).withValues(alpha: 0.4)
            : const Color(0xFFBFDBFE),
      );
    case 'ABSENT':
      return (
        bg: isDark
            ? const Color(0xFFEF4444).withValues(alpha: 0.18)
            : const Color(0xFFFEF2F2),
        fg: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
        border: isDark
            ? const Color(0xFFF87171).withValues(alpha: 0.4)
            : const Color(0xFFFECACA),
      );
    case 'FUTURE':
      return (
        bg: isDark ? AppColors.backgroundDark : const Color(0xFFF8FAFC),
        fg: isDark ? AppColors.textSecondaryDark : const Color(0xFF94A3B8),
        border: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
      );
    case 'HOLIDAY':
    default:
      return (
        bg: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        fg: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
        border: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
      );
  }
}

class _EditAttendanceDaySheet extends StatefulWidget {
  final String employeeId;
  final String employeeName;
  final DailyHistoryLog dayLog;
  final bool isDark;
  final String defaultShiftStart;
  final String defaultShiftEnd;

  const _EditAttendanceDaySheet({
    required this.employeeId,
    required this.employeeName,
    required this.dayLog,
    required this.isDark,
    required this.defaultShiftStart,
    required this.defaultShiftEnd,
  });

  @override
  State<_EditAttendanceDaySheet> createState() =>
      _EditAttendanceDaySheetState();
}

class _EditAttendanceDaySheetState extends State<_EditAttendanceDaySheet> {
  AttendanceHistoryEvent? _checkInEvent;
  AttendanceHistoryEvent? _checkOutEvent;
  late bool _hasCheckIn;
  late TimeOfDay _checkInTime;
  late bool _hasCheckOut;
  late TimeOfDay _checkOutTime;
  final TextEditingController _noteController = TextEditingController();
  bool _submitting = false;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _checkInEvent = widget.dayLog.events
        .where((e) => e.type == 'IN' || e.type == 'CHECK_IN')
        .firstOrNull;
    _checkOutEvent = widget.dayLog.events
        .where((e) => e.type == 'OUT' || e.type == 'CHECK_OUT')
        .lastOrNull;
    _hasCheckIn = _checkInEvent != null;
    _checkInTime = _parseTimeOfDay(
      _checkInEvent?.time ?? widget.defaultShiftStart,
    );
    _hasCheckOut = _checkOutEvent != null;
    _checkOutTime = _parseTimeOfDay(
      _checkOutEvent?.time ?? widget.defaultShiftEnd,
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  static TimeOfDay _parseTimeOfDay(String hhmm) {
    final parts = hhmm.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 8 : 8;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 30 : 30;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  static String _formatTimeOfDay(TimeOfDay t) {
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  static String _formatDateVi(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length == 3) {
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
    return isoDate;
  }

  Future<void> _pickTime(bool isIn) async {
    final initial = isIn ? _checkInTime : _checkOutTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (pickerCtx, child) {
        return MediaQuery(
          data: MediaQuery.of(pickerCtx).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        if (isIn) {
          _checkInTime = picked;
        } else {
          _checkOutTime = picked;
        }
      });
    }
  }

  Future<void> _save() async {
    final note = _noteController.text.trim();
    if (note.isEmpty) {
      setState(() => _formError = 'Vui lòng nhập lý do chỉnh sửa bảng công.');
      return;
    }

    final auth = context.read<AuthProvider>();
    final canCreate = auth.can(AppPermission.createAttendanceRecords);
    final canUpdate = auth.can(AppPermission.updateAttendanceRecords);
    final canDelete = auth.can(AppPermission.deleteAttendanceRecords);
    final backend = context.read<BackendDataProvider>();

    setState(() {
      _submitting = true;
      _formError = null;
    });

    try {
      Future<void> upsertOrDelete({
        required bool enabled,
        required AttendanceHistoryEvent? existing,
        required String type,
        required TimeOfDay time,
      }) async {
        final hhmm = _formatTimeOfDay(time);
        final iso = '${widget.dayLog.date}T$hhmm:00+07:00';
        if (enabled) {
          if (existing != null && existing.id.isNotEmpty) {
            if (!canUpdate) {
              throw ApiException(
                403,
                'Bạn không có quyền cập nhật bản ghi chấm công.',
              );
            }
            await backend.updateAttendanceRecord(
              recordId: existing.id,
              checkTimeIso: iso,
              note: note,
            );
          } else {
            if (!canCreate) {
              throw ApiException(
                403,
                'Bạn không có quyền chấm công tay cho nhân viên.',
              );
            }
            await backend.saveManualAttendanceRecord(
              employeeId: widget.employeeId,
              type: type,
              checkTimeIso: iso,
              note: note,
            );
          }
        } else if (existing != null && existing.id.isNotEmpty) {
          if (!canDelete) {
            throw ApiException(403, 'Bạn không có quyền xóa bản ghi chấm công.');
          }
          await backend.deleteAttendanceRecord(existing.id);
        }
      }

      await upsertOrDelete(
        enabled: _hasCheckIn,
        existing: _checkInEvent,
        type: 'IN',
        time: _checkInTime,
      );
      await upsertOrDelete(
        enabled: _hasCheckOut,
        existing: _checkOutEvent,
        type: 'OUT',
        time: _checkOutTime,
      );

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _formError = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _formError = 'Không thể lưu chỉnh sửa. Vui lòng thử lại.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canCreate = auth.can(AppPermission.createAttendanceRecords);
    final canDelete = auth.can(AppPermission.deleteAttendanceRecords);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 8, 18, 18 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ModalTopBar(),
              const SizedBox(height: 8),
              Text(
                'Chỉnh sửa bảng công',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: widget.isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${widget.employeeName} · ${_formatDateVi(widget.dayLog.date)}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: widget.isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(height: 14),
              _timeToggleTile(
                title: 'Ghi nhận Check-in (Vào)',
                enabled: _hasCheckIn,
                timeText: _formatTimeOfDay(_checkInTime),
                canToggle: _checkInEvent == null ? canCreate : canDelete,
                onChanged: (v) => setState(() => _hasCheckIn = v),
                onPickTime: () => _pickTime(true),
              ),
              const SizedBox(height: 10),
              _timeToggleTile(
                title: 'Ghi nhận Check-out (Ra)',
                enabled: _hasCheckOut,
                timeText: _formatTimeOfDay(_checkOutTime),
                canToggle: _checkOutEvent == null ? canCreate : canDelete,
                onChanged: (v) => setState(() => _hasCheckOut = v),
                onPickTime: () => _pickTime(false),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('edit-attendance-note-field'),
                controller: _noteController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Lý do chỉnh sửa *',
                  hintText: 'Ví dụ: Quên chấm công vào, sửa giờ ra...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_formError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _formError!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('edit-attendance-save-button'),
                      onPressed: _submitting ? null : _save,
                      child: Text(_submitting ? 'Đang lưu...' : 'Lưu thay đổi'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timeToggleTile({
    required String title,
    required bool enabled,
    required String timeText,
    required bool canToggle,
    required ValueChanged<bool> onChanged,
    required VoidCallback onPickTime,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: widget.isDark
            ? AppColors.backgroundDark
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Row(
        children: [
          Checkbox(
            value: enabled,
            onChanged: canToggle ? (v) => onChanged(v ?? false) : null,
          ),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: widget.isDark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimaryLight,
              ),
            ),
          ),
          if (enabled)
            OutlinedButton.icon(
              onPressed: onPickTime,
              icon: const Icon(LucideIcons.clock, size: 14),
              label: Text(
                timeText,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
