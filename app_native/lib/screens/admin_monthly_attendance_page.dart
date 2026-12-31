import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/app_permission.dart';
import '../models/attendance.dart';
import '../models/user.dart';
import '../theme/app_colors.dart';
import '../utils/auth_provider.dart';
import '../utils/backend_data_provider.dart';
import '../widgets/modal_top_bar.dart';
import 'employee_monthly_detail_page.dart';

enum _MonthlyQuickFilter { all, late, absent, overtime }

class AdminMonthlyAttendancePage extends StatefulWidget {
  const AdminMonthlyAttendancePage({super.key});

  @override
  State<AdminMonthlyAttendancePage> createState() =>
      _AdminMonthlyAttendancePageState();
}

class _AdminMonthlyAttendancePageState
    extends State<AdminMonthlyAttendancePage> {
  late int _selectedYear;
  late int _selectedMonth;
  String _searchQuery = '';
  _MonthlyQuickFilter _quickFilter = _MonthlyQuickFilter.all;
  String? _selectedDepartment;
  bool _expandAllDays = false;
  final Set<String> _expandedEmployeeIds = <String>{};
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadMonth();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadMonth() async {
    final auth = context.read<AuthProvider>();
    if (!auth.can(AppPermission.viewAttendanceReports)) return;
    try {
      await context.read<BackendDataProvider>().loadMonthlyAttendance(
        year: _selectedYear,
        month: _selectedMonth,
      );
    } catch (_) {
      // Lỗi đã được lưu vào BackendDataProvider.monthlyAttendanceError
    }
  }

  void _changeMonth(int delta) {
    var nextMonth = _selectedMonth + delta;
    var nextYear = _selectedYear;
    if (nextMonth < 1) {
      nextMonth = 12;
      nextYear--;
    } else if (nextMonth > 12) {
      nextMonth = 1;
      nextYear++;
    }
    setState(() {
      _selectedMonth = nextMonth;
      _selectedYear = nextYear;
      _expandedEmployeeIds.clear();
    });
    _loadMonth();
  }

  void _jumpToCurrentMonth() {
    final now = DateTime.now();
    if (_selectedYear == now.year && _selectedMonth == now.month) return;
    setState(() {
      _selectedYear = now.year;
      _selectedMonth = now.month;
      _expandedEmployeeIds.clear();
    });
    _loadMonth();
  }

  Future<void> _openEmployeeDetail(EmployeeMonthlyStats emp) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EmployeeMonthlyDetailPage(
          employeeId: emp.id,
          employeeName: emp.name,
          employeeCode: emp.employeeCode,
          department: emp.department,
          initialYear: _selectedYear,
          initialMonth: _selectedMonth,
        ),
      ),
    );
    if (changed == true && mounted) {
      await _loadMonth();
    }
  }

  String? _resolveAvatarUrl(
    EmployeeMonthlyStats emp,
    BackendDataProvider backend,
  ) {
    User? matched;
    for (final user in backend.employees) {
      if (user.id == emp.id ||
          (emp.employeeCode.isNotEmpty &&
              user.employeeId == emp.employeeCode)) {
        matched = user;
        break;
      }
    }
    final raw = matched?.avatar;
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http')) return raw;
    return '${backend.api.activeBaseUrl.replaceAll(RegExp(r'/+$'), '')}/${raw.replaceFirst(RegExp(r'^/+'), '')}';
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.can(AppPermission.viewAttendanceReports)) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Bạn chưa được cấp quyền xem bảng chấm công nhân viên theo tháng.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backend = context.watch<BackendDataProvider>();
    final data = backend.monthlyAttendance;
    final hasMatchingMonthData =
        data != null &&
        data.year == _selectedYear &&
        data.month == _selectedMonth;
    final employees = hasMatchingMonthData
        ? data.employees
        : const <EmployeeMonthlyStats>[];
    final standardDays = hasMatchingMonthData ? data.standardWorkDays : 26.0;
    final holidays = hasMatchingMonthData
        ? data.holidays
        : const <int, WorkHoliday>{};

    final departments = employees
        .map((e) => e.department.trim())
        .where((d) => d.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    if (_selectedDepartment != null &&
        !departments.contains(_selectedDepartment)) {
      _selectedDepartment = null;
    }

    final query = _searchQuery.trim().toLowerCase();
    final filteredEmployees = employees.where((emp) {
      if (_selectedDepartment != null &&
          emp.department.trim() != _selectedDepartment) {
        return false;
      }
      switch (_quickFilter) {
        case _MonthlyQuickFilter.all:
          break;
        case _MonthlyQuickFilter.late:
          if (emp.lateCount <= 0) return false;
          break;
        case _MonthlyQuickFilter.absent:
          if (emp.absentDays <= 0) return false;
          break;
        case _MonthlyQuickFilter.overtime:
          if (emp.overtimeHours <= 0) return false;
          break;
      }
      if (query.isNotEmpty) {
        final matchName = emp.name.toLowerCase().contains(query);
        final matchCode = emp.employeeCode.toLowerCase().contains(query);
        final matchDept = emp.department.toLowerCase().contains(query);
        if (!matchName && !matchCode && !matchDept) return false;
      }
      return true;
    }).toList();

    final wide = MediaQuery.sizeOf(context).width > 760;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : AppColors.backgroundLight,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadMonth,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  wide ? 20 : 16,
                  wide ? 20 : 14,
                  wide ? 20 : 16,
                  10,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildHeader(isDark, employees.length),
                    const SizedBox(height: 12),
                    _buildMonthSelector(isDark),
                    const SizedBox(height: 12),
                    _buildKpiGrid(
                      isDark: isDark,
                      wide: wide,
                      standardDays: standardDays,
                      averageWorkDays: hasMatchingMonthData
                          ? data.averageWorkDays
                          : 0.0,
                      totalLateCount: hasMatchingMonthData
                          ? data.totalLateCount
                          : 0,
                      totalAbsentDays: hasMatchingMonthData
                          ? data.totalAbsentDays
                          : 0,
                    ),
                    const SizedBox(height: 12),
                    _buildSearchAndFilters(
                      isDark: isDark,
                      employees: employees,
                      departments: departments,
                    ),
                  ]),
                ),
              ),
              if (backend.isLoadingMonthlyAttendance && !hasMatchingMonthData)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (backend.monthlyAttendanceError != null &&
                  !hasMatchingMonthData)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildErrorState(
                    isDark,
                    backend.monthlyAttendanceError!,
                  ),
                )
              else if (employees.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyState(
                    isDark,
                    'Chưa có dữ liệu chấm công trong tháng $_selectedMonth/$_selectedYear.',
                  ),
                )
              else if (filteredEmployees.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyState(
                    isDark,
                    'Không tìm thấy nhân viên phù hợp bộ lọc.',
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    wide ? 20 : 16,
                    2,
                    wide ? 20 : 16,
                    24,
                  ),
                  sliver: SliverList.separated(
                    itemCount: filteredEmployees.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index == filteredEmployees.length) {
                        return _buildLegendFooter(isDark);
                      }
                      final emp = filteredEmployees[index];
                      return _buildEmployeeCard(
                        emp: emp,
                        isDark: isDark,
                        standardDays: standardDays,
                        holidays: holidays,
                        avatarUrl: _resolveAvatarUrl(emp, backend),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark, int totalEmployees) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bảng công theo tháng',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$totalEmployees nhân viên trong bảng công',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Chú thích trạng thái',
          onPressed: () => _showLegendSheet(isDark),
          icon: const Icon(LucideIcons.info, size: 20),
        ),
        IconButton(
          tooltip: 'Tải lại',
          onPressed: _loadMonth,
          icon: const Icon(Icons.refresh_rounded, size: 20),
        ),
      ],
    );
  }

  Widget _buildMonthSelector(bool isDark) {
    final now = DateTime.now();
    final isCurrentMonth =
        _selectedYear == now.year && _selectedMonth == now.month;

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
            key: const ValueKey('monthly-prev-month'),
            tooltip: 'Tháng trước',
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeMonth(-1),
            icon: const Icon(LucideIcons.chevronLeft, size: 19),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Tháng ${_selectedMonth.toString().padLeft(2, '0')}/$_selectedYear',
                  key: const ValueKey('monthly-current-label'),
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: isCurrentMonth
                        ? AppColors.primary
                        : (isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight),
                  ),
                ),
                if (!isCurrentMonth)
                  GestureDetector(
                    onTap: _jumpToCurrentMonth,
                    child: const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Text(
                        'Về tháng hiện tại',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('monthly-next-month'),
            tooltip: 'Tháng sau',
            visualDensity: VisualDensity.compact,
            onPressed: () => _changeMonth(1),
            icon: const Icon(LucideIcons.chevronRight, size: 19),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiGrid({
    required bool isDark,
    required bool wide,
    required double standardDays,
    required double averageWorkDays,
    required int totalLateCount,
    required int totalAbsentDays,
  }) {
    final cards = [
      (
        label: 'Công tiêu chuẩn',
        value: _formatWorkDays(standardDays),
        unit: 'ngày/tháng',
        color: const Color(0xFF2563EB),
        icon: LucideIcons.calendarDays,
      ),
      (
        label: 'Đủ công TB',
        value: averageWorkDays.toStringAsFixed(1),
        unit: 'ngày/NV',
        color: const Color(0xFF10B981),
        icon: LucideIcons.calendarCheck,
      ),
      (
        label: 'Tổng đi muộn',
        value: '$totalLateCount',
        unit: 'lượt',
        color: const Color(0xFFEA580C),
        icon: LucideIcons.clockAlert,
      ),
      (
        label: 'Vắng không phép',
        value: '$totalAbsentDays',
        unit: 'ngày',
        color: const Color(0xFFEF4444),
        icon: LucideIcons.triangleAlert,
      ),
    ];

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final tileHeight = (wide ? 88.0 : 84.0) + (textScale - 1.0).clamp(0, 1) * 28;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: wide ? 4 : 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: tileHeight,
      ),
      itemBuilder: (context, index) {
        final c = cards[index];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      c.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ),
                  Icon(c.icon, size: 15, color: c.color),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        c.value,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      c.unit,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: c.color,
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

  Widget _buildSearchAndFilters({
    required bool isDark,
    required List<EmployeeMonthlyStats> employees,
    required List<String> departments,
  }) {
    final lateEmployees = employees.where((e) => e.lateCount > 0).length;
    final absentEmployees = employees.where((e) => e.absentDays > 0).length;
    final otEmployees = employees.where((e) => e.overtimeHours > 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const ValueKey('monthly-search-input'),
          controller: _searchController,
          onChanged: (value) => setState(() => _searchQuery = value),
          decoration: InputDecoration(
            hintText: 'Tìm theo tên, mã NV, phòng ban...',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            filled: true,
            fillColor: isDark ? AppColors.surfaceDark : Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 11,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip(
                key: const ValueKey('monthly-filter-all'),
                label: 'Tất cả (${employees.length})',
                selected: _quickFilter == _MonthlyQuickFilter.all,
                isDark: isDark,
                onTap: () =>
                    setState(() => _quickFilter = _MonthlyQuickFilter.all),
              ),
              const SizedBox(width: 8),
              _filterChip(
                key: const ValueKey('monthly-filter-late'),
                label: 'Đi muộn ($lateEmployees)',
                selected: _quickFilter == _MonthlyQuickFilter.late,
                activeColor: const Color(0xFFEA580C),
                isDark: isDark,
                onTap: () => setState(
                  () => _quickFilter =
                      _quickFilter == _MonthlyQuickFilter.late
                      ? _MonthlyQuickFilter.all
                      : _MonthlyQuickFilter.late,
                ),
              ),
              const SizedBox(width: 8),
              _filterChip(
                key: const ValueKey('monthly-filter-absent'),
                label: 'Vắng KP ($absentEmployees)',
                selected: _quickFilter == _MonthlyQuickFilter.absent,
                activeColor: const Color(0xFFEF4444),
                isDark: isDark,
                onTap: () => setState(
                  () => _quickFilter =
                      _quickFilter == _MonthlyQuickFilter.absent
                      ? _MonthlyQuickFilter.all
                      : _MonthlyQuickFilter.absent,
                ),
              ),
              const SizedBox(width: 8),
              _filterChip(
                key: const ValueKey('monthly-filter-overtime'),
                label: 'Tăng ca ($otEmployees)',
                selected: _quickFilter == _MonthlyQuickFilter.overtime,
                activeColor: const Color(0xFF8B5CF6),
                isDark: isDark,
                onTap: () => setState(
                  () => _quickFilter =
                      _quickFilter == _MonthlyQuickFilter.overtime
                      ? _MonthlyQuickFilter.all
                      : _MonthlyQuickFilter.overtime,
                ),
              ),
              const SizedBox(width: 8),
              _filterChip(
                key: const ValueKey('monthly-toggle-all-days'),
                label: _expandAllDays ? 'Thu gọn 31 ngày' : 'Mở lịch 31 ngày',
                selected: _expandAllDays,
                activeColor: const Color(0xFF0F766E),
                isDark: isDark,
                onTap: () => setState(() => _expandAllDays = !_expandAllDays),
              ),
            ],
          ),
        ),
        if (departments.length > 1) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _deptChip(
                  label: 'Mọi phòng ban',
                  selected: _selectedDepartment == null,
                  isDark: isDark,
                  onTap: () => setState(() => _selectedDepartment = null),
                ),
                for (final dept in departments) ...[
                  const SizedBox(width: 6),
                  _deptChip(
                    label: dept,
                    selected: _selectedDepartment == dept,
                    isDark: isDark,
                    onTap: () => setState(
                      () => _selectedDepartment =
                          _selectedDepartment == dept ? null : dept,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _filterChip({
    required Key key,
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
    Color activeColor = AppColors.primary,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? activeColor.withValues(alpha: 0.25) : activeColor)
              : (isDark ? AppColors.surfaceDark : Colors.white),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? activeColor
                : (isDark ? AppColors.borderDark : const Color(0xFFE2E8F0)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected
                ? Colors.white
                : (isDark
                      ? AppColors.textSecondaryDark
                      : const Color(0xFF475569)),
          ),
        ),
      ),
    );
  }

  Widget _deptChip({
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: isDark ? 0.24 : 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? AppColors.primary
                : (isDark ? AppColors.borderDark : const Color(0xFFCBD5E1)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? (isDark ? Colors.white : AppColors.primary)
                : (isDark
                      ? AppColors.textSecondaryDark
                      : const Color(0xFF475569)),
          ),
        ),
      ),
    );
  }

  Widget _buildEmployeeCard({
    required EmployeeMonthlyStats emp,
    required bool isDark,
    required double standardDays,
    required Map<int, WorkHoliday> holidays,
    required String? avatarUrl,
  }) {
    final progress = standardDays > 0
        ? (emp.workDays / standardDays).clamp(0.0, 1.0)
        : 0.0;
    final progressPct = (progress * 100).round();
    final isDaysExpanded =
        _expandAllDays || _expandedEmployeeIds.contains(emp.id);
    final daysInMonth = DateTime(_selectedYear, _selectedMonth + 1, 0).day;
    final initials = _initials(emp.name);

    final fallbackAvatar = Center(
      child: Text(
        initials,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    return Container(
      key: ValueKey('monthly-emp-card-${emp.id}'),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openEmployeeDetail(emp),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary.withValues(
                          alpha: isDark ? 0.2 : 0.1,
                        ),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: ClipOval(
                        child: avatarUrl == null
                            ? fallbackAvatar
                            : Image.network(
                                avatarUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => fallbackAvatar,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            emp.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (emp.employeeCode.isNotEmpty) emp.employeeCode,
                              if (emp.department.isNotEmpty) emp.department,
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                    if (emp.overtimeHours > 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF8B5CF6,
                          ).withValues(alpha: isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+${emp.overtimeHours.toStringAsFixed(1)}h OT',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF8B5CF6),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : const Color(0xFF94A3B8),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _cardStatBox(
                        isDark: isDark,
                        value: _formatWorkDays(emp.workDays),
                        label: 'Ngày công',
                        accent: const Color(0xFF10B981),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _cardStatBox(
                        isDark: isDark,
                        value: '${emp.totalHours.toStringAsFixed(1)}h',
                        label: 'Tổng giờ',
                        accent: const Color(0xFF2563EB),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _cardStatBox(
                        isDark: isDark,
                        value: '${emp.lateCount}',
                        label: 'Đi muộn',
                        accent: emp.lateCount > 0
                            ? const Color(0xFFEA580C)
                            : null,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _cardStatBox(
                        isDark: isDark,
                        value: '${emp.absentDays}',
                        label: 'Vắng KP',
                        accent: emp.absentDays > 0
                            ? const Color(0xFFEF4444)
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Tiến độ công (${_formatWorkDays(emp.workDays)}/${_formatWorkDays(standardDays)} ngày)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondaryLight,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$progressPct%',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: isDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFE2E8F0),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                ),
                if (!_expandAllDays) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    key: ValueKey('monthly-toggle-days-${emp.id}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      setState(() {
                        if (_expandedEmployeeIds.contains(emp.id)) {
                          _expandedEmployeeIds.remove(emp.id);
                        } else {
                          _expandedEmployeeIds.add(emp.id);
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isDaysExpanded
                                ? LucideIcons.chevronUp
                                : LucideIcons.calendarRange,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isDaysExpanded
                                  ? 'Thu gọn lịch $daysInMonth ngày'
                                  : 'Xem nhanh lịch $daysInMonth ngày',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (isDaysExpanded) ...[
                  const SizedBox(height: 8),
                  _buildDailyStrip(
                    emp: emp,
                    daysInMonth: daysInMonth,
                    holidays: holidays,
                    isDark: isDark,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardStatBox({
    required bool isDark,
    required String value,
    required String label,
    Color? accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: accent != null
            ? accent.withValues(alpha: isDark ? 0.14 : 0.07)
            : (isDark ? AppColors.backgroundDark : const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accent != null
              ? accent.withValues(alpha: isDark ? 0.3 : 0.2)
              : (isDark ? AppColors.borderDark : const Color(0xFFE2E8F0)),
        ),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: accent ??
                    (isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight),
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyStrip({
    required EmployeeMonthlyStats emp,
    required int daysInMonth,
    required Map<int, WorkHoliday> holidays,
    required bool isDark,
  }) {
    final now = DateTime.now();
    final isCurrentMonth =
        _selectedYear == now.year && _selectedMonth == now.month;

    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: daysInMonth,
        separatorBuilder: (_, _) => const SizedBox(width: 5),
        itemBuilder: (context, index) {
          final day = index + 1;
          final date = DateTime(_selectedYear, _selectedMonth, day);
          final dowLabel = _shortWeekday(date.weekday);
          final code = emp.statusCharForDay(day);
          final palette = _patternPalette(code, isDark);
          final isToday = isCurrentMonth && day == now.day;

          return InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () => _showQuickDayPopup(
              emp: emp,
              day: day,
              code: code,
              holiday: holidays[day],
              isDark: isDark,
            ),
            child: Container(
              width: 38,
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                color: palette.bg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: isToday ? AppColors.primary : palette.border,
                  width: isToday ? 1.6 : 1.0,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    dowLabel,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: date.weekday == DateTime.sunday
                          ? const Color(0xFFEF4444)
                          : palette.fg,
                    ),
                  ),
                  Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: palette.fg,
                    ),
                  ),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: palette.dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showQuickDayPopup({
    required EmployeeMonthlyStats emp,
    required int day,
    required String code,
    required WorkHoliday? holiday,
    required bool isDark,
  }) {
    final date = DateTime(_selectedYear, _selectedMonth, day);
    final dow = _shortWeekday(date.weekday);
    final palette = _patternPalette(code, isDark);
    final statusLabel = code == 'h' && holiday != null
        ? 'Nghỉ lễ: ${holiday.name}'
        : _patternLabel(code);
    final timeStr = emp.dailyTimes[day];
    final workDays = emp.dailyWorkDays[day];
    final note = emp.updateNotes[day];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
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
                            emp.name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$dow, ${day.toString().padLeft(2, '0')}/${_selectedMonth.toString().padLeft(2, '0')}/$_selectedYear',
                            style: TextStyle(
                              fontSize: 12.5,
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
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: palette.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.border),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.fg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (timeStr != null && timeStr.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Thời gian: $timeStr',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                  ),
                if (workDays != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Công ghi nhận: ${_formatWorkDays(workDays)} công',
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ),
                if (note != null && note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Ghi chú: $note',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontStyle: FontStyle.italic,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      _openEmployeeDetail(emp);
                    },
                    icon: const Icon(LucideIcons.calendarDays, size: 16),
                    label: const Text('Mở chi tiết cả tháng'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLegendFooter(bool isDark) {
    const items = [
      ('p', 'Đủ công'),
      ('l', 'Đi muộn'),
      ('a', 'Vắng KP'),
      ('o', 'Tăng ca'),
      ('m', 'Nửa ngày'),
      ('w', 'Công trình (chờ duyệt)'),
      ('h', 'Nghỉ lễ / CN'),
    ];

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chú thích màu sắc',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: items.map((item) {
              final p = _patternPalette(item.$1, isDark);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: p.dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    item.$2,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  void _showLegendSheet(bool isDark) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ModalTopBar(),
              const SizedBox(height: 8),
              _buildLegendFooter(isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(bool isDark, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 42,
              color: AppColors.error,
            ),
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
              onPressed: _loadMonth,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.calendarOff,
              size: 42,
              color: isDark
                  ? AppColors.textSecondaryDark.withValues(alpha: 0.6)
                  : AppColors.textSecondaryLight.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _initials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'NV';
    if (words.length == 1) return words.first.characters.first.toUpperCase();
    return '${words.first.characters.first}${words.last.characters.first}'
        .toUpperCase();
  }

  static String _formatWorkDays(double val) {
    if (val % 1 == 0) return val.toInt().toString();
    return val.toStringAsFixed(val * 10 % 1 == 0 ? 1 : 2);
  }

  static String _shortWeekday(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'T2';
      case DateTime.tuesday:
        return 'T3';
      case DateTime.wednesday:
        return 'T4';
      case DateTime.thursday:
        return 'T5';
      case DateTime.friday:
        return 'T6';
      case DateTime.saturday:
        return 'T7';
      case DateTime.sunday:
        return 'CN';
      default:
        return '';
    }
  }

  static String _patternLabel(String code) {
    switch (code) {
      case 'p':
        return 'Đủ công';
      case 'l':
        return 'Vào muộn';
      case 'a':
        return 'Vắng không phép';
      case 'v':
        return 'Nghỉ phép';
      case 'h':
        return 'Cuối tuần / Lễ';
      case 'o':
        return 'Tăng ca';
      case 'm':
        return 'Nửa ngày sáng';
      case 'c':
        return 'Nửa ngày chiều';
      case 'w':
        return 'Đi công trình (chờ duyệt)';
      case 'f':
        return 'Chưa tới';
      default:
        return 'Đủ công';
    }
  }

  static ({Color bg, Color fg, Color border, Color dot}) _patternPalette(
    String code,
    bool isDark,
  ) {
    switch (code) {
      case 'p':
        return (
          bg: isDark
              ? const Color(0xFF10B981).withValues(alpha: 0.18)
              : const Color(0xFFECFDF5),
          fg: isDark ? const Color(0xFF34D399) : const Color(0xFF047857),
          border: isDark
              ? const Color(0xFF10B981).withValues(alpha: 0.35)
              : const Color(0xFFA7F3D0),
          dot: const Color(0xFF10B981),
        );
      case 'l':
        return (
          bg: isDark
              ? const Color(0xFFEA580C).withValues(alpha: 0.18)
              : const Color(0xFFFFF7ED),
          fg: isDark ? const Color(0xFFFB923C) : const Color(0xFFC2410C),
          border: isDark
              ? const Color(0xFFFB923C).withValues(alpha: 0.35)
              : const Color(0xFFFED7AA),
          dot: const Color(0xFFEA580C),
        );
      case 'a':
        return (
          bg: isDark
              ? const Color(0xFFEF4444).withValues(alpha: 0.18)
              : const Color(0xFFFEF2F2),
          fg: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
          border: isDark
              ? const Color(0xFFF87171).withValues(alpha: 0.35)
              : const Color(0xFFFECACA),
          dot: const Color(0xFFEF4444),
        );
      case 'o':
        return (
          bg: isDark
              ? const Color(0xFF8B5CF6).withValues(alpha: 0.2)
              : const Color(0xFFF5F3FF),
          fg: isDark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9),
          border: isDark
              ? const Color(0xFF8B5CF6).withValues(alpha: 0.4)
              : const Color(0xFFDDD6FE),
          dot: const Color(0xFF8B5CF6),
        );
      case 'm':
      case 'c':
        return (
          bg: isDark
              ? const Color(0xFF2563EB).withValues(alpha: 0.2)
              : const Color(0xFFEFF6FF),
          fg: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
          border: isDark
              ? const Color(0xFF60A5FA).withValues(alpha: 0.35)
              : const Color(0xFFBFDBFE),
          dot: const Color(0xFF2563EB),
        );
      case 'w':
        return (
          bg: isDark
              ? const Color(0xFFD97706).withValues(alpha: 0.2)
              : const Color(0xFFFFFBEB),
          fg: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
          border: isDark
              ? const Color(0xFFFBBF24).withValues(alpha: 0.4)
              : const Color(0xFFFDE68A),
          dot: const Color(0xFFD97706),
        );
      case 'f':
        return (
          bg: isDark ? AppColors.backgroundDark : const Color(0xFFF8FAFC),
          fg: isDark ? AppColors.textSecondaryDark : const Color(0xFF94A3B8),
          border: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
          dot: const Color(0xFFCBD5E1),
        );
      case 'h':
      default:
        return (
          bg: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
          fg: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
          border: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          dot: const Color(0xFF94A3B8),
        );
    }
  }
}
