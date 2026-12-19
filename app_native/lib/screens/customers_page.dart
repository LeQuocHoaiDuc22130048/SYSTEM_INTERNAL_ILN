import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/app_permission.dart';
import '../models/customer.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/auth_provider.dart';
import '../utils/backend_data_provider.dart';
import '../widgets/navigation/soft_navy_header_background.dart';
import '../widgets/repair_orders/order_manager_widgets.dart';
import 'customer_detail_page.dart';
import 'customer_form_sheet.dart';
import 'customer_service_hub_page.dart';

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key});

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  Timer? _debounce;

  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;

  List<Customer> _customers = [];
  int _currentPage = 0;
  int _totalPages = 1;
  int _totalElements = 0;

  bool? _statusFilter; // null: all, true: active, false: inactive
  CustomerType? _typeFilter; // null: all, individual, company

  @override
  void initState() {
    super.initState();
    if (context.read<AuthProvider>().can(AppPermission.viewCustomers)) {
      _fetchCustomers(reset: true);
    }
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 200) {
      if (!_isLoadingMore && _currentPage + 1 < _totalPages) {
        _loadMore();
      }
    }
  }

  void _onSearchChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _fetchCustomers(reset: true);
    });
  }

  Future<void> _fetchCustomers({bool reset = false}) async {
    if (!context.read<AuthProvider>().can(AppPermission.viewCustomers)) {
      if (!mounted) return;
      setState(() {
        _customers = [];
        _totalElements = 0;
        _isLoading = false;
        _error = 'Bạn không có quyền xem danh sách khách hàng.';
      });
      return;
    }
    if (reset) {
      setState(() {
        _isLoading = true;
        _error = null;
        _currentPage = 0;
      });
    }

    try {
      final backend = context.read<BackendDataProvider>();
      final page = await backend.searchCustomers(
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        type: _typeFilter,
        active: _statusFilter,
        page: reset ? 0 : _currentPage,
        size: 20,
      );

      if (!mounted) return;
      setState(() {
        if (reset) {
          _customers = page.content;
        } else {
          _customers.addAll(page.content);
        }
        _currentPage = page.number;
        _totalPages = page.totalPages;
        _totalElements = page.totalElements;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore) return;
    setState(() => _isLoadingMore = true);

    try {
      final backend = context.read<BackendDataProvider>();
      final nextPage = _currentPage + 1;
      final page = await backend.searchCustomers(
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        type: _typeFilter,
        active: _statusFilter,
        page: nextPage,
        size: 20,
      );

      if (!mounted) return;
      setState(() {
        _customers.addAll(page.content);
        _currentPage = page.number;
        _totalPages = page.totalPages;
        _totalElements = page.totalElements;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _openCreateCustomer() async {
    final created = await showCustomerFormSheet(context);
    if (created != null && mounted) {
      _fetchCustomers(reset: true);
    }
  }

  void _openCustomerDetail(Customer customer) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => CustomerDetailPage(customer: customer),
          ),
        )
        .then((_) {
          if (mounted) {
            _fetchCustomers(reset: true);
          }
        });
  }

  void _copyToClipboard(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 1)),
    );
  }

  Widget _buildFilterPill({
    required Key key,
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? OrderManagerPalette.primaryDark
              : (isDark ? AppColors.surfaceDark : Colors.white),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? OrderManagerPalette.primaryDark
                : (isDark ? AppColors.borderDark : AppColors.borderLight),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected
                ? Colors.white
                : (isDark
                      ? AppColors.textPrimaryDark
                      : OrderManagerPalette.onSurfaceLight),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    if (!auth.can(AppPermission.viewCustomers)) {
      return Scaffold(
        backgroundColor: isDark
            ? AppColors.backgroundDark
            : OrderManagerPalette.surfaceLight,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.shieldOff,
                  size: 48,
                  color: isDark ? Colors.white54 : AppColors.textSecondaryLight,
                ),
                const SizedBox(height: 12),
                Text(
                  'Bạn chưa được cấp quyền xem danh sách khách hàng.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : OrderManagerPalette.onSurfaceLight,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final canManage = auth.can(AppPermission.createCustomers);
    final isAllSelected = _statusFilter == null && _typeFilter == null;

    final wide = MediaQuery.sizeOf(context).width >= 760;
    final horizontalPadding = wide ? 20.0 : 16.0;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : OrderManagerPalette.surfaceLight,
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              key: const ValueKey('customers-fab-add'),
              backgroundColor: OrderManagerPalette.primaryDark,
              foregroundColor: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text(
                'Thêm khách hàng',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              onPressed: _openCreateCustomer,
            )
          : null,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SoftNavyHeaderAmbientTransition(isDark: isDark),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Left-aligned Page Heading (aligned with RepairOrdersPage) ──
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    wide ? 14 : 8,
                    horizontalPadding,
                    4,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Khách hàng',
                              key: const ValueKey('customers-page-title'),
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : OrderManagerPalette.onSurfaceLight,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tổng cộng $_totalElements khách hàng',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.metric(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Tooltip(
                        message: 'Yêu cầu sửa chữa & Đánh giá KH',
                        child: Material(
                          color: isDark ? AppColors.surfaceDark : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: isDark
                                  ? AppColors.borderDark
                                  : AppColors.borderLight,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const CustomerServiceHubPage(),
                                ),
                              );
                            },
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Center(
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Icon(
                                      LucideIcons.messageSquareQuote,
                                      size: 19,
                                      color: isDark
                                          ? AppColors.textPrimaryDark
                                          : OrderManagerPalette.primaryDark,
                                    ),
                                    Positioned(
                                      top: -2,
                                      right: -2,
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFDC2626),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Search & Horizontal Scrollable Filter Bar
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    8,
                    horizontalPadding,
                    10,
                  ),
                  child: TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : OrderManagerPalette.onSurfaceLight,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Tìm theo tên, SĐT, mã KH...',
                    hintStyle: TextStyle(
                      fontSize: 13.5,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                    prefixIcon: Icon(
                      LucideIcons.search,
                      size: 18,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 16),
                            onPressed: () {
                              _searchCtrl.clear();
                              _fetchCustomers(reset: true);
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: isDark ? AppColors.surfaceDark : Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.borderDark
                            : AppColors.borderLight,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.borderDark
                            : AppColors.borderLight,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: OrderManagerPalette.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 38,
                child: SingleChildScrollView(
                  key: const ValueKey('customers-filter-scroll'),
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _buildFilterPill(
                        key: const ValueKey('customers-filter-all'),
                        label: 'Tất cả',
                        selected: isAllSelected,
                        isDark: isDark,
                        onTap: () {
                          setState(() {
                            _statusFilter = null;
                            _typeFilter = null;
                          });
                          _fetchCustomers(reset: true);
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildFilterPill(
                        key: const ValueKey('customers-filter-active'),
                        label: 'Hoạt động',
                        selected: _statusFilter == true,
                        isDark: isDark,
                        onTap: () {
                          setState(() {
                            _statusFilter = _statusFilter == true ? null : true;
                          });
                          _fetchCustomers(reset: true);
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildFilterPill(
                        key: const ValueKey('customers-filter-inactive'),
                        label: 'Ngừng hoạt động',
                        selected: _statusFilter == false,
                        isDark: isDark,
                        onTap: () {
                          setState(() {
                            _statusFilter = _statusFilter == false
                                ? null
                                : false;
                          });
                          _fetchCustomers(reset: true);
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildFilterPill(
                        key: const ValueKey('customers-filter-individual'),
                        label: 'Cá nhân',
                        selected: _typeFilter == CustomerType.individual,
                        isDark: isDark,
                        onTap: () {
                          setState(() {
                            _typeFilter = _typeFilter == CustomerType.individual
                                ? null
                                : CustomerType.individual;
                          });
                          _fetchCustomers(reset: true);
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildFilterPill(
                        key: const ValueKey('customers-filter-company'),
                        label: 'Doanh nghiệp',
                        selected: _typeFilter == CustomerType.company,
                        isDark: isDark,
                        onTap: () {
                          setState(() {
                            _typeFilter = _typeFilter == CustomerType.company
                                ? null
                                : CustomerType.company;
                          });
                          _fetchCustomers(reset: true);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Content List
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _fetchCustomers(reset: true),
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  LucideIcons.alertCircle,
                                  size: 42,
                                  color: AppColors.error,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Lỗi tải dữ liệu: $_error',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  onPressed: () => _fetchCustomers(reset: true),
                                  icon: const Icon(
                                    LucideIcons.refreshCw,
                                    size: 16,
                                  ),
                                  label: const Text('Thử lại'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _customers.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.users,
                                  size: 54,
                                  color: isDark
                                      ? Colors.white30
                                      : AppColors.textTertiaryLight,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Chưa có khách hàng nào phù hợp',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.white70
                                        : AppColors.textSecondaryLight,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Thử thay đổi bộ lọc tìm kiếm hoặc tạo hồ sơ khách hàng mới.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isDark
                                        ? Colors.white38
                                        : AppColors.textTertiaryLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                          itemCount: _customers.length + (_isLoadingMore ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index >= _customers.length) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              );
                            }

                            final customer = _customers[index];
                            return _buildCustomerCard(customer, isDark);
                          },
                        ),
                ),
              ),
            ],
          ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerCard(Customer customer, bool isDark) {
    final isCompany = customer.isCompany;
    final hasPhone =
        customer.phone != null && customer.phone!.trim().isNotEmpty;
    final hasEmail =
        customer.email != null && customer.email!.trim().isNotEmpty;
    final primaryAccent = isDark
        ? const Color(0xFF60A5FA)
        : OrderManagerPalette.primaryDark;
    final typeBg = isCompany
        ? (isDark
              ? const Color(0xFF8B5CF6).withValues(alpha: 0.18)
              : const Color(0xFFF3E8FF))
        : (isDark
              ? OrderManagerPalette.primary.withValues(alpha: 0.18)
              : OrderManagerPalette.primaryLight);
    final typeFg = isCompany
        ? (isDark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED))
        : primaryAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFF172033,
            ).withValues(alpha: isDark ? 0.16 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openCustomerDetail(customer),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Avatar + Name/Code + Status pill
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: typeBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isCompany ? LucideIcons.building2 : LucideIcons.user,
                        size: 19,
                        color: typeFg,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            customer.name,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : OrderManagerPalette.onSurfaceLight,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          InkWell(
                            onTap: () => _copyToClipboard(
                              customer.customerCode,
                              'Đã sao chép mã KH',
                            ),
                            borderRadius: BorderRadius.circular(6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    customer.customerCode,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.metric(
                                      fontSize: 12,
                                      color: isDark
                                          ? AppColors.textSecondaryDark
                                          : AppColors.textSecondaryLight,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  LucideIcons.copy,
                                  size: 11,
                                  color: isDark
                                      ? Colors.white38
                                      : const Color(0xFF94A3B8),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: customer.active
                            ? (isDark
                                  ? OrderManagerPalette.completedAccent
                                        .withValues(alpha: 0.18)
                                  : OrderManagerPalette.completedBgLight)
                            : (isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        customer.active ? 'Hoạt động' : 'Ngừng',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: customer.active
                              ? (isDark
                                    ? const Color(0xFF4ADE80)
                                    : OrderManagerPalette.completedFgLight)
                              : (isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: isDark
                      ? AppColors.borderDark
                      : OrderManagerPalette.outlineSubtleLight,
                ),
                const SizedBox(height: 10),

                // Row 2: Type badge + Phone number
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: typeBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        customer.typeLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: typeFg,
                        ),
                      ),
                    ),
                    if (hasPhone) ...[
                      const SizedBox(width: 10),
                      Icon(
                        LucideIcons.phone,
                        size: 13.5,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          customer.phone!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.metric(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : OrderManagerPalette.onSurfaceLight,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),

                // Row 3: Email on its own dedicated line so it is never truncated next to phone
                if (hasEmail) ...[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          LucideIcons.mail,
                          size: 14,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondaryLight,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          customer.email!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : OrderManagerPalette.onSurfaceLight,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                // Row 4: Right-aligned "Xem chi tiết >" CTA
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Xem chi tiết',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: primaryAccent,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 14,
                        color: primaryAccent,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
