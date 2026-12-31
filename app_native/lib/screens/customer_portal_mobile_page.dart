import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import '../models/app_banner.dart';
import '../models/repair_quotation.dart';
import '../models/repair_workflow_step.dart';
import '../models/service_catalog_item.dart';
import '../services/google_auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_typography.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';
import '../utils/notification_provider.dart';
import '../widgets/animated_lucide_icon.dart';
import '../widgets/app_banner_carousel.dart';
import '../widgets/customer/customer_notifications_page.dart';
import '../widgets/customer/customer_order_rating_sheet.dart';
import '../widgets/customer/customer_profile_view.dart';
import '../widgets/customer/customer_service_booking_page.dart';
import '../widgets/customer/customer_service_detail_page.dart';
import '../widgets/customer/customer_support_chat_hub_page.dart';
import '../widgets/customer/customer_support_chat_page.dart';
import '../widgets/customer/order_confirmation_sheet.dart';
import '../widgets/customer/public_inverter_detail_page.dart';
import '../widgets/customer/workshop_map_view.dart';
import '../widgets/customer_quotation_sheet.dart';
import '../widgets/navigation/soft_navy_header_background.dart';
import '../widgets/repair_orders/order_inverter_qr_widgets.dart';
import '../widgets/repair_orders/order_manager_widgets.dart';
import '../widgets/video_player_dialog.dart';
import 'login_page.dart';
import 'scanner_page.dart';

class CustomerPortalMobilePage extends StatefulWidget {
  const CustomerPortalMobilePage({
    super.key,
    required this.onLogout,
    this.imagePicker,
    this.isGuest = false,
  });

  final Future<void> Function() onLogout;
  final ImagePicker? imagePicker;
  final bool isGuest;

  @override
  State<CustomerPortalMobilePage> createState() => _CustomerPortalMobilePageState();
}

class _CustomerPortalMobilePageState extends State<CustomerPortalMobilePage> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _activeWarranties = [];
  bool _isLoadingWarranties = false;
  bool _warrantiesLoadedFromApi = false;
  String _warrantySearchQuery = '';
  final ValueNotifier<int> _warrantyPageTick = ValueNotifier<int>(0);
  bool _isWarrantyPageOpen = false;
  List<RepairWorkflowStep> _workflowSteps = List<RepairWorkflowStep>.from(
    RepairWorkflowStep.defaults,
  );
  List<RepairQuotationModel> _quotations = [];
  List<AppBanner> _banners = const [];
  bool _isLoadingBanners = true;
  List<ServiceCatalogItem> _serviceCatalog = ServiceCatalogItem.defaults;
  Map<String, dynamic>? _accountProfile;
  late final ImagePicker _imagePicker = widget.imagePicker ?? ImagePicker();

  // Filter & Search states
  String _searchQuery = '';
  String _selectedFilter = 'ALL'; // 'ALL', 'IN_PROGRESS', 'PENDING', 'CHECKING', 'REPAIRING', 'COMPLETED', 'DELIVERED', 'HISTORY'
  String _selectedTimeFilter = 'ALL'; // 'ALL', '30_DAYS', 'THIS_MONTH', '3_MONTHS', 'THIS_YEAR'
  String _selectedDeviceType = 'ALL';
  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<bool> _isHeaderScrolled = ValueNotifier<bool>(false);
  int _currentNavIndex = 0;
  int _lastHeaderNavIndex = 0;

  // Feedback System States
  String _feedbackViewMode = 'CREATE'; // 'CREATE' or 'HISTORY'
  String? _feedbackSelectedOrderCode;
  int _feedbackRating = 5;
  String _feedbackType = 'SERVICE_QUALITY'; // 'SERVICE_QUALITY', 'WARRANTY_ISSUE', 'SUGGESTION'
  bool _feedbackIsUrgent = false;
  final Set<String> _feedbackSelectedTags = {};
  final TextEditingController _feedbackContentController = TextEditingController();
  final TextEditingController _feedbackContactEmailController = TextEditingController();
  final TextEditingController _feedbackContactPhoneController = TextEditingController();
  String _feedbackPreferredChannel = 'IN_APP_CHAT'; // 'IN_APP_CHAT', 'EMAIL', 'ZALO'
  final List<XFile> _feedbackImages = [];
  bool _isSubmittingFeedback = false;

  List<Map<String, dynamic>> _myFeedbacks = [];
  List<Map<String, dynamic>> _portalNotifications = [];
  int _portalUnreadCount = 0;
  int _supportChatUnreadCount = 0;
  String? _supportChatConversationId;
  bool _isSupportChatPageOpen = false;
  StreamSubscription<Map<String, dynamic>>? _supportChatMsgSub;
  bool _loadingNotifications = false;
  bool _isUploadingProfileAvatar = false;
  String _notificationsInitialCategory = 'ALL';
  final GlobalKey _profileSettingsSectionKey = GlobalKey();
  final ValueNotifier<int> _feedbackPageTick = ValueNotifier<int>(0);
  bool _isFeedbackPageOpen = false;
  int _contactNavTapCount = 0;

  static const String defaultHotlinePhone = '0964 266 771'; // Số điện thoại hỗ trợ kỹ thuật
  static const String defaultWorkshopAddress =
      '243 Quốc Lộ 1A, Khu phố 4, Phường Tam Bình, TP. Hồ Chí Minh, Việt Nam';
  static const String defaultAboutSectionTitle = 'Giới thiệu về chúng tôi';
  static const String defaultAboutCardTitle = 'Inverter Like New';
  static const String defaultAboutSheetTitle = 'Giới thiệu về Inverter Like New';
  static const String defaultAboutDescription =
      'Đơn vị chuyên sâu trong sửa chữa, bảo trì và bảo hành biến tần năng lượng mặt trời & công nghiệp tại Việt Nam với quy trình minh bạch, thiết bị đo kiểm chuẩn hãng và đội ngũ kỹ sư giàu kinh nghiệm.';
  static const String defaultAboutWorkshopName = 'Trung tâm kỹ thuật LikeNew';
  static const double workshopLatitude = 10.854611;
  static const double workshopLongitude = 106.703212;

  String _hotlineNumber = defaultHotlinePhone;
  String _hotlineLabel = 'Liên hệ kỹ thuật';
  String _workshopAddress = defaultWorkshopAddress;
  String _workingHours = '08:00 - 18:00 (Thứ 2 - Thứ 7)';
  String? _workshopMapUrl;
  double _workshopLat = workshopLatitude;
  double _workshopLng = workshopLongitude;

  bool _aboutVisible = true;
  String _aboutSectionTitle = defaultAboutSectionTitle;
  String _aboutCardTitle = defaultAboutCardTitle;
  String _aboutSheetTitle = defaultAboutSheetTitle;
  String _aboutDescription = defaultAboutDescription;
  List<String> _aboutHighlights = const [];
  String? _aboutImageUrl;
  String _aboutWorkshopName = defaultAboutWorkshopName;
  String? _aboutWebsiteUrl;
  String? _aboutEmail;
  String? _zaloUrl;

  @override
  void initState() {
    super.initState();
    _fetchWorkflowSteps();
    _fetchBanners();
    _fetchServiceCatalog();
    _fetchSupportConfig();
    if (widget.isGuest) {
      _isLoading = false;
    } else {
      _fetchOrders();
      _fetchActiveWarranties();
      _fetchQuotations();
      _fetchAccountProfile();
      _fetchMyFeedbacks();
      _fetchPortalNotifications();
      _fetchSupportChatUnreadCount();
      _bindSupportChatRealtime();
    }
  }

  void _openAuthPage({required bool isRegister}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoginPage(
          initialAuthMode: isRegister ? 'register' : 'login',
          allowBackToExplore: true,
        ),
      ),
    );
  }

  bool _requireLogin(String featureName) {
    if (!widget.isGuest) return true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          key: const ValueKey('guest_login_required_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1C3357)
                      : const Color(0xFFEAF2FE),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.lock,
                  color: isDark
                      ? AppColors.brandCyan
                      : const Color(0xFF1769E0),
                  size: 26,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Yêu cầu đăng nhập',
                style: AppTypography.primary(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : const Color(0xFF132668),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Vui lòng đăng nhập hoặc đăng ký tài khoản khách hàng để sử dụng chức năng $featureName.',
                textAlign: TextAlign.center,
                style: AppTypography.primary(
                  fontSize: 13.5,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : const Color(0xFF64748B),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('guest_sheet_register_btn'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _openAuthPage(isRegister: true);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark
                            ? AppColors.brandCyan
                            : const Color(0xFF1769E0),
                        side: BorderSide(
                          color: isDark
                              ? AppColors.brandCyan
                              : const Color(0xFF428BF2),
                          width: 1.3,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        'Đăng ký',
                        style: AppTypography.primary(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.brandCyan
                              : const Color(0xFF1769E0),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      key: const ValueKey('guest_sheet_login_btn'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _openAuthPage(isRegister: false);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1769E0),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        'Đăng nhập',
                        style: AppTypography.primary(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return false;
  }

  Future<void> _fetchWorkflowSteps() async {
    try {
      final api = context.read<AuthProvider>().api;
      final data = await api.get('/api/v1/portal/repair-workflow/steps');
      if (data is List && data.isNotEmpty && mounted) {
        setState(() {
          _workflowSteps = data
              .whereType<Map<String, dynamic>>()
              .map(RepairWorkflowStep.fromJson)
              .toList();
        });
      }
    } catch (_) {
      // Keep default workflow steps on failure
    }
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    if (_isFeedbackPageOpen) {
      _feedbackPageTick.value++;
    }
    if (_isWarrantyPageOpen) {
      _warrantyPageTick.value++;
    }
  }

  @override
  void dispose() {
    _supportChatMsgSub?.cancel();
    _searchController.dispose();
    _feedbackContentController.dispose();
    _feedbackContactEmailController.dispose();
    _feedbackContactPhoneController.dispose();
    _feedbackPageTick.dispose();
    _warrantyPageTick.dispose();
    _isHeaderScrolled.dispose();
    super.dispose();
  }

  Future<void> _fetchActiveWarranties() async {
    if (widget.isGuest) return;
    if (mounted) {
      setState(() => _isLoadingWarranties = true);
    }
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get('/api/v1/customer/warranties');
      final rawList = res is Map<String, dynamic> && res['data'] is List
          ? res['data'] as List
          : (res is List ? res : null);
      if (rawList != null && mounted) {
        final parsed = rawList
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        setState(() {
          _activeWarranties = parsed;
          _warrantiesLoadedFromApi = true;
          _isLoadingWarranties = false;
        });
        return;
      }
    } catch (_) {
      // Fallback gracefully to order-derived warranty list when offline/mocked
    }
    if (mounted) {
      setState(() => _isLoadingWarranties = false);
    }
  }

  List<Map<String, dynamic>> get _resolvedActiveWarranties {
    if (_warrantiesLoadedFromApi) {
      return _activeWarranties;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final items = <Map<String, dynamic>>[];
    for (final o in _orders) {
      final st = (o['status'] ?? '').toString().toUpperCase();
      if (st == 'CANCELLED' || st == 'RETURNED') continue;

      final isWarrantyFlag = o['underWarranty'] == true;
      final isFinished = st == 'COMPLETED' || st == 'DELIVERED';
      if (!isWarrantyFlag && !isFinished) continue;

      DateTime? expiry;
      final rawExpiry = o['warrantyExpiry']?.toString();
      if (rawExpiry != null && rawExpiry.trim().isNotEmpty) {
        final parsed = DateTime.tryParse(rawExpiry.trim());
        if (parsed != null) {
          expiry = DateTime(parsed.year, parsed.month, parsed.day);
        }
      }

      DateTime? start;
      final startRaw =
          (o['deliveredAt'] ?? o['completedAt'] ?? o['receivedAt'] ?? '')
              .toString();
      if (startRaw.isNotEmpty) {
        final parsed = DateTime.tryParse(startRaw);
        if (parsed != null) {
          final local = parsed.toLocal();
          start = DateTime(local.year, local.month, local.day);
        }
      }

      if (expiry == null && isFinished && start != null) {
        expiry = DateTime(start.year, start.month + 6, start.day);
      }

      if (expiry != null && today.isAfter(expiry)) {
        continue;
      }

      final daysRemaining = expiry?.difference(today).inDays;
      final orderCode = (o['orderCode'] ?? '').toString();
      items.add({
        'deviceId': o['id']?.toString() ?? '',
        'orderId': o['id']?.toString() ?? '',
        'orderCode': orderCode,
        'warrantyCode': orderCode.isNotEmpty ? 'BH-$orderCode' : '',
        'deviceName': _resolveOrderTitle(o),
        'deviceType': (o['deviceType'] ?? '').toString(),
        'serialNumber': (o['serialNumber'] ?? '').toString(),
        'description': (o['description'] ?? '').toString(),
        'status': st,
        'statusLabel': (o['statusLabel'] ?? o['friendlyStatus'] ?? '').toString(),
        'warrantyStartDate': start?.toIso8601String(),
        'warrantyExpiry': expiry?.toIso8601String(),
        'daysRemaining': daysRemaining,
        'warrantyPackageLabel': expiry != null ? 'Bảo hành 6 tháng' : null,
        'deliveredAt': o['deliveredAt'],
        'completedAt': o['completedAt'],
        'receivedAt': o['receivedAt'],
      });
    }
    return items;
  }

  bool _handlePortalBodyScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical || notification.depth != 0) {
      return false;
    }
    final scrolled = notification.metrics.pixels > 8;
    if (_isHeaderScrolled.value != scrolled) {
      _isHeaderScrolled.value = scrolled;
    }
    return false;
  }

  Future<void> _fetchOrders() async {
    if (widget.isGuest) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final api = context.read<AuthProvider>().api;
    try {
      final res = await api.get('/api/v1/customer/orders');
      if (!mounted) return;

      if (res is Map<String, dynamic> && res['content'] is List) {
        setState(() {
          _orders = List<Map<String, dynamic>>.from(res['content'] as List);
          _isLoading = false;
        });
      } else {
        setState(() {
          _orders = [];
          _isLoading = false;
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải danh sách đơn hàng. Vui lòng thử lại.';
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchQuotations() async {
    if (widget.isGuest) return;
    final api = context.read<AuthProvider>().api;
    try {
      final res = await api.get(
        '/api/v1/customer/quotations',
        queryParameters: {'size': 50},
      );
      if (!mounted) return;
      if (res is Map<String, dynamic> && res['content'] is List) {
        setState(() {
          _quotations = (res['content'] as List)
              .whereType<Map<String, dynamic>>()
              .map(RepairQuotationModel.fromJson)
              .toList();
        });
      }
    } catch (_) {
      // Bỏ qua nếu chưa có báo giá
    }
  }

  Future<void> _fetchBanners() async {
    final api = context.read<AuthProvider>().api;
    try {
      final res = await api.get('/api/v1/banners');
      final rawList = res is Map<String, dynamic> && res['content'] is List
          ? res['content'] as List
          : (res is List ? res : const []);
      final loaded = rawList
          .whereType<Map<String, dynamic>>()
          .map((item) {
            try {
              return AppBanner.fromJson(item);
            } catch (_) {
              return null;
            }
          })
          .whereType<AppBanner>()
          .where((b) => b.isActive)
          .toList();
      if (!mounted) return;
      setState(() {
        _banners = loaded.isNotEmpty ? loaded : const [AppBanner.defaultBanner];
        _isLoadingBanners = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (_banners.isEmpty) {
          _banners = const [AppBanner.defaultBanner];
        }
        _isLoadingBanners = false;
      });
    }
  }

  Future<void> _fetchServiceCatalog() async {
    final api = context.read<AuthProvider>().api;
    try {
      final res = await api.get('/api/v1/portal/services');
      final rawList = res is Map<String, dynamic> && res['data'] is List
          ? res['data'] as List
          : (res is List ? res : const []);
      final loaded = rawList
          .whereType<Map<String, dynamic>>()
          .map((item) {
            try {
              return ServiceCatalogItem.fromJson(item);
            } catch (_) {
              return null;
            }
          })
          .whereType<ServiceCatalogItem>()
          .where((s) => s.isActive && s.title.isNotEmpty)
          .toList()
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      if (!mounted) return;
      if (loaded.isNotEmpty) {
        setState(() {
          _serviceCatalog = loaded;
        });
      }
    } catch (_) {
      // Keep default catalog items on offline/failure
    }
  }

  Future<void> _openServiceDetailPage(ServiceCatalogItem service) async {
    if (service.code.trim().toLowerCase() == 'warranty') {
      await _openWarrantyPage();
      return;
    }
    final baseUrl = context.read<AuthProvider>().api.activeBaseUrl;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (detailCtx) => CustomerServiceDetailPage(
          service: service,
          baseUrl: baseUrl,
          onBookNow: () => _handleBookFromServiceDetail(detailCtx, service),
          onContactConsult: _showContactOptionsSheet,
        ),
      ),
    );
  }

  Future<void> _handleBookFromServiceDetail(
    BuildContext sheetContext,
    ServiceCatalogItem service,
  ) async {
    if (!_requireLogin('đặt lịch ${service.title}')) return;
    final defaultAddress =
        (_accountProfile?['companyAddress']?.toString() ?? '').trim();
    final requestCode = await showCustomerServiceBookingSheet(
      context: sheetContext,
      service: service,
      defaultAddress: defaultAddress,
    );
    if (requestCode == null || !mounted || !sheetContext.mounted) return;
    await showDialog<void>(
      context: sheetContext,
      builder: (dialogCtx) => AlertDialog(
        key: const ValueKey('service_detail_booking_success_dialog'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Đặt lịch thành công',
          style: AppTypography.primary(
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Yêu cầu "${service.title}" (Mã: $requestCode) đã được gửi tới bộ phận kỹ thuật Inverter Like New.',
          style: AppTypography.primary(fontSize: 14, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              _openSupportChatPage();
            },
            child: const Text('Chat kỹ thuật'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1769E0),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleCustomerBannerAction(AppBannerButton btn) async {
    if (btn.actionType == 'BOOKING') {
      _showNewRequestDialog();
    } else if (btn.actionType == 'REPAIR_ORDER') {
      if (!_requireLogin('theo dõi đơn hàng sửa chữa')) return;
      if (mounted) setState(() => _currentNavIndex = 1);
    } else if (btn.actionType == 'SCREEN') {
      final value = (btn.actionValue ?? '').trim().toLowerCase();
      if (!mounted) return;
      if (value.contains('profile') ||
          value.contains('hồ sơ') ||
          value.contains('cá nhân') ||
          value.contains('setting') ||
          value.contains('cài đặt')) {
        setState(() => _currentNavIndex = 3);
      } else if (value.contains('notification') || value.contains('thông báo')) {
        await _openNotificationsPage();
      } else if (value.contains('service') || value.contains('dịch vụ')) {
        setState(() => _currentNavIndex = 2);
      } else if (value.contains('order') || value.contains('đơn hàng')) {
        if (!_requireLogin('theo dõi đơn hàng sửa chữa')) return;
        setState(() => _currentNavIndex = 1);
      } else if (value.contains('feedback') || value.contains('phản hồi')) {
        await _openFeedbackPage();
      } else if (value.contains('warranty') || value.contains('bảo hành')) {
        await _openWarrantyPage();
      } else if (value.contains('support') || value.contains('hỗ trợ')) {
        await _openSupportPage();
      } else {
        setState(() => _currentNavIndex = 0);
      }
    }
  }

  RepairQuotationModel? _findQuotationForOrder(String orderId) {
    final matching = _quotations
        .where((q) => q.items.any((it) => it.repairOrderId == orderId))
        .toList();
    if (matching.isEmpty) return null;
    for (final q in matching) {
      if (q.status == 'SENT') return q;
    }
    for (final q in matching) {
      if (q.status == 'APPROVED' || q.status == 'PARTIAL_APPROVED') return q;
    }
    return matching.first;
  }

  void _openQuotationModal(
    RepairQuotationModel quotation, {
    String? initialOrderId,
  }) {
    showCustomerQuotationSheet(
      context: context,
      quotation: quotation,
      hotlineNumber: _hotlineNumber,
      initialOrderId: initialOrderId,
      onMakeCall: _makePhoneCall,
      onUpdated: (updated) {
        if (!mounted) return;
        setState(() {
          final idx = _quotations.indexWhere((q) => q.id == updated.id);
          if (idx >= 0) {
            _quotations[idx] = updated;
          } else {
            _quotations.insert(0, updated);
          }
        });
        _fetchOrders();
      },
    );
  }

  Widget _buildPendingQuotationsBanners() {
    final pending = _quotations.where((q) => q.status == 'SENT').toList();
    final payable = _quotations
        .where(
          (q) =>
              (q.status == 'APPROVED' || q.status == 'PARTIAL_APPROVED') &&
              q.totalApprovedAmount > 0 &&
              !q.hasVerifiedPayment,
        )
        .toList();
    if (pending.isEmpty && payable.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        ...pending.map(
          (q) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFCD34D)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDE047),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Chờ xác nhận',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Báo giá ${q.quoteCode} (${q.items.length} thiết bị)',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Chi phí dự kiến: ${formatVnd(q.totalEstimatedAmount)} • ${q.items.map((e) => e.orderCode).join(', ')}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF143266),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => _openQuotationModal(q),
                    icon: const Icon(LucideIcons.fileText, size: 16),
                    label: const Text(
                      'Xem & Xác nhận báo giá ngay',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ...payable.map(
          (q) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF93C5FD)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q.hasPendingProof
                            ? '${q.quoteCode} • Đang đối soát CK'
                            : '${q.quoteCode} • Chờ thanh toán',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E3A8A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tổng duyệt: ${formatVnd(q.totalApprovedAmount)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _openQuotationModal(q),
                  child: Text(
                    q.hasPendingProof ? 'Xem chứng từ' : 'VietQR / Tải CK',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Future<void> _fetchSupportConfig() async {
    final api = context.read<AuthProvider>().api;
    try {
      final raw = await api.get('/api/v1/portal/support-info');
      if (!mounted) return;
      final res = raw is Map<String, dynamic> &&
              raw['data'] is Map<String, dynamic>
          ? raw['data'] as Map<String, dynamic>
          : raw;
      if (res is Map<String, dynamic>) {
        setState(() {
          final hNum = res['hotlineNumber']?.toString().trim();
          if (hNum != null && hNum.isNotEmpty && hNum != '0909000000') {
            _hotlineNumber = hNum;
          } else {
            _hotlineNumber = defaultHotlinePhone;
          }
          final hLbl = res['hotlineLabel']?.toString().trim();
          if (hLbl != null &&
              hLbl.isNotEmpty &&
              !hLbl.toLowerCase().contains('hotline')) {
            _hotlineLabel = hLbl;
          } else {
            _hotlineLabel = 'Liên hệ kỹ thuật';
          }
          final addr = res['workshopAddress']?.toString().trim();
          if (addr != null &&
              addr.isNotEmpty &&
              !addr.contains('Trung tâm kỹ thuật sửa chữa thiết bị công nghiệp') &&
              !addr.contains('Văn Khê')) {
            _workshopAddress = addr;
          } else {
            _workshopAddress = defaultWorkshopAddress;
          }

          final hours = res['workingHours']?.toString().trim();
          if (hours != null && hours.isNotEmpty) {
            _workingHours = hours;
          }

          final mUrl = res['mapUrl']?.toString().trim();
          if (mUrl != null && mUrl.isNotEmpty) {
            _workshopMapUrl = mUrl;
          }
          final latVal = res['latitude'];
          if (latVal is num) {
            _workshopLat = latVal.toDouble();
          }
          final lngVal = res['longitude'];
          if (lngVal is num) {
            _workshopLng = lngVal.toDouble();
          }

          final visibleVal = res['aboutVisible'];
          if (visibleVal is bool) {
            _aboutVisible = visibleVal;
          }
          final sectionTitle = res['aboutSectionTitle']?.toString().trim();
          if (sectionTitle != null && sectionTitle.isNotEmpty) {
            _aboutSectionTitle = sectionTitle;
          }
          final cardTitle = res['aboutCardTitle']?.toString().trim();
          if (cardTitle != null && cardTitle.isNotEmpty) {
            _aboutCardTitle = cardTitle;
          }
          final sheetTitle = res['aboutSheetTitle']?.toString().trim();
          if (sheetTitle != null && sheetTitle.isNotEmpty) {
            _aboutSheetTitle = sheetTitle;
          }
          final aboutDesc = res['aboutDescription']?.toString().trim();
          if (aboutDesc != null && aboutDesc.isNotEmpty) {
            _aboutDescription = aboutDesc;
          }
          final rawHighlights = res['aboutHighlights'];
          if (rawHighlights is List) {
            _aboutHighlights = rawHighlights
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList();
          }
          if (res.containsKey('aboutImageUrl')) {
            final imgUrl = res['aboutImageUrl']?.toString().trim();
            _aboutImageUrl = (imgUrl != null && imgUrl.isNotEmpty) ? imgUrl : null;
          }
          final workshopName = res['aboutWorkshopName']?.toString().trim();
          if (workshopName != null && workshopName.isNotEmpty) {
            _aboutWorkshopName = workshopName;
          }
          if (res.containsKey('aboutWebsiteUrl')) {
            final website = res['aboutWebsiteUrl']?.toString().trim();
            _aboutWebsiteUrl =
                (website != null && website.isNotEmpty) ? website : null;
          }
          if (res.containsKey('aboutEmail')) {
            final email = res['aboutEmail']?.toString().trim();
            _aboutEmail = (email != null && email.isNotEmpty) ? email : null;
          }
          if (res.containsKey('zaloUrl')) {
            final zalo = res['zaloUrl']?.toString().trim();
            _zaloUrl = (zalo != null && zalo.isNotEmpty) ? zalo : null;
          }
        });
      }
    } catch (_) {
      // Giữ thông tin hỗ trợ mặc định nếu endpoint không phản hồi
    }
  }

  Future<void> _fetchAccountProfile() async {
    if (widget.isGuest) return;
    final api = context.read<AuthProvider>().api;
    try {
      final res = await api.get('/api/v1/customer/account-profile');
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        final data = res.containsKey('data') && res['data'] is Map<String, dynamic>
            ? res['data'] as Map<String, dynamic>
            : res;
        setState(() {
          _accountProfile = data;
        });
      }
    } catch (_) {
      // Giữ thông tin cơ bản từ auth nếu không tải được profile mở rộng
    }
  }

  // Phone Call Launcher
  Future<void> _makePhoneCall(String phoneNumber) async {
    final clean = phoneNumber.replaceAll(RegExp(r'[\s().-]'), '');
    final uri = Uri(scheme: 'tel', path: clean);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Không thể thực hiện cuộc gọi tới $phoneNumber')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi kết nối cuộc gọi tới $phoneNumber')),
        );
      }
    }
  }

  // Google Maps Navigation & Directions
  Future<void> _openGoogleMaps({bool directions = true}) async {
    // If admin configured a direct mapUrl and user wants to view map:
    if (!directions && _workshopMapUrl != null && _workshopMapUrl!.isNotEmpty) {
      final customUri = Uri.parse(_workshopMapUrl!);
      try {
        if (await canLaunchUrl(customUri)) {
          await launchUrl(customUri, mode: LaunchMode.externalApplication);
          return;
        }
      } catch (_) {}
    }

    final destination = Uri.encodeComponent(_workshopAddress);
    final urlString = directions
        ? 'https://www.google.com/maps/dir/?api=1&destination=$_workshopLat,$_workshopLng'
        : (_workshopMapUrl != null && _workshopMapUrl!.isNotEmpty
            ? _workshopMapUrl!
            : 'https://www.google.com/maps/search/?api=1&query=$destination');
    final uri = Uri.parse(urlString);

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        final geoUri = Uri.parse('geo:$_workshopLat,$_workshopLng?q=$destination');
        if (await canLaunchUrl(geoUri)) {
          await launchUrl(geoUri, mode: LaunchMode.externalApplication);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể mở ứng dụng bản đồ.')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lỗi khi mở bản đồ dẫn đường.')),
        );
      }
    }
  }

  // Google Street View Panorama
  Future<void> _openStreetView() async {
    final uri = Uri.parse('https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=$_workshopLat,$_workshopLng');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _openGoogleMaps(directions: false);
      }
    } catch (_) {
      _openGoogleMaps(directions: false);
    }
  }

  // Copy Workshop Address
  void _copyWorkshopAddress() {
    Clipboard.setData(ClipboardData(text: _workshopAddress));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(LucideIcons.checkCheck, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(child: Text('Đã sao chép địa chỉ xưởng vào bộ nhớ tạm')),
          ],
        ),
        duration: Duration(seconds: 2),
        backgroundColor: Color(0xFF0F172A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static String _translateStatusToVietnamese(String status, [String? rawLabel]) {
    final normalizedStatus = status.trim().toUpperCase();
    if (rawLabel != null && rawLabel.trim().isNotEmpty) {
      final cleanLabel = rawLabel.trim();
      final upperLabel = cleanLabel.toUpperCase();
      const rawCodes = {
        'PENDING',
        'WAITING_FOR_CHECK',
        'CHECKING',
        'CHECKED',
        'IN_PROGRESS',
        'COMPLETED',
        'DELIVERED',
        'CANCELLED',
        'RETURNED',
      };
      if (!rawCodes.contains(upperLabel)) {
        return cleanLabel.replaceAll('test', 'kiểm tra');
      }
    }
    switch (normalizedStatus) {
      case 'PENDING':
        return 'Chưa kiểm tra';
      case 'WAITING_FOR_CHECK':
        return 'Chờ kiểm tra';
      case 'CHECKING':
        return 'Đang kiểm tra';
      case 'CHECKED':
        return 'Đã kiểm tra';
      case 'IN_PROGRESS':
        return 'Đang sửa';
      case 'COMPLETED':
        return 'Hoàn thành';
      case 'DELIVERED':
        return 'Có thể hoàn thành';
      case 'CANCELLED':
        return 'Đã hủy';
      case 'RETURNED':
        return 'Đã trả hàng';
      default:
        return 'Đang xử lý';
    }
  }

  static String _resolveOrderTitle(Map<String, dynamic> ord) {
    final deviceName = (ord['deviceName'] ?? '').toString().trim();
    final deviceType = (ord['deviceType'] ?? '').toString().trim();
    if (deviceName.isNotEmpty) {
      if (deviceType.isNotEmpty && !deviceName.toLowerCase().contains(deviceType.toLowerCase())) {
        return '$deviceName ($deviceType)';
      }
      return deviceName;
    }
    if (deviceType.isNotEmpty) {
      return deviceType;
    }
    final orderTitle = (ord['orderTitle'] ?? '').toString().trim();
    if (orderTitle.isNotEmpty && orderTitle != 'Đơn sửa chữa') {
      return orderTitle;
    }
    final devices = ord['devices'];
    if (devices is List && devices.isNotEmpty && devices.first is Map) {
      final firstDev = devices.first as Map;
      final firstDevName = (firstDev['deviceName'] ?? firstDev['modelName'] ?? '').toString().trim();
      final firstDevType = (firstDev['deviceType'] ?? firstDev['model'] ?? '').toString().trim();
      if (firstDevName.isNotEmpty) {
        return firstDevType.isNotEmpty && !firstDevName.toLowerCase().contains(firstDevType.toLowerCase())
            ? '$firstDevName ($firstDevType)'
            : firstDevName;
      }
      if (firstDevType.isNotEmpty) {
        return firstDevType;
      }
    }
    final desc = (ord['description'] ?? '').toString().trim();
    if (desc.isNotEmpty) {
      return desc;
    }
    if (orderTitle.isNotEmpty) {
      return orderTitle;
    }
    return 'Đơn sửa chữa thiết bị';
  }

  static String _formatVietnameseDate(String? raw, {bool includeTime = false}) {
    if (raw == null || raw.trim().isEmpty) return '';
    final clean = raw.trim();
    String timeStr = '';
    if (includeTime && clean.contains('T')) {
      final timePart = clean.split('T')[1].split('+')[0].split('Z')[0];
      final timeSegments = timePart.split(':');
      if (timeSegments.length >= 2) {
        timeStr = '${timeSegments[0]}:${timeSegments[1]} ';
      }
    }
    final datePart = clean.split('T').first.split(' ').first;
    final parts = datePart.split('-');
    if (parts.length == 3 && parts[0].length == 4) {
      return '$timeStr${parts[2]}/${parts[1]}/${parts[0]}';
    }
    return '$timeStr$datePart';
  }

  // Filtered orders getter
  List<Map<String, dynamic>> get _filteredOrders {
    return _orders.where((ord) {
      final code = (ord['orderCode'] ?? '').toString().toLowerCase();
      final title = _resolveOrderTitle(ord).toLowerCase();
      final serial = (ord['serialNumber'] ?? '').toString().toLowerCase();
      final desc = (ord['description'] ?? '').toString().toLowerCase();
      final devType = (ord['deviceType'] ?? '').toString().toLowerCase();
      final devName = (ord['deviceName'] ?? '').toString().toLowerCase();
      final status = (ord['status'] ?? '').toString().toUpperCase();
      final q = _searchQuery.trim().toLowerCase();

      // Search query filter
      if (q.isNotEmpty &&
          !code.contains(q) &&
          !title.contains(q) &&
          !serial.contains(q) &&
          !devType.contains(q) &&
          !devName.contains(q) &&
          !desc.contains(q)) {
        return false;
      }

      // Status filter
      if (_selectedFilter == 'IN_PROGRESS') {
        final match = status == 'PENDING' ||
            status == 'WAITING_FOR_CHECK' ||
            status == 'CHECKING' ||
            status == 'CHECKED' ||
            status == 'IN_PROGRESS';
        if (!match) return false;
      } else if (_selectedFilter == 'PENDING') {
        if (status != 'PENDING' && status != 'WAITING_FOR_CHECK') return false;
      } else if (_selectedFilter == 'CHECKING') {
        if (status != 'CHECKING' && status != 'CHECKED') return false;
      } else if (_selectedFilter == 'REPAIRING') {
        if (status != 'IN_PROGRESS') return false;
      } else if (_selectedFilter == 'COMPLETED') {
        if (status != 'COMPLETED' && status != 'DELIVERED') return false;
      } else if (_selectedFilter == 'DELIVERED') {
        if (status != 'DELIVERED') return false;
      } else if (_selectedFilter == 'HISTORY') {
        final match = status == 'DELIVERED' || status == 'COMPLETED' || status == 'CANCELLED' || status == 'RETURNED';
        if (!match) return false;
      }

      // Time filter
      if (_selectedTimeFilter != 'ALL') {
        final rawDate = (ord['receivedAt'] ?? ord['receivedDate'] ?? ord['updatedAt'] ?? '').toString();
        if (rawDate.isNotEmpty) {
          final dt = DateTime.tryParse(rawDate);
          if (dt != null) {
            final now = DateTime.now();
            if (_selectedTimeFilter == '30_DAYS') {
              final diff = now.difference(dt).inDays;
              if (diff < 0 || diff > 30) return false;
            } else if (_selectedTimeFilter == 'THIS_MONTH') {
              if (dt.month != now.month || dt.year != now.year) return false;
            } else if (_selectedTimeFilter == '3_MONTHS') {
              final diff = now.difference(dt).inDays;
              if (diff < 0 || diff > 90) return false;
            } else if (_selectedTimeFilter == 'THIS_YEAR') {
              if (dt.year != now.year) return false;
            }
          }
        }
      }

      // Device type filter
      if (_selectedDeviceType != 'ALL') {
        final dt = (ord['deviceType'] ?? ord['deviceName'] ?? '').toString().trim().toLowerCase();
        if (dt != _selectedDeviceType.toLowerCase()) return false;
      }

      return true;
    }).toList();
  }

  int get _inProgressCount => _orders.where((o) {
        final s = (o['status'] ?? '').toString().toUpperCase();
        return s == 'PENDING' ||
            s == 'WAITING_FOR_CHECK' ||
            s == 'CHECKING' ||
            s == 'CHECKED' ||
            s == 'IN_PROGRESS';
      }).length;



  int get _completedCount => _orders.where((o) {
        final s = (o['status'] ?? '').toString().toUpperCase();
        return s == 'COMPLETED' || s == 'DELIVERED';
      }).length;

  int get _deliveredCount => _orders.where((o) {
        final s = (o['status'] ?? '').toString().toUpperCase();
        return s == 'DELIVERED';
      }).length;

  List<String> get _availableDeviceTypes {
    final set = <String>{};
    for (final ord in _orders) {
      final t = (ord['deviceType'] ?? ord['deviceName'] ?? '').toString().trim();
      if (t.isNotEmpty) set.add(t);
    }
    return set.toList();
  }

  // Extract initials for business avatar
  String _getInitials(String name) {
    if (name.trim().isEmpty) return 'CT';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(LucideIcons.logOut, color: Color(0xFFEF4444)),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Đăng xuất tài khoản',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
            ),
          ],
        ),
        content: const Text(
          'Bạn có chắc chắn muốn đăng xuất khỏi Cổng Khách Hàng theo dõi sửa chữa thiết bị?',
          style: TextStyle(fontSize: 14, height: 1.4, color: Color(0xFF475569)),
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF475569),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Ở lại'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await widget.onLogout();
    }
  }

  // Contact bottom sheet triggered from the center "Liên hệ" navbar button:
  // displays 2 options: in-app Chat & Direct hotline call.
  void _showContactOptionsSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? AppColors.surfaceDark : Colors.white;
    final titleColor = isDark
        ? AppColors.textPrimaryDark
        : const Color(0xFF0F172A);
    final subtitleColor = isDark
        ? AppColors.textSecondaryDark
        : const Color(0xFF64748B);

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          key: const ValueKey('customer_contact_options_sheet'),
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.borderDark
                        : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    LucideIcons.headset,
                    color: Color(0xFF2563EB),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Liên hệ hỗ trợ',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: titleColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Chọn hình thức liên hệ thuận tiện nhất cho Quý khách:',
                style: TextStyle(fontSize: 12.5, color: subtitleColor),
              ),
              const SizedBox(height: 16),

              // Option 1: Chat trực tiếp trong ứng dụng
              InkWell(
                key: const ValueKey('contact_option_chat'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openSupportChatPage();
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF172554).withValues(alpha: 0.45)
                        : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF1D4ED8).withValues(alpha: 0.5)
                          : const Color(0xFFBFDBFE),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            Icon(
                              LucideIcons.messageCircle,
                              color: isDark
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF2563EB),
                              size: 28,
                            ),
                            if (!widget.isGuest && _supportChatUnreadCount > 0)
                              Positioned(
                                top: -2,
                                right: -4,
                                child: Container(
                                  key: const ValueKey('contact_option_chat_badge'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4.5,
                                    vertical: 1,
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 16,
                                    minHeight: 16,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEF4444),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isDark
                                          ? const Color(0xFF172554)
                                          : const Color(0xFFEFF6FF),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      _supportChatUnreadCount > 9
                                          ? '9+'
                                          : '$_supportChatUnreadCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        height: 1.0,
                                      ),
                                    ),
                                  ),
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
                            Text(
                              'Chat',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E3A8A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Nhắn tin trực tiếp với đội ngũ kỹ thuật viên & CSKH ngay trong ứng dụng.',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? const Color(0xFF93C5FD)
                                    : const Color(0xFF3B82F6),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: Color(0xFF2563EB),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Option 2: Liên hệ trực tiếp (gọi điện hotline)
              InkWell(
                key: const ValueKey('contact_option_direct_call'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _makePhoneCall(_hotlineNumber);
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF064E3B).withValues(alpha: 0.4)
                        : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF10B981).withValues(alpha: 0.5)
                          : const Color(0xFFA7F3D0),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: Center(
                          child: Icon(
                            LucideIcons.phoneCall,
                            color: isDark
                                ? const Color(0xFF34D399)
                                : const Color(0xFF10B981),
                            size: 26,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Liên hệ trực tiếp',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF065F46),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$_hotlineLabel: $_hotlineNumber\nGọi điện trực tiếp tới kỹ thuật viên để được hỗ trợ ngay.',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? const Color(0xFF6EE7B7)
                                    : const Color(0xFF059669),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: Color(0xFF10B981),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Option 3: Nhắn qua Zalo
              InkWell(
                key: const ValueKey('contact_option_zalo'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openZaloSupport();
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0C4A6E).withValues(alpha: 0.4)
                        : const Color(0xFFF0F9FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF0284C7).withValues(alpha: 0.5)
                          : const Color(0xFFBAE6FD),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: Center(
                          child: SvgPicture.asset(
                            'assets/icons/zalo.svg',
                            width: 32,
                            height: 32,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nhắn qua Zalo',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF0C4A6E),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Mở Zalo hỗ trợ kỹ thuật nhanh bằng số $_hotlineNumber.',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? const Color(0xFF7DD3FC)
                                    : const Color(0xFF0369A1),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: Color(0xFF0284C7),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Option 4: Gửi Email hỗ trợ
              InkWell(
                key: const ValueKey('contact_option_email'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openEmailSupport();
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF78350F).withValues(alpha: 0.35)
                        : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFFD97706).withValues(alpha: 0.5)
                          : const Color(0xFFFDE68A),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: Center(
                          child: SvgPicture.asset(
                            'assets/icons/gmail.svg',
                            width: 30,
                            height: 30,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Gửi Email hỗ trợ',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF78350F),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _aboutEmail != null
                                  ? 'Gửi thư đến $_aboutEmail hoặc nhận phản hồi qua Email.'
                                  : 'Gửi phản hồi chi tiết và chọn nhận câu trả lời qua Email.',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? const Color(0xFFFCD34D)
                                    : const Color(0xFFB45309),
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: Color(0xFFD97706),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  String _resolvedZaloUrl() {
    if (_zaloUrl != null && _zaloUrl!.trim().isNotEmpty) {
      return _zaloUrl!.trim();
    }
    final digits = _hotlineNumber.replaceAll(RegExp(r'\D'), '');
    return 'https://zalo.me/$digits';
  }

  Future<void> _openZaloSupport() async {
    final uri = Uri.tryParse(_resolvedZaloUrl());
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openEmailSupport() async {
    if (_aboutEmail != null && _aboutEmail!.trim().isNotEmpty) {
      final uri = Uri(
        scheme: 'mailto',
        path: _aboutEmail!.trim(),
        queryParameters: {'subject': 'Yêu cầu hỗ trợ khách hàng - Inverter Like New'},
      );
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }
    setState(() {
      _feedbackPreferredChannel = 'EMAIL';
      _feedbackViewMode = 'CREATE';
    });
    await _openFeedbackPage();
  }

  String _feedbackChannelLabel(String? channel) {
    switch ((channel ?? 'IN_APP_CHAT').toUpperCase()) {
      case 'EMAIL':
        return 'Email';
      case 'ZALO':
        return 'Zalo';
      case 'IN_APP_CHAT':
      default:
        return 'Chat trực tiếp';
    }
  }

  Future<void> _openSupportChatPage({String? orderCode}) async {
    if (!_requireLogin('chat hỗ trợ kỹ thuật')) return;
    _isSupportChatPageOpen = true;
    final currentUnread = _supportChatUnreadCount;
    if (mounted && _supportChatUnreadCount > 0) {
      setState(() => _supportChatUnreadCount = 0);
    }
    try {
      final hasSpecificOrder =
          orderCode != null && orderCode.trim().isNotEmpty;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => hasSpecificOrder
              ? CustomerSupportChatPage(
                  hotlineNumber: _hotlineNumber,
                  hotlineLabel: _hotlineLabel,
                  onCallHotline: () => _makePhoneCall(_hotlineNumber),
                  imagePicker: _imagePicker,
                  initialOrders: _orders,
                  initialSelectedOrderCode: orderCode,
                )
              : CustomerSupportChatHubPage(
                  hotlineNumber: _hotlineNumber,
                  hotlineLabel: _hotlineLabel,
                  onCallHotline: () => _makePhoneCall(_hotlineNumber),
                  imagePicker: _imagePicker,
                  initialOrders: _orders,
                  initialUnreadCount: currentUnread,
                ),
        ),
      );
    } finally {
      _isSupportChatPageOpen = false;
      if (mounted && !widget.isGuest) {
        unawaited(_fetchSupportChatUnreadCount());
      }
    }
  }

  // New repair request sheet with 2 choices: Form entry & Hotline call
  void _showNewRequestDialog() {
    if (!_requireLogin('tạo yêu cầu sửa chữa')) return;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(LucideIcons.wrench, color: Color(0xFF2563EB), size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tạo yêu cầu gửi sửa thiết bị',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Chọn phương thức tiếp nhận máy thuận tiện nhất cho Quý khách:',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),

              // Option 1: Điền form gửi máy sửa chữa
              InkWell(
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showCreateOrderFormSheet();
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(LucideIcons.fileSpreadsheet, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Điền form gửi máy sửa chữa',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Nhập model, số serial và mô tả lỗi để kỹ thuật viên chuẩn bị linh kiện tiếp nhận.',
                              style: TextStyle(fontSize: 11, color: Color(0xFF3B82F6), height: 1.3),
                            ),
                          ],
                        ),
                      ),
                      const Icon(LucideIcons.chevronRight, size: 18, color: Color(0xFF2563EB)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Option 2: Gọi hotline hỗ trợ nhanh
              InkWell(
                onTap: () {
                  Navigator.of(ctx).pop();
                  _makePhoneCall(_hotlineNumber);
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(LucideIcons.phoneCall, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Gọi hotline hỗ trợ nhanh (24/7)',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF065F46)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$_hotlineLabel: $_hotlineNumber\nKết nối trực tiếp kỹ sư chuyên trách để tư vấn bắt bệnh từ xa.',
                              style: const TextStyle(fontSize: 11, color: Color(0xFF059669), height: 1.3),
                            ),
                          ],
                        ),
                      ),
                      const Icon(LucideIcons.chevronRight, size: 18, color: Color(0xFF10B981)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  // Interactive Form Sheet for online machine repair request
  void _showCreateOrderFormSheet() {
    final modelController = TextEditingController();
    final serialController = TextEditingController();
    final issueController = TextEditingController();
    final phoneController = TextEditingController();
    final addressController = TextEditingController(
      text: _accountProfile?['companyAddress']?.toString() ?? '',
    );
    final existingPhone = (_accountProfile?['phone']?.toString() ??
            context.read<AuthProvider>().currentUser?.phone ??
            '')
        .trim();
    final needsPhone = existingPhone.isEmpty;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.88,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(LucideIcons.fileSpreadsheet, size: 20, color: Color(0xFF2563EB)),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Điền form gửi máy sửa chữa',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                          Text(
                            'Hệ thống tiếp nhận & bố trí nhận máy cấp tốc',
                            style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 20, color: Color(0xFF94A3B8)),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text('Model / Loại máy (*)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                TextField(
                  controller: modelController,
                  decoration: InputDecoration(
                    hintText: 'Ví dụ: Schneider ATV310 7.5kW, Fuji Mega 15kW...',
                    hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Số Sê-ri (Serial number)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                TextField(
                  controller: serialController,
                  decoration: InputDecoration(
                    hintText: 'Nhập số serial trên tem máy (nếu có)',
                    hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Mô tả hiện tượng lỗi / sự cố (*)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                TextField(
                  controller: issueController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Ví dụ: Báo lỗi quá dòng OC, nổ bo công suất IGBT, mất nguồn điều khiển 24V...',
                    hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.all(14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Địa chỉ nhận thiết bị / Nhà xưởng', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                const SizedBox(height: 6),
                TextField(
                  controller: addressController,
                  decoration: InputDecoration(
                    hintText: 'Địa chỉ nhà xưởng hoặc ghi chú tự mang đến trung tâm',
                    hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                ),
                if (needsPhone) ...[
                  const SizedBox(height: 14),
                  const Text('Số điện thoại liên hệ (*)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                  const SizedBox(height: 6),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: 'Nhập SĐT để xưởng liên hệ xác nhận...',
                      hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    onPressed: () async {
                      final model = modelController.text.trim();
                      final serial = serialController.text.trim();
                      final issue = issueController.text.trim();
                      final address = addressController.text.trim();
                      final suppliedPhone = phoneController.text.trim();
                      if (model.isEmpty || issue.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Vui lòng nhập Model máy và mô tả lỗi thiết bị.'),
                            backgroundColor: Color(0xFFDC2626),
                          ),
                        );
                        return;
                      }
                      if (needsPhone && !RegExp(r'^[0-9+\s.-]{9,15}$').hasMatch(suppliedPhone)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Vui lòng nhập số điện thoại liên hệ hợp lệ (tối thiểu 9 chữ số).'),
                            backgroundColor: Color(0xFFDC2626),
                          ),
                        );
                        return;
                      }
                      final fullIssue = address.isNotEmpty
                          ? '$issue\nĐịa chỉ nhận thiết bị: $address'
                          : issue;
                      try {
                        final api = context.read<AuthProvider>().api;
                        final res = await api.post(
                          '/api/v1/customer/repair-requests',
                          body: {
                            'deviceName': model,
                            if (serial.isNotEmpty) 'serialNumber': serial,
                            'issueDescription': fullIssue,
                            'priority': 'NORMAL',
                            if (needsPhone) 'contactPhone': suppliedPhone,
                          },
                        );
                        if (needsPhone) {
                          _fetchAccountProfile();
                        }
                        if (!ctx.mounted) return;
                        final code = res is Map<String, dynamic>
                            ? res['requestCode']?.toString()
                            : null;
                        Navigator.of(ctx).pop();
                        _showRequestSuccessDialog(model, requestCode: code);
                      } on ApiException catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(e.message),
                            backgroundColor: const Color(0xFFDC2626),
                          ),
                        );
                      } catch (_) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Không thể gửi yêu cầu sửa chữa. Vui lòng thử lại.'),
                            backgroundColor: Color(0xFFDC2626),
                          ),
                        );
                      }
                    },
                    child: const Text('Gửi phiếu yêu cầu sửa chữa', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showRequestSuccessDialog(String model, {String? requestCode}) {
    final ticketCode = (requestCode != null && requestCode.isNotEmpty)
        ? requestCode
        : 'RQ-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(22),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Color(0xFFECFDF5),
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.checkCircle2, color: Color(0xFF10B981), size: 32),
            ),
            const SizedBox(height: 14),
            const Text(
              'Gửi yêu cầu thành công!',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Mã phiếu: #$ticketCode',
                style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace', color: Color(0xFF2563EB)),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Thiết bị "$model" đã được ghi nhận. Kỹ thuật viên sẽ liên hệ Quý khách trong vòng 15 phút để xác nhận phương án nhận máy tận nơi.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569), height: 1.4),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Đóng'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _makePhoneCall(_hotlineNumber);
                    },
                    icon: const Icon(LucideIcons.phoneCall, size: 14),
                    label: const Text('Gọi hotline', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Support & phone contact bottom sheet
  void _showSupportInfoSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(LucideIcons.headset, color: Color(0xFF2563EB), size: 22),
                  SizedBox(width: 10),
                  Text(
                    'Trung tâm dịch vụ & Hỗ trợ kỹ thuật',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(LucideIcons.phoneCall, color: Color(0xFF059669), size: 20),
                ),
                title: Text(_hotlineLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text(_hotlineNumber, style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.w600)),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _makePhoneCall(_hotlineNumber),
                  child: const Text('Gọi ngay'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Profile Modal / Dialog - Redesigned per Stitch Screen 3
  Future<void> _showProfileDialog() async {
    if (!_requireLogin('xem và chỉnh sửa hồ sơ cá nhân')) return;
    final auth = context.read<AuthProvider>();
    final api = auth.api;

    await _fetchAccountProfile();
    if (!mounted) return;

    final user = auth.currentUser;
    final contactName = (_accountProfile?['contactName']?.toString() ?? user?.name ?? '').trim();
    final contactPhone = (_accountProfile?['phone']?.toString() ?? user?.phone ?? '').trim();
    String backendEmail = (_accountProfile?['email']?.toString() ?? '').trim();
    if (backendEmail.isEmpty) {
      try {
        final meRes = await api.get('/api/v1/customer/me');
        if (!mounted) return;
        if (meRes is Map<String, dynamic>) {
          final meData = meRes.containsKey('data') && meRes['data'] is Map<String, dynamic>
              ? meRes['data'] as Map<String, dynamic>
              : meRes;
          backendEmail = (meData['email']?.toString() ?? '').trim();
        }
      } catch (_) {
        // Không ghi đè bằng username nếu backend chưa có email
      }
    }
    final emailController = TextEditingController(text: backendEmail);

    String? currentAvatarUrl = _accountProfile?['avatarUrl']?.toString() ?? user?.avatar;
    final rawCustomerName = (_accountProfile?['customerName']?.toString() ?? '').trim();
    final customerName = rawCustomerName.isNotEmpty
        ? rawCustomerName
        : (user?.name ?? 'Khách hàng');
    final initialCompanyName =
        (rawCustomerName.isNotEmpty && rawCustomerName != contactName)
            ? rawCustomerName
            : '';
    final companyNameController = TextEditingController(text: initialCompanyName);
    final customerCode = _accountProfile?['customerCode']?.toString() ?? '';
    final companyTaxCode = _accountProfile?['companyTaxCode']?.toString() ?? '';
    final companyAddress = _accountProfile?['companyAddress']?.toString() ?? '';
    final username = _accountProfile?['username']?.toString() ?? user?.username ?? '';

    bool isSaving = false;
    bool isUploadingAvatar = false;
    String? dialogError;
    String? dialogSuccess;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: !isSaving && !isUploadingAvatar,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final initials = _getInitials(
            contactName.isNotEmpty ? contactName : customerName,
          );

          Future<void> pickAndUploadAvatar(ImageSource source) async {
            try {
              final picked = await _imagePicker.pickImage(
                source: source,
                imageQuality: 85,
                maxWidth: 1024,
                maxHeight: 1024,
              );
              if (picked == null) return;

              final bytes = await picked.readAsBytes();
              if (bytes.lengthInBytes > 10 * 1024 * 1024) {
                setDialogState(() => dialogError = 'Dung lượng ảnh đại diện tối đa 10MB.');
                return;
              }

              setDialogState(() {
                isUploadingAvatar = true;
                dialogError = null;
                dialogSuccess = null;
              });

              final ext = picked.name.split('.').last.toLowerCase();
              final contentType = ext == 'png'
                  ? 'image/png'
                  : ext == 'webp'
                      ? 'image/webp'
                      : 'image/jpeg';
              final res = await api.postMultipart(
                '/api/v1/customer/avatar',
                fields: {},
                filename: picked.name,
                bytes: bytes,
                contentType: contentType,
              );

              final updatedData = res is Map<String, dynamic>
                  ? (res.containsKey('data') && res['data'] is Map<String, dynamic>
                      ? res['data'] as Map<String, dynamic>
                      : res)
                  : null;

              if (updatedData != null) {
                final newAvatar = updatedData['avatarUrl']?.toString();
                setState(() {
                  _accountProfile = updatedData;
                });
                auth.updateCurrentUser(
                  avatar: newAvatar,
                  name: updatedData['contactName']?.toString(),
                  phone: updatedData['phone']?.toString(),
                  email: updatedData['email']?.toString(),
                );
                setDialogState(() {
                  currentAvatarUrl = newAvatar;
                  isUploadingAvatar = false;
                  dialogSuccess = 'Cập nhật ảnh đại diện thành công!';
                });
              } else {
                setDialogState(() {
                  isUploadingAvatar = false;
                  dialogError = 'Phản hồi tải lên ảnh không hợp lệ.';
                });
              }
            } on ApiException catch (e) {
              setDialogState(() {
                isUploadingAvatar = false;
                dialogError = e.message;
              });
            } catch (_) {
              setDialogState(() {
                isUploadingAvatar = false;
                dialogError = 'Không thể tải lên ảnh đại diện. Vui lòng thử lại.';
              });
            }
          }

          void showSourceSelection() {
            if (isSaving || isUploadingAvatar) return;
            showModalBottomSheet<void>(
              context: ctx,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              builder: (sheetCtx) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cập nhật ảnh đại diện',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(LucideIcons.camera, color: Color(0xFF2563EB)),
                        ),
                        title: const Text('Chụp ảnh mới từ máy ảnh'),
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          pickAndUploadAvatar(ImageSource.camera);
                        },
                      ),
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(LucideIcons.image, color: Color(0xFF334155)),
                        ),
                        title: const Text('Chọn ảnh từ thư viện'),
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          pickAndUploadAvatar(ImageSource.gallery);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final sheetHeight = MediaQuery.of(ctx).size.height * 0.92;

          return Container(
            height: sheetHeight,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              children: [
                // Drag handle
                Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                // Modal Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFDBEAFE)),
                        ),
                        child: const Icon(LucideIcons.userCog, color: Color(0xFF2563EB), size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Thông tin tài khoản',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                            ),
                            Text(
                              'Cổng giám sát sửa chữa thiết bị tự động hoá',
                              style: TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(LucideIcons.x, size: 20, color: Color(0xFF64748B)),
                        onPressed: isSaving || isUploadingAvatar ? null : () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // Scrollable Content
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    children: [
                      if (dialogError != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFECACA)),
                          ),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.alertCircle, size: 16, color: Color(0xFFDC2626)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(dialogError!, style: const TextStyle(color: Color(0xFF991B1B), fontSize: 13)),
                              ),
                            ],
                          ),
                        ),
                      if (dialogSuccess != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.checkCircle2, size: 16, color: Color(0xFF059669)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(dialogSuccess!, style: const TextStyle(color: Color(0xFF065F46), fontSize: 13, fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),

                      // Avatar & Identity Section
                      Center(
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: showSourceSelection,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 88,
                                    height: 88,
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const LinearGradient(
                                        colors: [Color(0xFF1D4ED8), Color(0xFF2563EB), Color(0xFF38BDF8)],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF2563EB).withValues(alpha: 0.3),
                                          blurRadius: 16,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: ClipOval(
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          (currentAvatarUrl != null && currentAvatarUrl!.isNotEmpty)
                                              ? Image.network(
                                                  context.read<AuthProvider>().api.resolveUrl(currentAvatarUrl!),
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (c, e, s) => Container(
                                                    color: const Color(0xFF0F172A),
                                                    alignment: Alignment.center,
                                                    child: Text(
                                                      initials,
                                                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white),
                                                    ),
                                                  ),
                                                )
                                              : Container(
                                                  color: const Color(0xFF0F172A),
                                                  alignment: Alignment.center,
                                                  child: Text(
                                                    initials,
                                                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white),
                                                  ),
                                                ),
                                          if (isUploadingAvatar)
                                            Container(
                                              color: Colors.black45,
                                              child: const Center(
                                                child: SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: -2,
                                    right: -2,
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF2563EB),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2),
                                      ),
                                      child: const Icon(LucideIcons.camera, size: 14, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    username.isNotEmpty ? '@$username' : '',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: const Color(0xFFA7F3D0)),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(LucideIcons.check, size: 10, color: Color(0xFF059669)),
                                      SizedBox(width: 4),
                                      Text(
                                        'Xác thực',
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF047857)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                              onPressed: isSaving || isUploadingAvatar ? null : showSourceSelection,
                              icon: const Icon(LucideIcons.camera, size: 13, color: Color(0xFF2563EB)),
                              label: const Text(
                                'Cập nhật ảnh đại diện logo',
                                style: TextStyle(fontSize: 12, color: Color(0xFF2563EB), fontWeight: FontWeight.w600),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF0F172A), Color(0xFF172554)],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: const Color(0xFF1E40AF).withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(LucideIcons.crown, size: 11, color: Color(0xFFFBBF24)),
                                  const SizedBox(width: 5),
                                  const Text(
                                    'ĐỐI TÁC DOANH NGHIỆP',
                                    style: TextStyle(
                                      color: Color(0xFFFCD34D),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 8),
                                    width: 1,
                                    height: 10,
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF10B981),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    '24/7',
                                    style: TextStyle(
                                      color: Color(0xFF34D399),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Editable profile fields (Tên doanh nghiệp & Email)
                      const Text(
                        'THÔNG TIN CÓ THỂ CẬP NHẬT',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B), letterSpacing: 0.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),

                      // Field: Tên doanh nghiệp
                      TextField(
                        key: const ValueKey('profile_company_name_input'),
                        controller: companyNameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Tên doanh nghiệp',
                          hintText: 'Nhập tên công ty / doanh nghiệp (nếu có)',
                          hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                          labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                          prefixIcon: const Icon(LucideIcons.building2, size: 18, color: Color(0xFF64748B)),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Field: Email
                      TextField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          hintText: 'Nhập địa chỉ email',
                          hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                          labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                          prefixIcon: const Icon(LucideIcons.mail, size: 18, color: Color(0xFF64748B)),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Enterprise Legal Information Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFF8FAFC), Color(0xFFEFF6FF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFDBEAFE)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(LucideIcons.building2, size: 16, color: Color(0xFF2563EB)),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Thông tin doanh nghiệp đối tác',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                                  ),
                                ),
                                InkWell(
                                  onTap: () => _makePhoneCall(_hotlineNumber),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2563EB),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(LucideIcons.phoneCall, size: 11, color: Colors.white),
                                        SizedBox(width: 4),
                                        Text(
                                          'Gọi kỹ thuật',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _buildProfileInfoRow('Doanh nghiệp:', customerName),
                            if (contactName.isNotEmpty)
                              _buildProfileInfoRow('Người liên hệ:', contactName),
                            if (contactPhone.isNotEmpty)
                              _buildProfileInfoRow('Số điện thoại:', _formatProfilePhone(contactPhone)),
                            if (contactName.isNotEmpty && contactName != customerName)
                              _buildProfileInfoRow('Đại diện:', contactName),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const SizedBox(
                                    width: 100,
                                    child: Text(
                                      'Mã khách hàng:',
                                      style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                    ),
                                  ),
                                  Expanded(
                                    child: InkWell(
                                      onTap: () {
                                        final codeDisplay = customerCode.isNotEmpty
                                            ? customerCode
                                            : (username.isNotEmpty ? username : 'Chưa cập nhật');
                                        Clipboard.setData(ClipboardData(text: codeDisplay));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Đã sao chép mã khách hàng: #$codeDisplay'),
                                            duration: const Duration(seconds: 2),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      },
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0xFFBFDBFE)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                '#${customerCode.isNotEmpty ? customerCode : (username.isNotEmpty ? username : 'Chưa cập nhật')}',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFF1E3A8A),
                                                  fontFamily: 'monospace',
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            const Icon(
                                              LucideIcons.copy,
                                              size: 12,
                                              color: Color(0xFF2563EB),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (companyTaxCode.isNotEmpty)
                              _buildProfileInfoRow('Mã số thuế:', companyTaxCode),
                            if (companyAddress.isNotEmpty)
                              _buildProfileInfoRow('Địa chỉ:', companyAddress),
                            const SizedBox(height: 6),
                            Text(
                              '* Bạn có thể cập nhật Tên doanh nghiệp và Email trực tiếp tại đây. Để thay đổi họ tên hoặc số điện thoại liên hệ, vui lòng gọi $_hotlineNumber.',
                              style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8), fontStyle: FontStyle.italic),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Security options buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF334155),
                                side: const BorderSide(color: Color(0xFFE2E8F0)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                _showChangePasswordDialog(context);
                              },
                              icon: const Icon(LucideIcons.keyRound, size: 14),
                              label: const Text('Đổi mật khẩu', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFEF2F2),
                                foregroundColor: const Color(0xFFDC2626),
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                _confirmLogout(context);
                              },
                              icon: const Icon(LucideIcons.logOut, size: 14),
                              label: const Text('Đăng xuất', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Sticky Bottom Action Bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF64748B),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: isSaving || isUploadingAvatar ? null : () => Navigator.of(ctx).pop(),
                          child: const Text('Đóng', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: isSaving || isUploadingAvatar
                              ? null
                              : () async {
                                  final email = emailController.text.trim();
                                  final companyNameInput = companyNameController.text.trim();

                                  if (companyNameInput.length > 100) {
                                    setDialogState(() => dialogError = 'Tên doanh nghiệp tối đa 100 ký tự.');
                                    return;
                                  }

                                  if (email.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                                    setDialogState(() => dialogError = 'Email không hợp lệ.');
                                    return;
                                  }

                                  final effectiveContactName =
                                      (contactName.isNotEmpty ? contactName : customerName).trim();
                                  final safeContactName = effectiveContactName.length > 100
                                      ? effectiveContactName.substring(0, 100)
                                      : effectiveContactName;
                                  final rawPhone = contactPhone.replaceAll(RegExp(r'[\s.-]+'), '');
                                  if (rawPhone.isNotEmpty &&
                                      !RegExp(r'^(0|\+84)[0-9]{9,10}$').hasMatch(rawPhone)) {
                                    setDialogState(() {
                                      dialogError =
                                          'Số điện thoại không hợp lệ (VD: 0912345678 hoặc +84912345678)';
                                    });
                                    return;
                                  }
                                  final safePhone = rawPhone;

                                  setDialogState(() {
                                    isSaving = true;
                                    dialogError = null;
                                    dialogSuccess = null;
                                  });

                                  try {
                                    final res = await api.put(
                                      '/api/v1/customer/account-profile',
                                      body: {
                                        'contactName': safeContactName,
                                        'phone': safePhone,
                                        'email': email,
                                        'companyName': companyNameInput,
                                      },
                                    );

                                    final updatedData = res is Map<String, dynamic>
                                        ? (res.containsKey('data') && res['data'] is Map<String, dynamic>
                                            ? res['data'] as Map<String, dynamic>
                                            : res)
                                        : null;

                                    if (updatedData != null) {
                                      setState(() {
                                        _accountProfile = updatedData;
                                      });
                                      auth.updateCurrentUser(
                                        name: updatedData['contactName']?.toString(),
                                        phone: updatedData['phone']?.toString(),
                                        email: updatedData['email']?.toString(),
                                        avatar: updatedData['avatarUrl']?.toString(),
                                      );
                                      if (ctx.mounted) {
                                        Navigator.of(ctx).pop();
                                      }
                                      if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Cập nhật thông tin tài khoản thành công!'),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                      }
                                    }
                                  } on ApiException catch (e) {
                                    setDialogState(() {
                                      isSaving = false;
                                      dialogError = e.message;
                                    });
                                  } catch (_) {
                                    setDialogState(() {
                                      isSaving = false;
                                      dialogError = 'Không thể cập nhật thông tin. Vui lòng thử lại.';
                                    });
                                  }
                                },
                          icon: isSaving
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(LucideIcons.check, size: 16),
                          label: const Text('Lưu thay đổi', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildProfileInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  bool get _hasAccountPassword {
    if (_accountProfile != null && _accountProfile!.containsKey('hasPassword')) {
      return _accountProfile!['hasPassword'] != false;
    }
    return context.read<AuthProvider>().currentUser?.hasPassword ?? true;
  }

  bool get _isGoogleLinked {
    if (_accountProfile != null && _accountProfile!.containsKey('googleLinked')) {
      return _accountProfile!['googleLinked'] == true;
    }
    return context.read<AuthProvider>().currentUser?.googleLinked ?? false;
  }

  String? get _googleEmail {
    final raw = _accountProfile?['googleEmail']?.toString().trim();
    if (raw != null && raw.isNotEmpty) return raw;
    if (_isGoogleLinked) {
      final email = _accountProfile?['email']?.toString().trim();
      if (email != null && email.isNotEmpty) return email;
      return context.read<AuthProvider>().currentUser?.email;
    }
    return null;
  }

  Future<void> _handleLinkGoogleFromProfile() async {
    if (!_requireLogin('liên kết tài khoản Google')) return;
    final auth = context.read<AuthProvider>();
    try {
      await auth.linkGoogleAccount();
      await _fetchAccountProfile();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã liên kết tài khoản Google thành công!'),
          backgroundColor: Colors.green,
        ),
      );
    } on GoogleAuthCancelledException {
      // Người dùng tự đóng hộp thoại Google
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể liên kết tài khoản Google. Vui lòng thử lại.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showDeleteCustomerAccountDialog(BuildContext context) async {
    if (!_requireLogin('xóa tài khoản')) return;
    final hasPwd = _hasAccountPassword;
    final passwordController = TextEditingController();
    final reasonController = TextEditingController();
    bool confirmed = false;
    bool isSubmitting = false;
    String? dialogError;

    await showDialog<void>(
      context: context,
      barrierDismissible: !isSubmitting,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(LucideIcons.alertTriangle, color: Colors.red),
              SizedBox(width: 10),
              Text('Xóa tài khoản', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasPwd
                      ? 'Hành động này không thể hoàn tác. Nhập mật khẩu hiện tại để xác nhận xóa và vô hiệu hóa tài khoản của bạn.'
                      : 'Hành động này không thể hoàn tác. Vì tài khoản của bạn đăng nhập bằng Google, hệ thống sẽ yêu cầu xác thực lại với Google để xóa tài khoản.',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                if (dialogError != null)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      dialogError!,
                      style: TextStyle(color: Colors.red.shade800, fontSize: 13),
                    ),
                  ),
                if (hasPwd) ...[
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu xác nhận *',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: reasonController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Lý do (tùy chọn)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: confirmed,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'Tôi hiểu và đồng ý xóa vĩnh viễn quyền truy cập tài khoản này',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  onChanged: isSubmitting
                      ? null
                      : (v) => setDialogState(() => confirmed = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (!confirmed) {
                        setDialogState(() => dialogError = 'Vui lòng đánh dấu xác nhận đồng ý xóa tài khoản.');
                        return;
                      }
                      if (hasPwd && passwordController.text.isEmpty) {
                        setDialogState(() => dialogError = 'Vui lòng nhập mật khẩu xác nhận.');
                        return;
                      }
                      setDialogState(() {
                        isSubmitting = true;
                        dialogError = null;
                      });
                      try {
                        final auth = context.read<AuthProvider>();
                        String? googleToken;
                        if (!hasPwd) {
                          googleToken = await auth.googleAuth.obtainIdToken();
                        }
                        await auth.deleteAccount(
                          password: hasPwd ? passwordController.text : null,
                          googleIdToken: googleToken,
                          reason: reasonController.text.trim().isEmpty
                              ? null
                              : reasonController.text.trim(),
                        );
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                        }
                        await widget.onLogout();
                      } on GoogleAuthCancelledException {
                        setDialogState(() {
                          isSubmitting = false;
                          dialogError = 'Đã hủy xác thực Google.';
                        });
                      } on ApiException catch (e) {
                        setDialogState(() {
                          isSubmitting = false;
                          dialogError = e.message;
                        });
                      } catch (_) {
                        setDialogState(() {
                          isSubmitting = false;
                          dialogError = 'Không thể xóa tài khoản. Vui lòng thử lại.';
                        });
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(hasPwd ? 'Xóa tài khoản' : 'Xác thực Google & Xóa'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    if (!_requireLogin('đổi mật khẩu')) return;
    final hasPwd = _hasAccountPassword;
    final currentPwdController = TextEditingController();
    final newPwdController = TextEditingController();
    final confirmPwdController = TextEditingController();
    bool showPassword = false;
    bool isSubmitting = false;
    String? dialogError;

    await showDialog<void>(
      context: context,
      barrierDismissible: !isSubmitting,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(LucideIcons.keyRound, color: Color(0xFF2563EB)),
              const SizedBox(width: 10),
              Text(
                hasPwd ? 'Đổi mật khẩu' : 'Thiết lập mật khẩu',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dialogError != null)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(LucideIcons.alertCircle, size: 16, color: Colors.red),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(dialogError!, style: TextStyle(color: Colors.red.shade800, fontSize: 13)),
                        ),
                      ],
                    ),
                  ),
                if (hasPwd) ...[
                  TextField(
                    controller: currentPwdController,
                    obscureText: !showPassword,
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu hiện tại *',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: newPwdController,
                  obscureText: !showPassword,
                  decoration: InputDecoration(
                    labelText: 'Mật khẩu mới *',
                    helperText: 'Tối thiểu 8 ký tự, gồm chữ hoa, thường & số',
                    helperMaxLines: 2,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmPwdController,
                  obscureText: !showPassword,
                  decoration: InputDecoration(
                    labelText: 'Xác nhận mật khẩu mới *',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Checkbox(
                      value: showPassword,
                      onChanged: (val) => setDialogState(() => showPassword = val ?? false),
                    ),
                    const Text('Hiện mật khẩu', style: TextStyle(fontSize: 13)),
                  ],
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final currentPwd = currentPwdController.text;
                      final newPwd = newPwdController.text;
                      final confirmPwd = confirmPwdController.text;

                      if ((hasPwd && currentPwd.isEmpty) || newPwd.isEmpty || confirmPwd.isEmpty) {
                        setDialogState(() => dialogError = 'Vui lòng nhập đầy đủ các trường.');
                        return;
                      }
                      if (newPwd.length < 8) {
                        setDialogState(() => dialogError = 'Mật khẩu mới tối thiểu 8 ký tự.');
                        return;
                      }
                      if (!RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)').hasMatch(newPwd)) {
                        setDialogState(() => dialogError = 'Mật khẩu phải gồm chữ hoa, chữ thường và chữ số.');
                        return;
                      }
                      if (newPwd != confirmPwd) {
                        setDialogState(() => dialogError = 'Xác nhận mật khẩu mới không khớp.');
                        return;
                      }

                      setDialogState(() {
                        isSubmitting = true;
                        dialogError = null;
                      });

                      final auth = context.read<AuthProvider>();
                      try {
                        if (hasPwd) {
                          await auth.api.post(
                            '/api/v1/customer/change-password',
                            body: {
                              'currentPassword': currentPwd,
                              'newPassword': newPwd,
                              'confirmPassword': confirmPwd,
                            },
                          );
                        } else {
                          await auth.setPassword(
                            newPassword: newPwd,
                            confirmPassword: confirmPwd,
                          );
                          await _fetchAccountProfile();
                        }
                        if (context.mounted) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                hasPwd
                                    ? 'Đổi mật khẩu thành công!'
                                    : 'Thiết lập mật khẩu thành công!',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      } on ApiException catch (e) {
                        setDialogState(() {
                          isSubmitting = false;
                          dialogError = e.message;
                        });
                      } catch (_) {
                        setDialogState(() {
                          isSubmitting = false;
                          dialogError = hasPwd
                              ? 'Không thể đổi mật khẩu. Vui lòng thử lại.'
                              : 'Không thể thiết lập mật khẩu. Vui lòng thử lại.';
                        });
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(hasPwd ? 'Cập nhật' : 'Lưu mật khẩu'),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic>? _findOrderRating(String orderCode) {
    final normalized = orderCode.trim().toUpperCase();
    if (normalized.isEmpty) return null;

    Map<String, dynamic>? fallback;
    for (final fb in _myFeedbacks) {
      final fbOrderCode = (fb['orderCode'] ?? '').toString().trim().toUpperCase();
      if (fbOrderCode != normalized) continue;
      final type = (fb['type'] ?? '').toString().trim().toUpperCase();
      if (type == 'SERVICE_QUALITY' || type.isEmpty) {
        return fb;
      }
      fallback ??= fb;
    }
    return fallback;
  }

  int _parseRatingValue(Map<String, dynamic> feedback) {
    final raw = feedback['rating'];
    if (raw is num) return raw.toInt().clamp(1, 5);
    return int.tryParse(raw?.toString() ?? '')?.clamp(1, 5) ?? 5;
  }

  Future<Map<String, dynamic>?> _openOrderRatingSheet({
    required String orderCode,
    required String deviceModel,
    Map<String, dynamic>? existingRating,
  }) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CustomerOrderRatingSheet(
        orderCode: orderCode,
        deviceModel: deviceModel,
        existingRating: existingRating,
        imagePicker: widget.imagePicker,
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _myFeedbacks.insert(0, result);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text('Cảm ơn bạn đã đánh giá đơn hàng $orderCode!'),
        ),
      );
    }
    return result;
  }

  Future<void> _openOrderDetail(String orderId) async {
    if (!_requireLogin('xem chi tiết đơn hàng')) return;
    final matchedQuotation = _findQuotationForOrder(orderId);
    final matchedOrder = _orders.firstWhere(
      (o) => o['id']?.toString() == orderId,
      orElse: () => const <String, dynamic>{},
    );
    final matchedCode = (matchedOrder['orderCode'] ?? '').toString();
    final existingRating = _findOrderRating(matchedCode);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _OrderDetailSheet(
        orderId: orderId,
        hotlineNumber: _hotlineNumber,
        onMakeCall: _makePhoneCall,
        imagePicker: widget.imagePicker,
        onConfirmationUpdated: _fetchOrders,
        matchedQuotation: matchedQuotation,
        existingRating: existingRating,
        onRateOrder: (code, deviceModel, currentRating) =>
            _openOrderRatingSheet(
          orderCode: code,
          deviceModel: deviceModel,
          existingRating: currentRating,
        ),
        onOpenQuotation: (quotation) {
          Navigator.of(ctx).pop();
          _openQuotationModal(quotation, initialOrderId: orderId);
        },
      ),
    );
  }

  void _bindSupportChatRealtime() {
    if (widget.isGuest) return;
    NotificationProvider? notifications;
    try {
      notifications = context.read<NotificationProvider>();
    } catch (_) {
      return;
    }
    _supportChatMsgSub?.cancel();
    _supportChatMsgSub = notifications.messageStream.listen((payload) {
      if (!mounted || _isSupportChatPageOpen) return;
      final currentUserId = context.read<AuthProvider>().currentUser?.id;
      final senderObj = payload['sender'];
      final senderId = senderObj is Map
          ? (senderObj['id'] ?? senderObj['userId'])?.toString()
          : payload['senderId']?.toString();
      if (currentUserId != null && senderId == currentUserId) return;
      final convId = payload['conversationId']?.toString();
      if (_supportChatConversationId != null &&
          convId != null &&
          convId.isNotEmpty &&
          convId != _supportChatConversationId) {
        return;
      }
      setState(() {
        if (convId != null && convId.isNotEmpty) {
          _supportChatConversationId = convId;
        }
        _supportChatUnreadCount = (_supportChatUnreadCount + 1).clamp(0, 999);
      });
    });
  }

  Future<void> _fetchSupportChatUnreadCount() async {
    if (widget.isGuest) return;
    final api = context.read<AuthProvider>().api;
    try {
      final res = await api.get('/api/v1/customer/support-chat/unread-count');
      if (!mounted) return;
      int unread = 0;
      String? convId;
      if (res is Map<String, dynamic>) {
        final data = res['data'] is Map<String, dynamic>
            ? res['data'] as Map<String, dynamic>
            : res;
        final rawCount = data['unreadCount'];
        if (rawCount is num) unread = rawCount.toInt();
        final rawConvId = data['conversationId']?.toString();
        if (rawConvId != null && rawConvId.isNotEmpty) {
          convId = rawConvId;
        }
      }
      setState(() {
        _supportChatUnreadCount = _isSupportChatPageOpen ? 0 : unread;
        if (convId != null) _supportChatConversationId = convId;
      });
    } catch (_) {
      // Ignore quietly when offline or unmocked in isolated widget tests
    }
  }

  Future<void> _fetchPortalNotifications() async {
    final api = context.read<AuthProvider>().api;
    try {
      final countRes = await api.get('/api/v1/notifications/unread-count');
      final listRes = await api.get('/api/v1/notifications?size=20');
      if (!mounted) return;

      int unread = 0;
      if (countRes is Map<String, dynamic>) {
        final rawCount = countRes['data'] is Map<String, dynamic>
            ? countRes['data']['unreadCount']
            : countRes['unreadCount'];
        if (rawCount is num) unread = rawCount.toInt();
      }

      List<Map<String, dynamic>> items = [];
      if (listRes is Map<String, dynamic>) {
        final pageObj = listRes['data'] is Map<String, dynamic>
            ? listRes['data'] as Map<String, dynamic>
            : listRes;
        if (pageObj['content'] is List) {
          items = List<Map<String, dynamic>>.from(pageObj['content'] as List);
        }
      }

      setState(() {
        _portalUnreadCount = unread;
        _portalNotifications = items;
      });
    } catch (_) {
      // Ignore quietly when offline or unmocked in isolated widget tests
    }
  }

  Future<void> _refreshPortalNotifications() async {
    if (widget.isGuest) return;
    if (mounted) {
      setState(() => _loadingNotifications = true);
    }
    await _fetchPortalNotifications();
    if (mounted) {
      setState(() => _loadingNotifications = false);
    }
  }

  Future<void> _markAllPortalNotificationsRead() async {
    try {
      await context
          .read<AuthProvider>()
          .api
          .put('/api/v1/notifications/read-all');
      if (mounted) {
        setState(() {
          _portalUnreadCount = 0;
          _portalNotifications = _portalNotifications
              .map((n) => {...n, 'isRead': true})
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _handlePortalNotificationItemTap(
    Map<String, dynamic> notif,
  ) async {
    final id = notif['id']?.toString() ?? '';
    final isRead = notif['isRead'] == true;
    final type = (notif['type'] ?? '').toString();
    final refType = (notif['refType'] ?? '').toString();
    final refId = (notif['refId'] ?? '').toString();

    if (!isRead && id.isNotEmpty) {
      try {
        await context
            .read<AuthProvider>()
            .api
            .put('/api/v1/notifications/$id/read');
        if (mounted) {
          setState(() {
            _portalUnreadCount = (_portalUnreadCount - 1).clamp(0, 999);
            _portalNotifications = _portalNotifications
                .map((n) => n['id']?.toString() == id ? {...n, 'isRead': true} : n)
                .toList();
          });
        }
      } catch (_) {}
    }

    if (!mounted) return;

    if (refType == 'SYSTEM_ANNOUNCEMENT' || type == 'SYSTEM_ANNOUNCEMENT') {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final title = (notif['title'] ?? 'Thông báo hệ thống').toString();
      final body = (notif['body'] ?? '').toString();
      await showDialog<void>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          key: const ValueKey('system_announcement_detail_dialog'),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              Icon(
                LucideIcons.megaphone,
                size: 20,
                color: isDark ? AppColors.brandCyan : AppColors.brandBlue,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Text(
              body,
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isDark ? AppColors.brandBlue : AppColors.brandNavy,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
      return;
    }

    if (refType == 'CUSTOMER_FEEDBACK' || type.startsWith('CUSTOMER_FEEDBACK_')) {
      await _fetchMyFeedbacks();
      if (!mounted) return;
      setState(() {
        _feedbackViewMode = 'HISTORY';
      });
      await _openFeedbackPage();
      return;
    }

    if (refType == 'REPAIR_QUOTATION' ||
        type.startsWith('QUOTATION_') ||
        type.startsWith('PAYMENT_PROOF_')) {
      await _fetchQuotations();
      if (!mounted) return;
      final matched = _quotations.where((q) => q.id == refId).firstOrNull;
      if (matched != null) {
        _openQuotationModal(matched);
      } else {
        setState(() => _currentNavIndex = 1);
      }
      return;
    }

    if (refType == 'REPAIR_ORDER' && refId.isNotEmpty) {
      setState(() => _currentNavIndex = 1);
      await _openOrderDetail(refId);
    }
  }

  Future<void> _openFeedbackPage() async {
    if (!_requireLogin('gửi phản hồi dịch vụ')) return;
    _isFeedbackPageOpen = true;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (pageCtx) {
            final isDark = Theme.of(pageCtx).brightness == Brightness.dark;
            return Scaffold(
              key: const ValueKey('customer_feedback_page'),
              backgroundColor: CustomerProfileView.pageBackground(isDark),
              appBar: CustomerProfileView.buildPortalAppBar(
                isDark: isDark,
                centerTitle: false,
                title: const Text(
                  'Phản hồi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              body: ValueListenableBuilder<int>(
                valueListenable: _feedbackPageTick,
                builder: (_, _, _) => _buildFeedbackBody(),
              ),
            );
          },
        ),
      );
    } finally {
      _isFeedbackPageOpen = false;
    }
  }

  Future<void> _scanInverterQr() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScannerPage()),
    );
    if (scanned == null || scanned.trim().isEmpty || !mounted) return;
    final sn = extractSerialFromQr(scanned);
    if (sn.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicInverterDetailPage(initialSerial: sn),
      ),
    );
  }

  Future<void> _openWarrantyPage() async {
    if (!_requireLogin('xem danh sách thiết bị còn bảo hành')) return;
    _warrantySearchQuery = '';
    _isWarrantyPageOpen = true;
    _fetchActiveWarranties();
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (pageCtx) {
            final isDark = Theme.of(pageCtx).brightness == Brightness.dark;
            return Scaffold(
              key: const ValueKey('customer_warranty_page'),
              backgroundColor: CustomerProfileView.pageBackground(isDark),
              appBar: CustomerProfileView.buildPortalAppBar(
                isDark: isDark,
                centerTitle: false,
                title: const Text(
                  'Bảo hành điện tử',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              body: ValueListenableBuilder<int>(
                valueListenable: _warrantyPageTick,
                builder: (_, _, _) => _buildWarrantyBody(
                  onOpenOrder: (orderId) {
                    if (orderId.isEmpty) return;
                    _openOrderDetail(orderId);
                  },
                  onReportWarrantyIssue: (orderCode) {
                    Navigator.of(pageCtx).pop();
                    if (!mounted) return;
                    setState(() {
                      if (orderCode != null) {
                        _feedbackSelectedOrderCode = orderCode;
                      }
                      _feedbackType = 'WARRANTY_ISSUE';
                      _feedbackViewMode = 'CREATE';
                    });
                    _openFeedbackPage();
                  },
                ),
              ),
            );
          },
        ),
      );
    } finally {
      _isWarrantyPageOpen = false;
    }
  }

  Future<void> _openSupportPage() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (pageCtx) {
          final isDark = Theme.of(pageCtx).brightness == Brightness.dark;
          return Scaffold(
            key: const ValueKey('customer_support_page'),
            backgroundColor: CustomerProfileView.pageBackground(isDark),
            appBar: CustomerProfileView.buildPortalAppBar(
              isDark: isDark,
              centerTitle: false,
              title: const Text(
                'Hỗ trợ & Liên hệ',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              actions: [
                IconButton(
                  tooltip: '$_hotlineLabel: $_hotlineNumber',
                  icon: const Icon(LucideIcons.phoneCall, size: 19),
                  onPressed: () => _makePhoneCall(_hotlineNumber),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: _buildSupportBody(),
          );
        },
      ),
    );
  }

  void _openSettingsFromHeader() {
    setState(() => _currentNavIndex = 3);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final profileElement = _profileSettingsSectionKey.currentContext;
      final profileView = profileElement
          ?.findAncestorWidgetOfExactType<CustomerProfileView>();
      if (profileView != null) {
        profileView.showSettingsSheet(context);
      }
    });
  }

  void _copyCustomerCodeToClipboard(String codeDisplay) {
    Clipboard.setData(ClipboardData(text: codeDisplay));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép mã khách hàng: #$codeDisplay'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickAndUploadProfileAvatar(ImageSource source) async {
    final auth = context.read<AuthProvider>();
    final api = auth.api;
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > 10 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Dung lượng ảnh đại diện tối đa 10MB.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      if (mounted) {
        setState(() => _isUploadingProfileAvatar = true);
      }

      final ext = picked.name.split('.').last.toLowerCase();
      final contentType = ext == 'png'
          ? 'image/png'
          : ext == 'webp'
              ? 'image/webp'
              : 'image/jpeg';
      final res = await api.postMultipart(
        '/api/v1/customer/avatar',
        fields: {},
        filename: picked.name,
        bytes: bytes,
        contentType: contentType,
      );

      final updatedData = res is Map<String, dynamic>
          ? (res.containsKey('data') && res['data'] is Map<String, dynamic>
              ? res['data'] as Map<String, dynamic>
              : res)
          : null;

      if (updatedData != null && mounted) {
        final newAvatar = updatedData['avatarUrl']?.toString();
        setState(() {
          _accountProfile = updatedData;
          _isUploadingProfileAvatar = false;
        });
        auth.updateCurrentUser(
          avatar: newAvatar,
          name: updatedData['contactName']?.toString(),
          phone: updatedData['phone']?.toString(),
          email: updatedData['email']?.toString(),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cập nhật ảnh đại diện thành công!'),
            backgroundColor: Colors.green,
          ),
        );
      } else if (mounted) {
        setState(() => _isUploadingProfileAvatar = false);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _isUploadingProfileAvatar = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isUploadingProfileAvatar = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể tải lên ảnh đại diện. Vui lòng thử lại.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showAvatarSourcePicker() {
    if (!_requireLogin('cập nhật ảnh đại diện')) return;
    if (_isUploadingProfileAvatar) return;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Cập nhật ảnh đại diện',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(LucideIcons.camera, color: Color(0xFF2563EB)),
                ),
                title: const Text('Chụp ảnh mới từ máy ảnh'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickAndUploadProfileAvatar(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(LucideIcons.image, color: Color(0xFF334155)),
                ),
                title: const Text('Chọn ảnh từ thư viện'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickAndUploadProfileAvatar(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'PENDING':
        return const Color(0xFFD97706); // Amber
      case 'WAITING_FOR_CHECK':
        return const Color(0xFF4F46E5); // Indigo
      case 'CHECKING':
        return const Color(0xFF9333EA); // Purple
      case 'CHECKED':
        return const Color(0xFF0891B2); // Cyan
      case 'IN_PROGRESS':
        return const Color(0xFF2563EB); // Blue
      case 'COMPLETED':
        return const Color(0xFF059669); // Emerald
      case 'DELIVERED':
        return const Color(0xFF0D9488); // Teal
      case 'CANCELLED':
        return const Color(0xFFE11D48); // Rose
      case 'RETURNED':
        return const Color(0xFFDB2777); // Pink
      default:
        return const Color(0xFF475569);
    }
  }

  static Color _getStatusBgColor(String status) {
    switch (status.toUpperCase()) {
      case 'PENDING':
        return const Color(0xFFFEF3C7);
      case 'WAITING_FOR_CHECK':
        return const Color(0xFFEEF2FF);
      case 'CHECKING':
        return const Color(0xFFF3E8FF);
      case 'CHECKED':
        return const Color(0xFFCFFAFE);
      case 'IN_PROGRESS':
        return const Color(0xFFDBEAFE);
      case 'COMPLETED':
        return const Color(0xFFD1FAE5);
      case 'DELIVERED':
        return const Color(0xFFCCFBF1);
      case 'CANCELLED':
        return const Color(0xFFFFE4E6);
      case 'RETURNED':
        return const Color(0xFFFCE7F3);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  static Color _getStatusBorderColor(String status) {
    switch (status.toUpperCase()) {
      case 'PENDING':
        return const Color(0xFFFDE68A);
      case 'WAITING_FOR_CHECK':
        return const Color(0xFFC7D2FE);
      case 'CHECKING':
        return const Color(0xFFE9D5FF);
      case 'CHECKED':
        return const Color(0xFFA5F3FC);
      case 'IN_PROGRESS':
        return const Color(0xFFBFDBFE);
      case 'COMPLETED':
        return const Color(0xFFA7F3D0);
      case 'DELIVERED':
        return const Color(0xFF99F6E4);
      case 'CANCELLED':
        return const Color(0xFFFECDD3);
      case 'RETURNED':
        return const Color(0xFFF9A8D4);
      default:
        return const Color(0xFFE2E8F0);
    }
  }

  static IconData _getStatusIcon(String status) {
    switch (status.toUpperCase()) {
      case 'PENDING':
      case 'WAITING_FOR_CHECK':
        return LucideIcons.clock;
      case 'CHECKING':
        return LucideIcons.search;
      case 'CHECKED':
        return LucideIcons.checkCircle2;
      case 'IN_PROGRESS':
        return LucideIcons.wrench;
      case 'COMPLETED':
        return LucideIcons.checkCircle2;
      case 'DELIVERED':
        return LucideIcons.packageCheck;
      case 'CANCELLED':
        return LucideIcons.xCircle;
      case 'RETURNED':
        return LucideIcons.rotateCcw;
      default:
        return LucideIcons.activity;
    }
  }

  int _getTimelineStep(String status) {
    switch (status) {
      case 'PENDING':
        return 0; // Tiếp nhận
      case 'WAITING_FOR_CHECK':
      case 'CHECKING':
      case 'CHECKED':
        return 1; // Kiểm tra
      case 'IN_PROGRESS':
        return 2; // Sửa chữa
      case 'COMPLETED':
        return 3; // K.Tra tải / Nghiệm thu
      case 'DELIVERED':
        return 4; // Bàn giao
      default:
        return 1;
    }
  }

  PreferredSizeWidget? _buildPerTabAppBar(bool isDark) {
    final foreground = SoftNavyHeaderBackground.foregroundColor(isDark);
    if (_currentNavIndex == 0) {
      final bellBadgeBorder =
          isDark ? const Color(0xFF122038) : const Color(0xFFE6F0FE);
      final brandThemeColor =
          isDark ? AppColors.brandCyan : Theme.of(context).colorScheme.primary;
      final bellColor =
          isDark ? AppColors.textPrimaryDark : const Color(0xFF1A2E5A);

      return AppBar(
        key: const ValueKey('home_app_bar'),
        automaticallyImplyLeading: false,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SoftNavyHeaderBackground.overlayStyle(isDark),
        flexibleSpace: CustomerProfileView.buildHeaderBackground(isDark),
        titleSpacing: 16,
        title: GestureDetector(
          key: const ValueKey('home_header_logo'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _currentNavIndex = 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/app_logo.png',
                width: 40,
                height: 40,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Inverter',
                    style: AppTypography.primary(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: brandThemeColor,
                      height: 1.05,
                      letterSpacing: -0.2,
                    ),
                  ),
                  Text(
                    'Like New',
                    style: AppTypography.primary(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: brandThemeColor,
                      height: 1.05,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              key: const ValueKey('home_header_notification_button'),
              tooltip: 'Thông báo',
              onPressed: () => _openNotificationsPage(),
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(LucideIcons.bell, size: 24, color: bellColor),
                  if (!widget.isGuest && _portalUnreadCount > 0)
                    Positioned(
                      top: -3,
                      right: -3,
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          shape: BoxShape.circle,
                          border: Border.all(color: bellBadgeBorder, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (_currentNavIndex == 3) {
      return null;
    }

    final title = switch (_currentNavIndex) {
      1 => 'Đơn hàng',
      2 => 'Dịch vụ',
      _ => 'Cổng khách hàng',
    };

    return AppBar(
      automaticallyImplyLeading: false,
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: foreground,
      systemOverlayStyle: SoftNavyHeaderBackground.overlayStyle(isDark),
      flexibleSpace: CustomerProfileView.buildHeaderBackground(isDark),
      title: Text(
        title,
        key: const ValueKey('page_header_title'),
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
          color: foreground,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_lastHeaderNavIndex != _currentNavIndex) {
      _lastHeaderNavIndex = _currentNavIndex;
      if (_isHeaderScrolled.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _isHeaderScrolled.value) {
            _isHeaderScrolled.value = false;
          }
        });
      }
    }
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    final companyName = widget.isGuest
        ? 'Quý khách'
        : (_accountProfile?['customerName']?.toString() ??
            user?.name ??
            'Khách hàng');
    final contactName = _accountProfile?['contactName']?.toString() ?? '';
    final avatarUrl = _accountProfile?['avatarUrl']?.toString() ?? user?.avatar;
    final resolvedAvatarUrl = (avatarUrl != null && avatarUrl.isNotEmpty)
        ? auth.api.resolveUrl(avatarUrl)
        : null;
    final rawPhone = (_accountProfile?['phone']?.toString() ?? '').trim().isNotEmpty
        ? _accountProfile!['phone'].toString().trim()
        : ((user?.phone?.trim().isNotEmpty == true)
            ? user!.phone!.trim()
            : (user?.username ?? '').trim());
    final formattedPhone = _formatProfilePhone(rawPhone);

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : OrderManagerPalette.surfaceLight,
      appBar: _buildPerTabAppBar(isDark),
      body: NotificationListener<ScrollNotification>(
        onNotification: _handlePortalBodyScroll,
        child: Stack(
          children: [
            if (_currentNavIndex != 0 && _currentNavIndex != 3)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: CustomerProfileView.buildHeaderAmbientTransition(isDark),
              ),
            _buildCurrentBody(
              companyName: companyName,
              contactName: contactName,
              formattedPhone: formattedPhone,
              resolvedAvatarUrl: resolvedAvatarUrl,
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavigation(
        isDark: isDark,
        resolvedAvatarUrl: resolvedAvatarUrl,
      ),
    );
  }

  // Stitch Rounded-Input Search Bar (Orders Tab)
  Widget _buildSearchBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFF172033,
            ).withValues(alpha: isDark ? 0.16 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: (val) => setState(() => _searchQuery = val),
        style: TextStyle(
          fontSize: 13.5,
          color: isDark
              ? AppColors.textPrimaryDark
              : OrderManagerPalette.onSurfaceLight,
        ),
        decoration: InputDecoration(
          hintText: 'Tìm kiếm mã đơn, tên thiết bị hoặc số sê-ri...',
          hintStyle: TextStyle(
            fontSize: 13,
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
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    LucideIcons.x,
                    size: 16,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  // Unified Single-Row Horizontal Filter Chips
  Widget _buildFilterTabs() {
    final hasActiveSecondaryFilter = _selectedTimeFilter != 'ALL' || _selectedDeviceType != 'ALL';
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildFilterChip('ALL', 'Tất cả (${_orders.length})', LucideIcons.layers, null),
          const SizedBox(width: 8),
          _buildFilterChip('IN_PROGRESS', 'Đang xử lý ($_inProgressCount)', LucideIcons.wrench, const Color(0xFFD97706)),
          const SizedBox(width: 8),
          _buildFilterChip('COMPLETED', 'Sẵn sàng nhận ($_completedCount)', LucideIcons.checkCircle, const Color(0xFF10B981)),
          const SizedBox(width: 8),
          _buildFilterChip('DELIVERED', 'Đã bàn giao ($_deliveredCount)', LucideIcons.packageCheck, const Color(0xFF0D9488)),
          const SizedBox(width: 8),
          _buildFilterChip('HISTORY', 'Lịch sử trả hàng', LucideIcons.archive, const Color(0xFF64748B)),
          const SizedBox(width: 8),
          _buildDropdownChip(
            label: _selectedTimeFilter == 'ALL' ? 'Thời gian' : _getTimeFilterLabel(_selectedTimeFilter),
            icon: LucideIcons.calendar,
            isActive: _selectedTimeFilter != 'ALL',
            onTap: _showTimeFilterPicker,
          ),
          const SizedBox(width: 8),
          _buildDropdownChip(
            label: _selectedDeviceType == 'ALL' ? 'Loại máy' : _selectedDeviceType,
            icon: LucideIcons.cpu,
            isActive: _selectedDeviceType != 'ALL',
            onTap: _showDeviceTypePicker,
          ),
          if (hasActiveSecondaryFilter) ...[
            const SizedBox(width: 8),
            InkWell(
              onTap: () {
                setState(() {
                  _selectedTimeFilter = 'ALL';
                  _selectedDeviceType = 'ALL';
                });
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECDD3)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.rotateCcw, size: 12, color: Color(0xFFDC2626)),
                    SizedBox(width: 4),
                    Text(
                      'Xóa lọc',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDropdownChip({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: AppMotion.resolveDuration(context, AppMotion.fast),
        curve: AppMotion.easeStandard,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? (isDark
                  ? AppColors.brandBlue.withValues(alpha: 0.22)
                  : const Color(0xFFE8EFF8))
              : (isDark ? AppColors.surfaceDark : Colors.white),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive
                ? (isDark ? AppColors.brandCyan : AppColors.brandBlue)
                : (isDark ? AppColors.borderDark : const Color(0xFFE2E8F0)),
            width: isActive ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.03),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isActive
                  ? (isDark ? AppColors.brandCyan : AppColors.brandBlue)
                  : (isDark
                      ? AppColors.textSecondaryDark
                      : const Color(0xFF64748B)),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                color: isActive
                    ? (isDark ? AppColors.brandCyan : AppColors.brandNavy)
                    : (isDark
                        ? AppColors.textPrimaryDark
                        : const Color(0xFF334155)),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              LucideIcons.chevronDown,
              size: 12,
              color: isActive
                  ? (isDark ? AppColors.brandCyan : AppColors.brandBlue)
                  : const Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }

  String _getTimeFilterLabel(String key) {
    switch (key) {
      case '30_DAYS':
        return '30 ngày qua';
      case 'THIS_MONTH':
        return 'Tháng này';
      case '3_MONTHS':
        return '3 tháng qua';
      case 'THIS_YEAR':
        return 'Năm nay';
      default:
        return 'Tất cả thời gian';
    }
  }

  void _showTimeFilterPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text(
              'Lọc theo khoảng thời gian',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),
            _buildTimeOption(ctx, 'ALL', 'Tất cả thời gian'),
            _buildTimeOption(ctx, '30_DAYS', '30 ngày qua'),
            _buildTimeOption(ctx, 'THIS_MONTH', 'Trong tháng này'),
            _buildTimeOption(ctx, '3_MONTHS', '3 tháng qua'),
            _buildTimeOption(ctx, 'THIS_YEAR', 'Năm nay'),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeOption(BuildContext ctx, String key, String label) {
    final isSelected = _selectedTimeFilter == key;
    return InkWell(
      onTap: () {
        setState(() => _selectedTimeFilter = key);
        Navigator.pop(ctx);
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF6FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? LucideIcons.checkCircle2 : LucideIcons.circle,
              size: 16,
              color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF94A3B8),
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? const Color(0xFF1D4ED8) : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeviceTypePicker() {
    final types = _availableDeviceTypes;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text(
              'Lọc theo thiết bị',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),
            _buildDeviceTypeOption(ctx, 'ALL', 'Tất cả thiết bị'),
            ...types.map((t) => _buildDeviceTypeOption(ctx, t, t)),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceTypeOption(BuildContext ctx, String key, String label) {
    final isSelected = _selectedDeviceType == key;
    return InkWell(
      onTap: () {
        setState(() => _selectedDeviceType = key);
        Navigator.pop(ctx);
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF6FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? LucideIcons.checkCircle2 : LucideIcons.circle,
              size: 16,
              color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF94A3B8),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? const Color(0xFF1D4ED8) : const Color(0xFF334155),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildFilterChip(String filterKey, String title, IconData icon, Color? iconTint) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSelected = _selectedFilter == filterKey;
    final selectedBg = OrderManagerPalette.primaryDark;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = filterKey),
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: AppMotion.resolveDuration(context, AppMotion.fast),
        curve: AppMotion.easeStandard,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? selectedBg
              : (isDark ? AppColors.surfaceDark : Colors.white),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? selectedBg
                : (isDark ? AppColors.borderDark : AppColors.borderLight),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 13,
              color: isSelected
                  ? Colors.white
                  : (iconTint ??
                      (isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight)),
            ),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected
                    ? Colors.white
                    : (isDark
                        ? AppColors.textPrimaryDark
                        : OrderManagerPalette.onSurfaceLight),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Modern Order Card with Inline 5-Step Stepper (Stitch Screen 1)
  Widget _buildOrderCard(Map<String, dynamic> ord) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardSurface = isDark ? AppColors.surfaceDark : Colors.white;
    final subtleSurface =
        isDark ? AppColors.surfaceSubtleDark : const Color(0xFFF1F5F9);
    final subtleBorder = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A);
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF64748B);

    final orderCode = ord['orderCode']?.toString() ?? '';
    final orderTitle = _resolveOrderTitle(ord);
    final status = (ord['status'] ?? 'PENDING').toString();
    final friendlyStatus = _translateStatusToVietnamese(
      status,
      (ord['statusLabel'] ?? ord['friendlyStatus'])?.toString(),
    );
    final deviceCount = ord['deviceCount'] ?? ord['devicesCount'] ?? 1;
    final receivedRaw = (ord['receivedAt'] ?? ord['receivedDate'] ?? '').toString();
    final receivedDate = _formatVietnameseDate(receivedRaw);
    final estimatedRaw = (ord['estimatedDone'] ?? ord['expectedDeliveryDate'] ?? '').toString();
    final estimatedDate = _formatVietnameseDate(estimatedRaw);
    final serialNumber = (ord['serialNumber'] ?? '').toString().trim();
    final description = (ord['description'] ?? '').toString().trim();

    final isCompleted = status == 'COMPLETED' || status == 'DELIVERED';
    final statusColor = _getStatusColor(status);
    final statusBgColor = isDark
        ? statusColor.withValues(alpha: 0.16)
        : _getStatusBgColor(status);
    final statusBorderColor = isDark
        ? statusColor.withValues(alpha: 0.38)
        : _getStatusBorderColor(status);
    final statusIcon = _getStatusIcon(status);
    final timelineStep = _getTimelineStep(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? AppColors.borderDark : statusBorderColor,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Accent Indicator Line
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: statusColor,
              ),
            ),

            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openOrderDetail(ord['id']?.toString() ?? ''),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: Order Code & Status Badge Pill
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: subtleSurface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: subtleBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.fileText, size: 12, color: textSecondary),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      orderCode,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: textPrimary,
                                        fontFamily: 'monospace',
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: statusBgColor,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: statusBorderColor),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(statusIcon, size: 12, color: statusColor),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      friendlyStatus,
                                      style: TextStyle(
                                        color: statusColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.3,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_isAwaitingCustomerConfirmation(ord)) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.triangleAlert, size: 13, color: Color(0xFFD97706)),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Cảnh báo: Chờ xác nhận',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF92400E),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (_findQuotationForOrder(ord['id']?.toString() ?? '')
                          case final matchedQ?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: InkWell(
                            onTap: () => _openQuotationModal(
                              matchedQ,
                              initialOrderId: ord['id']?.toString(),
                            ),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: matchedQ.status == 'SENT'
                                    ? const Color(0xFFFEF3C7)
                                    : const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: matchedQ.status == 'SENT'
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFF93C5FD),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.fileText,
                                    size: 13,
                                    color: matchedQ.status == 'SENT'
                                        ? const Color(0xFF92400E)
                                        : const Color(0xFF1D4ED8),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      matchedQ.status == 'SENT'
                                          ? 'Có báo giá mới (${matchedQ.quoteCode}) — Nhấn để duyệt'
                                          : 'Xem báo giá & Thanh toán (${matchedQ.quoteCode})',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: matchedQ.status == 'SENT'
                                            ? const Color(0xFF92400E)
                                            : const Color(0xFF1D4ED8),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Order Title
                      Text(
                        orderTitle,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                          height: 1.3,
                        ),
                      ),
                      if (serialNumber.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              'Số sê-ri: ',
                              style: TextStyle(fontSize: 11, color: textSecondary),
                            ),
                            Flexible(
                              child: Text(
                                serialNumber,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                  color: textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (description.isNotEmpty && description != orderTitle) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Tình trạng: $description',
                          style: TextStyle(fontSize: 11, color: textSecondary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 10),

                      // Tags Row (Equipment count & Times)
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.brandBlue.withValues(alpha: 0.18)
                                  : const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.brandBlue.withValues(alpha: 0.35)
                                    : const Color(0xFFDBEAFE),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.cpu,
                                  size: 11,
                                  color: isDark
                                      ? AppColors.brandCyan
                                      : const Color(0xFF2563EB),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '$deviceCount thiết bị',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? AppColors.brandCyan
                                        : const Color(0xFF1D4ED8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (receivedDate.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(LucideIcons.calendar, size: 12, color: Color(0xFF94A3B8)),
                                const SizedBox(width: 4),
                                Text(
                                  'Ngày nhận: $receivedDate',
                                  style: TextStyle(fontSize: 11, color: textSecondary),
                                ),
                              ],
                            ),
                          if (estimatedDate.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(LucideIcons.clock, size: 12, color: Color(0xFF94A3B8)),
                                const SizedBox(width: 4),
                                Text(
                                  'Dự kiến: $estimatedDate',
                                  style: TextStyle(fontSize: 11, color: textSecondary),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Dynamic Process Stepper
                      _buildMiniProgressTimeline(
                        timelineStep,
                        isCompleted: status == 'COMPLETED',
                        isDelivered: status == 'DELIVERED',
                        statusCode: status,
                        workflowStepId: ord['workflowStepId']?.toString(),
                        workflowStepName: ord['workflowStepName']?.toString(),
                      ),
                      const SizedBox(height: 14),

                      // Bottom CTA Button
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? (isCompleted
                                  ? const Color(0xFF10B981).withValues(alpha: 0.16)
                                  : AppColors.brandBlue.withValues(alpha: 0.18))
                              : (isCompleted
                                  ? const Color(0xFFECFDF5)
                                  : const Color(0xFFEFF6FF)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark
                                ? (isCompleted
                                    ? const Color(0xFF34D399).withValues(alpha: 0.35)
                                    : AppColors.brandCyan.withValues(alpha: 0.35))
                                : (isCompleted
                                    ? const Color(0xFFA7F3D0)
                                    : const Color(0xFFBFDBFE)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isCompleted ? LucideIcons.image : LucideIcons.search,
                              size: 14,
                              color: isDark
                                  ? (isCompleted
                                      ? const Color(0xFF34D399)
                                      : AppColors.brandCyan)
                                  : (isCompleted
                                      ? const Color(0xFF059669)
                                      : const Color(0xFF2563EB)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isCompleted
                                    ? 'Xem chi tiết tiến độ & ảnh nghiệm thu'
                                    : 'Xem chi tiết tiến độ & nhật ký kỹ thuật',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? (isCompleted
                                          ? const Color(0xFF6EE7B7)
                                          : AppColors.brandCyan)
                                      : (isCompleted
                                          ? const Color(0xFF065F46)
                                          : const Color(0xFF1E40AF)),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              LucideIcons.chevronRight,
                              size: 14,
                              color: isDark
                                  ? (isCompleted
                                      ? const Color(0xFF34D399)
                                      : AppColors.brandCyan)
                                  : (isCompleted
                                      ? const Color(0xFF059669)
                                      : const Color(0xFF2563EB)),
                            ),
                          ],
                        ),
                      ),
                      if (isCompleted) ...[
                        const SizedBox(height: 8),
                        Builder(
                          builder: (_) {
                            final existingRating = _findOrderRating(orderCode);
                            if (existingRating != null) {
                              final stars = _parseRatingValue(existingRating);
                              return InkWell(
                                key: ValueKey('order_rated_badge_$orderCode'),
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _openOrderRatingSheet(
                                  orderCode: orderCode,
                                  deviceModel: orderTitle,
                                  existingRating: existingRating,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF10B981)
                                            .withValues(alpha: 0.16)
                                        : const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isDark
                                          ? const Color(0xFF34D399)
                                              .withValues(alpha: 0.35)
                                          : const Color(0xFFA7F3D0),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 15,
                                        color: Color(0xFFF59E0B),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'Đã đánh giá • $stars/5 sao — Xem đánh giá',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? const Color(0xFF6EE7B7)
                                                : const Color(0xFF065F46),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            return InkWell(
                              key: ValueKey('order_rate_button_$orderCode'),
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _openOrderRatingSheet(
                                orderCode: orderCode,
                                deviceModel: orderTitle,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFFF59E0B)
                                          .withValues(alpha: 0.16)
                                      : const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFFFBBF24)
                                            .withValues(alpha: 0.42)
                                        : const Color(0xFFFDE68A),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.star_rounded,
                                      size: 15,
                                      color: isDark
                                          ? const Color(0xFFFBBF24)
                                          : const Color(0xFFD97706),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Đánh giá đơn hàng',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: isDark
                                              ? const Color(0xFFFDE68A)
                                              : const Color(0xFF92400E),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static bool _isAwaitingCustomerConfirmation(Map<String, dynamic> ord) {
    final status = (ord['status'] ?? '').toString().trim().toUpperCase();
    if (status == 'DELIVERED' || status == 'CANCELLED' || status == 'RETURNED') {
      return false;
    }
    final confirmStatus = (ord['confirmationStatus'] ?? 'PENDING_CUSTOMER')
        .toString()
        .trim()
        .toUpperCase();
    return confirmStatus.isEmpty || confirmStatus == 'PENDING_CUSTOMER';
  }

  // Dynamic Workflow Stepper inside card
  Widget _buildMiniProgressTimeline(
    int currentStep, {
    bool isCompleted = false,
    bool isDelivered = false,
    String? statusCode,
    String? workflowStepId,
    String? workflowStepName,
  }) {
    final normalizedCode = (statusCode ?? '').toUpperCase();
    if (normalizedCode == 'CANCELLED' || normalizedCode == 'RETURNED') {
      final isReturned = normalizedCode == 'RETURNED';
      final color = isReturned ? const Color(0xFFDB2777) : const Color(0xFFE11D48);
      final bgColor = isReturned ? const Color(0xFFFCE7F3) : const Color(0xFFFFE4E6);
      final label = (workflowStepName != null && workflowStepName.trim().isNotEmpty)
          ? workflowStepName.trim()
          : (isReturned ? 'Đã trả hàng' : 'Đã hủy');
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(
              isReturned ? LucideIcons.rotateCcw : LucideIcons.xCircle,
              size: 14,
              color: color,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final mainSteps = _workflowSteps
        .where((s) => !s.isTerminal && s.active)
        .toList();
    final stages = mainSteps.isNotEmpty
        ? mainSteps.map((s) => s.name).toList()
        : const ['Chưa kiểm tra', 'Đang kiểm tra', 'Đang sửa', 'Hoàn thành', 'Có thể hoàn thành'];

    int resolvedIdx = currentStep;
    if (mainSteps.isNotEmpty) {
      if (workflowStepId != null && workflowStepId.isNotEmpty) {
        final idxById = mainSteps.indexWhere((s) => s.id == workflowStepId);
        if (idxById >= 0) resolvedIdx = idxById;
      } else if (normalizedCode.isNotEmpty) {
        final norm = normalizedCode == 'WAITING_FOR_CHECK'
            ? 'PENDING'
            : (normalizedCode == 'CHECKED' ? 'CHECKING' : normalizedCode);
        final idxByStatus = mainSteps.indexWhere((s) => s.mappedStatus == norm);
        if (idxByStatus >= 0) resolvedIdx = idxByStatus;
      }
    }
    if (resolvedIdx < 0) resolvedIdx = 0;
    if (resolvedIdx >= stages.length) resolvedIdx = stages.length - 1;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceSubtleDark : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.borderDark : const Color(0xFFF1F5F9),
        ),
      ),
      child: Column(
        children: [
          // Stepper Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'QUY TRÌNH SỬA CHỮA',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: Color(0xFF94A3B8),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Bước ${resolvedIdx + 1}/${stages.length}: ${stages[resolvedIdx]}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: (isDelivered || isCompleted)
                      ? (isDark
                          ? const Color(0xFF34D399)
                          : const Color(0xFF059669))
                      : (isDark
                          ? AppColors.brandCyan
                          : const Color(0xFF2563EB)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Stepper Nodes
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(stages.length, (stepIdx) {
              final isDone = isDelivered || stepIdx < resolvedIdx;
              final isCurrent = !isDelivered && stepIdx == resolvedIdx;

              Color bg;
              if (isDone) {
                bg = const Color(0xFF10B981);
              } else if (isCurrent) {
                bg = mainSteps.isNotEmpty && stepIdx < mainSteps.length
                    ? mainSteps[stepIdx].colorValue
                    : const Color(0xFF2563EB);
              } else {
                bg = const Color(0xFFE2E8F0);
              }

              return Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 2,
                            color: stepIdx == 0
                                ? Colors.transparent
                                : (isDone || isCurrent ? const Color(0xFF10B981) : const Color(0xFFE2E8F0)),
                          ),
                        ),
                        CircleAvatar(
                          radius: 10,
                          backgroundColor: bg,
                          child: isDone
                              ? const Icon(LucideIcons.check, size: 10, color: Colors.white)
                              : (isCurrent
                                  ? const Icon(LucideIcons.clock, size: 9, color: Colors.white)
                                  : Text('${stepIdx + 1}',
                                      style: const TextStyle(
                                          fontSize: 8, color: Color(0xFF64748B), fontWeight: FontWeight.bold))),
                        ),
                        Expanded(
                          child: Container(
                            height: 2,
                            color: stepIdx == stages.length - 1
                                ? Colors.transparent
                                : (isDone ? const Color(0xFF10B981) : const Color(0xFFE2E8F0)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      stages[stepIdx],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: (isDone || isCurrent) ? FontWeight.bold : FontWeight.w500,
                        color: isCurrent
                            ? const Color(0xFF1D4ED8)
                            : (isDone ? const Color(0xFF065F46) : const Color(0xFF94A3B8)),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // Bottom Navigation Bar matching reference screenshot style:
  // Flat crisp white bar, clean royal-blue active icons/labels, neutral outline inactive icons,
  // and a prominent raised circular blue center action button with white outer ring.
  Widget _buildBottomNavigation({
    required bool isDark,
    String? resolvedAvatarUrl,
  }) {
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDark ? AppColors.borderDark : const Color(0xFFE5EAF2);
    final activeColor = isDark ? AppColors.brandCyan : const Color(0xFF1A56DB);
    final inactiveIconColor =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF94A3B8);
    final inactiveLabelColor =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF64748B);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      height: 62 + bottomInset,
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: borderColor, width: 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.only(left: 4, right: 4, bottom: bottomInset),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildNavItem(
                  index: 0,
                  navKey: const ValueKey('customer_nav_home'),
                  icon: LucideIcons.house,
                  label: 'Trang chủ',
                  isDark: isDark,
                  activeColor: activeColor,
                  inactiveIconColor: inactiveIconColor,
                  inactiveLabelColor: inactiveLabelColor,
                  onTap: () {
                    setState(() {
                      _currentNavIndex = 0;
                    });
                  },
                ),
                _buildNavItem(
                  index: 1,
                  navKey: const ValueKey('customer_nav_orders'),
                  icon: LucideIcons.clipboardList,
                  label: 'Đơn hàng',
                  isDark: isDark,
                  activeColor: activeColor,
                  inactiveIconColor: inactiveIconColor,
                  inactiveLabelColor: inactiveLabelColor,
                  onTap: () {
                    setState(() => _currentNavIndex = 1);
                  },
                ),
                // Center slot: label aligned with other tabs + raised blue circular FAB above top edge
                Expanded(
                  child: GestureDetector(
                    key: const ValueKey('customer_nav_contact'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() => _contactNavTapCount++);
                      _showContactOptionsSheet();
                    },
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomCenter,
                      children: [
                        Positioned(
                          top: -20,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: surface,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF1D4ED8)
                                          .withValues(alpha: isDark ? 0.35 : 0.24),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.all(4),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF2563EB),
                                        Color(0xFF1A56DB),
                                      ],
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                    ),
                                  ),
                                  child: Center(
                                    child: AnimatedLucideIcon(
                                      LucideIcons.headset,
                                      color: Colors.white,
                                      size: 25,
                                      animateTrigger: _contactNavTapCount,
                                    ),
                                  ),
                                ),
                              ),
                              if (!widget.isGuest && _supportChatUnreadCount > 0)
                                Positioned(
                                  top: 0,
                                  right: -2,
                                  child: Container(
                                    key: const ValueKey('customer_nav_contact_badge'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4.5,
                                      vertical: 1.5,
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 17,
                                      minHeight: 17,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: surface,
                                        width: 1.8,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        _supportChatUnreadCount > 9
                                            ? '9+'
                                            : '$_supportChatUnreadCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          height: 1.0,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Text(
                            'Liên hệ',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: inactiveLabelColor,
                              height: 1.15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _buildNavItem(
                  index: 2,
                  navKey: const ValueKey('customer_nav_services'),
                  icon: LucideIcons.wrench,
                  label: 'Dịch vụ',
                  isDark: isDark,
                  activeColor: activeColor,
                  inactiveIconColor: inactiveIconColor,
                  inactiveLabelColor: inactiveLabelColor,
                  onTap: () {
                    setState(() {
                      _currentNavIndex = 2;
                    });
                    _fetchServiceCatalog();
                  },
                ),
                _buildNavItem(
                  index: 3,
                  navKey: const ValueKey('customer_nav_profile'),
                  icon: LucideIcons.circleUserRound,
                  label: 'Cá nhân',
                  isDark: isDark,
                  activeColor: activeColor,
                  inactiveIconColor: inactiveIconColor,
                  inactiveLabelColor: inactiveLabelColor,
                  customIcon: _buildNavProfileIcon(
                    isSelected: _currentNavIndex == 3,
                    isDark: isDark,
                    activeColor: activeColor,
                    inactiveColor: inactiveIconColor,
                    resolvedAvatarUrl: resolvedAvatarUrl,
                  ),
                  onTap: () {
                    setState(() => _currentNavIndex = 3);
                    _fetchAccountProfile();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavProfileIcon({
    required bool isSelected,
    required bool isDark,
    required Color activeColor,
    required Color inactiveColor,
    String? resolvedAvatarUrl,
  }) {
    if (resolvedAvatarUrl != null && resolvedAvatarUrl.isNotEmpty) {
      return Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? activeColor : inactiveColor,
            width: isSelected ? 2 : 1.4,
          ),
        ),
        child: ClipOval(
          child: Image.network(
            resolvedAvatarUrl,
            width: 24,
            height: 24,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Icon(
              LucideIcons.circleUserRound,
              size: 22,
              color: isSelected ? activeColor : inactiveColor,
            ),
          ),
        ),
      );
    }
    return Icon(
      LucideIcons.circleUserRound,
      size: 22,
      color: isSelected ? activeColor : inactiveColor,
    );
  }

  Widget _buildNavItem({
    required int index,
    required Key navKey,
    required IconData icon,
    required String label,
    required bool isDark,
    required Color activeColor,
    required Color inactiveIconColor,
    required Color inactiveLabelColor,
    required VoidCallback onTap,
    Widget? customIcon,
    String? badgeText,
  }) {
    final isSelected = _currentNavIndex == index;
    return Expanded(
      child: InkWell(
        key: navKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 7),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  customIcon ??
                      AnimatedLucideIcon(
                        icon,
                        size: 22,
                        color: isSelected ? activeColor : inactiveIconColor,
                        isActive: isSelected,
                      ),
                  if (badgeText != null && badgeText.isNotEmpty)
                    Positioned(
                      top: -5,
                      right: -9,
                      child: Container(
                        key: const ValueKey('customer_nav_notification_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4.5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? AppColors.surfaceDark : Colors.white,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          badgeText,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? activeColor : inactiveLabelColor,
                  height: 1.15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Vibrant Empty State
  Widget _buildEmptyState() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A);
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF64748B);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.brandBlue.withValues(alpha: 0.16)
                  : const Color(0xFFEFF6FF),
              shape: BoxShape.circle,
              border: Border.all(
                color: isDark
                    ? AppColors.brandBlue.withValues(alpha: 0.35)
                    : const Color(0xFFDBEAFE),
                width: 2,
              ),
            ),
            child: Icon(
              LucideIcons.packageOpen,
              size: 32,
              color: isDark ? AppColors.brandCyan : const Color(0xFF2563EB),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Chưa có đơn sửa chữa nào',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Khi Quý khách gửi thiết bị tới trung tâm kỹ thuật, toàn bộ quy trình kiểm tra, tiến độ sửa chữa và hình ảnh nghiệm thu sẽ tự động hiển thị tại đây.',
            textAlign: TextAlign.center,
            style: TextStyle(color: textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _makePhoneCall(_hotlineNumber),
                  icon: const Icon(LucideIcons.phoneCall, size: 16),
                  label: const Text('Liên hệ gửi máy mới', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: textPrimary,
                  side: BorderSide(color: border),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _fetchOrders,
                icon: const Icon(LucideIcons.refreshCw, size: 14),
                label: const Text('Làm mới', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Error Card
  Widget _buildErrorCard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.error.withValues(alpha: 0.14)
            : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? AppColors.error.withValues(alpha: 0.38)
              : const Color(0xFFFECACA),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(LucideIcons.alertTriangle, color: Color(0xFFEF4444), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: isDark
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFF991B1B),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _fetchOrders,
              icon: const Icon(LucideIcons.refreshCw, size: 14),
              label: const Text('Tải lại dữ liệu'),
            ),
          ),
        ],
      ),
    );
  }


  // ==========================================================================
  // BODY SWITCHER & SUB-SCREENS (Orders, Feedback, Notifications, Profile)
  // ==========================================================================

  Widget _buildCurrentBody({
    required String companyName,
    required String contactName,
    required String formattedPhone,
    String? resolvedAvatarUrl,
  }) {
    if (_currentNavIndex == 1) {
      if (widget.isGuest) {
        return _buildGuestFeatureGateBody(
          icon: LucideIcons.clipboardList,
          title: 'Theo dõi đơn hàng sửa chữa',
          subtitle:
              'Đăng nhập hoặc đăng ký tài khoản doanh nghiệp để xem tiến độ sửa chữa 5 bước, duyệt báo giá và lịch sử thiết bị.',
        );
      }
      return _buildOrdersListBody();
    }
    if (_currentNavIndex == 2) {
      final defaultAddress =
          (_accountProfile?['companyAddress']?.toString() ?? '').trim();
      final baseUrl = context.read<AuthProvider>().api.activeBaseUrl;
      return CustomerServiceBookingPage(
        embedded: true,
        defaultAddress: defaultAddress,
        hotlineNumber: _hotlineNumber,
        hotlineLabel: _hotlineLabel,
        onCallHotline: () => _makePhoneCall(_hotlineNumber),
        onOpenChat: _openSupportChatPage,
        onRequireLogin: widget.isGuest ? _requireLogin : null,
        catalogItems: _serviceCatalog,
        baseUrl: baseUrl,
        onOpenServiceDetail: _openServiceDetailPage,
        onRefresh: _fetchServiceCatalog,
      );
    }
    if (_currentNavIndex == 3) {
      final auth = context.read<AuthProvider>();
      final user = auth.currentUser;
      final customerCode = _accountProfile?['customerCode']?.toString() ?? '';
      final username =
          _accountProfile?['username']?.toString() ?? user?.username ?? '';
      final email = (_accountProfile?['email']?.toString() ?? '').trim();
      final companyTaxCode =
          (_accountProfile?['companyTaxCode']?.toString() ?? '').trim();
      final companyAddress =
          (_accountProfile?['companyAddress']?.toString() ?? '').trim();
      final codeDisplay = customerCode.isNotEmpty
          ? customerCode
          : (username.isNotEmpty ? username : 'Chưa cập nhật');
      final warrantyCount = _resolvedActiveWarranties.length;

      return CustomerProfileView(
        isGuest: widget.isGuest,
        onLogin: () => _openAuthPage(isRegister: false),
        onRegister: () => _openAuthPage(isRegister: true),
        onRequireLogin: widget.isGuest ? _requireLogin : null,
        companyName: companyName,
        contactName: contactName,
        formattedPhone: formattedPhone,
        email: email,
        customerCode: customerCode,
        username: username,
        companyTaxCode: companyTaxCode,
        companyAddress: companyAddress,
        resolvedAvatarUrl: resolvedAvatarUrl,
        hotlineNumber: _hotlineNumber,
        hotlineLabel: _hotlineLabel,
        warrantyOrderCount: warrantyCount,
        unreadNotificationsCount: _portalUnreadCount,
        isUploadingAvatar: _isUploadingProfileAvatar,
        settingsSectionKey: _profileSettingsSectionKey,
        onRefresh: () async {
          if (widget.isGuest) {
            await _fetchBanners();
            return;
          }
          await Future.wait([
            _fetchAccountProfile(),
            _fetchSupportConfig(),
            _fetchPortalNotifications(),
            _fetchSupportChatUnreadCount(),
          ]);
        },
        onEditProfile: _showProfileDialog,
        onChangeAvatar: _showAvatarSourcePicker,
        onCopyCustomerCode: () => _copyCustomerCodeToClipboard(codeDisplay),
        onCallHotline: () => _makePhoneCall(_hotlineNumber),
        onOpenContact: _showContactOptionsSheet,
        onOpenWarranty: _openWarrantyPage,
        onOpenSupport: _openSupportPage,
        onOpenNotifications: () => _openNotificationsPage(),
        onChangePassword: () => _showChangePasswordDialog(context),
        hasPassword: _hasAccountPassword,
        googleLinked: _isGoogleLinked,
        googleEmail: _googleEmail,
        onLinkGoogle: _handleLinkGoogleFromProfile,
        onDeleteAccount: () => _showDeleteCustomerAccountDialog(context),
        onLogout: () => _confirmLogout(context),
      );
    }
    return _buildHomeBody(companyName: companyName);
  }

  Widget _buildGuestFeatureGateBody({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.brandBlue.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 28, color: AppColors.brandBlue),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : const Color(0xFF64748B),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _openAuthPage(isRegister: true),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark
                            ? AppColors.brandCyan
                            : const Color(0xFF1769E0),
                        side: BorderSide(
                          color: isDark
                              ? AppColors.brandCyan
                              : const Color(0xFF428BF2),
                          width: 1.3,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Đăng ký',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _openAuthPage(isRegister: false),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1769E0),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Đăng nhập',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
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

  // 1. Home Body (Left-aligned Greeting -> 4 Minimalist Icon Actions -> Banner Carousel)
  Widget _buildHomeBody({
    required String companyName,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : const Color(0xFFF5F9FE);
    final headingColor =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF132668);
    final linkColor =
        isDark ? AppColors.brandCyan : const Color(0xFF1D6EE3);
    final pendingConfirmCount = _orders.where(_isAwaitingCustomerConfirmation).length +
        _quotations
            .where(
              (q) =>
                  q.status == 'SENT' ||
                  ((q.status == 'APPROVED' || q.status == 'PARTIAL_APPROVED') &&
                      q.totalApprovedAmount > 0 &&
                      !q.hasVerifiedPayment),
            )
            .length;

    return ColoredBox(
      color: pageBg,
      child: RefreshIndicator(
        onRefresh: () async {
          if (widget.isGuest) {
            await Future.wait([
              _fetchBanners(),
              _fetchServiceCatalog(),
              _fetchSupportConfig(),
            ]);
            return;
          }
          await Future.wait([
            _fetchOrders(),
            _fetchQuotations(),
            _fetchBanners(),
            _fetchServiceCatalog(),
            _fetchSupportConfig(),
            _fetchAccountProfile(),
            _fetchPortalNotifications(),
            _fetchSupportChatUnreadCount(),
          ]);
        },
        color: AppColors.brandBlue,
        child: ListView(
          key: const ValueKey('customer_home_list_view'),
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 40),
          children: [
            // 1. TOP BANNER SLIDER (banner động từ quản trị có slider)
            KeyedSubtree(
              key: const ValueKey('home_banner_carousel'),
              child: AppBannerCarousel(
                banners: _banners,
                baseUrl: context.read<AuthProvider>().api.activeBaseUrl,
                showLoadingPlaceholder: _isLoadingBanners && _banners.isEmpty,
                horizontalPadding: 16,
                viewportFraction: 0.92,
                padEnds: false,
                slideSpacing: 10,
                onActionTap: _handleCustomerBannerAction,
              ),
            ),
            const SizedBox(height: 16),

            // 1B. QUÉT MÃ QR BIẾN TẦN (TRA CỨU THÔNG TIN BIẾN TẦN)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: InkWell(
                key: const ValueKey('customer_scan_inverter_qr_btn'),
                onTap: _scanInverterQr,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF312E81), Color(0xFF4F46E5)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4F46E5).withValues(alpha: 0.22),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          LucideIcons.qrCode,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Quét QR Biến Tần (S/N)',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Xem toàn bộ thông tin, bảo hành & lịch sử sửa chữa máy',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFFE0E7FF),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: Colors.white,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 2. DỊCH VỤ NỔI BẬT + GIỚI THIỆU + MODULE TRẠNG THÁI
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Dịch vụ nổi bật',
                          style: AppTypography.primary(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: headingColor,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const ValueKey('home_tile_more_features'),
                        onTap: () => _openAllFeaturesPage(pendingConfirmCount),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Xem tất cả',
                                style: AppTypography.primary(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: linkColor,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                LucideIcons.arrowRight,
                                size: 15,
                                color: linkColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildHomeFeatureGrid(
                    isDark: isDark,
                    pendingConfirmCount: pendingConfirmCount,
                  ),
                  const SizedBox(height: 24),

                  // 3. GIỚI THIỆU VỀ CHÚNG TÔI (Header + Architectural Visual Card)
                  if (_aboutVisible) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _aboutSectionTitle,
                            style: AppTypography.primary(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: headingColor,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        InkWell(
                          key: const ValueKey('home_about_learn_more'),
                          onTap: () => _showAboutUsSheet(isDark: isDark),
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Tìm hiểu thêm',
                                  style: AppTypography.primary(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: linkColor,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  LucideIcons.arrowRight,
                                  size: 15,
                                  color: linkColor,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildHomeAboutUsCard(isDark: isDark),
                  ],

                  // 4. LIVE CUSTOMER STATUS MODULES (khi khách hàng đã đăng nhập)
                  if (!widget.isGuest) ...[
                    const SizedBox(height: 20),
                    _buildHomeOverviewKpiCard(
                      isDark: isDark,
                      pendingConfirmCount: pendingConfirmCount,
                    ),
                    const SizedBox(height: 16),
                    _buildHomeActionRequiredSection(isDark: isDark),
                    _buildHomeActiveOrderSpotlight(isDark: isDark),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeAboutUsCard({required bool isDark}) {
    final border = isDark ? AppColors.borderDark : const Color(0xFFE3ECF8);
    String? resolvedCoverUrl;
    if (_aboutImageUrl != null && _aboutImageUrl!.isNotEmpty) {
      try {
        resolvedCoverUrl =
            context.read<AuthProvider>().api.resolveUrl(_aboutImageUrl!);
      } catch (_) {
        resolvedCoverUrl = null;
      }
    }

    Widget buildDefaultAsset() => Image.asset(
          'assets/images/home_about_building.png',
          fit: BoxFit.cover,
          gaplessPlayback: true,
        );

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const ValueKey('home_about_card'),
        onTap: () => _showAboutUsSheet(isDark: isDark),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 158,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF132668).withValues(
                  alpha: isDark ? 0.22 : 0.08,
                ),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (resolvedCoverUrl != null)
                  Image.network(
                    resolvedCoverUrl,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => buildDefaultAsset(),
                  )
                else
                  buildDefaultAsset(),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 64,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          const Color(0xFF0B2352).withValues(alpha: 0.72),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _aboutCardTitle,
                              style: AppTypography.primary(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              _workshopAddress,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.primary(
                                fontSize: 11.5,
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.arrowUpRight,
                          size: 16,
                          color: Colors.white,
                        ),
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

  Future<void> _launchAboutExternalUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;
    final uri = Uri.tryParse(
      trimmed.contains('://') ? trimmed : 'https://$trimmed',
    );
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _launchAboutEmail(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return;
    final uri = Uri(scheme: 'mailto', path: trimmed);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  void _showAboutUsSheet({required bool isDark}) {
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF132668);
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final chipBg = isDark
        ? AppColors.brandBlue.withValues(alpha: 0.16)
        : const Color(0xFFEFF6FF);
    final chipFg = isDark ? AppColors.brandCyan : const Color(0xFF1769E0);

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return SafeArea(
          child: Container(
            key: const ValueKey('home_about_sheet'),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.borderDark
                            : const Color(0xFFD6E0EE),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _aboutSheetTitle,
                    style: AppTypography.primary(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _aboutDescription,
                    style: AppTypography.primary(
                      fontSize: 13.5,
                      color: textSecondary,
                      height: 1.5,
                    ),
                  ),
                  if (_aboutHighlights.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    ..._aboutHighlights.map(
                      (hl) => Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                LucideIcons.circleCheck,
                                size: 15,
                                color: isDark
                                    ? const Color(0xFF4ADE80)
                                    : const Color(0xFF16A34A),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                hl,
                                style: AppTypography.primary(
                                  fontSize: 13,
                                  color: textPrimary,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if ((_aboutWebsiteUrl != null && _aboutWebsiteUrl!.isNotEmpty) ||
                      (_aboutEmail != null && _aboutEmail!.isNotEmpty)) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (_aboutWebsiteUrl != null &&
                            _aboutWebsiteUrl!.isNotEmpty)
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                _launchAboutExternalUrl(_aboutWebsiteUrl!),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: chipBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.globe,
                                      size: 14, color: chipFg),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      _aboutWebsiteUrl!,
                                      style: AppTypography.primary(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: chipFg,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (_aboutEmail != null && _aboutEmail!.isNotEmpty)
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _launchAboutEmail(_aboutEmail!),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: chipBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.mail,
                                      size: 14, color: chipFg),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      _aboutEmail!,
                                      style: AppTypography.primary(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: chipFg,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  _buildHomeWorkshopQuickCard(isDark: isDark),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Plan A - Module 1: Compact 3-metric Overview KPI Card
  Widget _buildHomeOverviewKpiCard({
    required bool isDark,
    required int pendingConfirmCount,
  }) {
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final dividerColor = isDark
        ? AppColors.borderDark.withValues(alpha: 0.8)
        : const Color(0xFFE2E8F0);
    final labelColor =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final numberColor =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;

    Widget buildMetric({
      required Key key,
      required String label,
      required int count,
      required Color dotColor,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: count > 0 ? dotColor : numberColor,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: labelColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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

    return Container(
      key: const ValueKey('home_overview_kpi_card'),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            buildMetric(
              key: const ValueKey('home_kpi_in_progress'),
              label: 'Đang sửa',
              count: _inProgressCount,
              dotColor: isDark
                  ? const Color(0xFFFBBF24)
                  : const Color(0xFFD97706),
              onTap: () {
                setState(() {
                  _selectedFilter = 'IN_PROGRESS';
                  _currentNavIndex = 1;
                });
              },
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              indent: 14,
              endIndent: 14,
              color: dividerColor,
            ),
            buildMetric(
              key: const ValueKey('home_kpi_pending_confirm'),
              label: 'Chờ xác nhận',
              count: pendingConfirmCount,
              dotColor: isDark ? const Color(0xFF60A5FA) : AppColors.primary,
              onTap: () => _openNotificationsPage(
                initialCategory: 'CONFIRMATION',
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              indent: 14,
              endIndent: 14,
              color: dividerColor,
            ),
            buildMetric(
              key: const ValueKey('home_kpi_completed'),
              label: 'Sẵn sàng nhận',
              count: _completedCount,
              dotColor: isDark ? const Color(0xFF34D399) : AppColors.success,
              onTap: () {
                setState(() {
                  _selectedFilter = 'COMPLETED';
                  _currentNavIndex = 1;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  // Plan A - Module 2: Action Required Section (only shown when customer action is needed)
  Widget _buildHomeActionRequiredSection({required bool isDark}) {
    final pendingQuotes = _quotations.where((q) => q.status == 'SENT').toList();
    final payableQuotes = _quotations
        .where(
          (q) =>
              (q.status == 'APPROVED' || q.status == 'PARTIAL_APPROVED') &&
              q.totalApprovedAmount > 0 &&
              !q.hasVerifiedPayment,
        )
        .toList();
    final pendingConfirmOrders = _orders
        .where(_isAwaitingCustomerConfirmation)
        .toList();

    if (pendingQuotes.isEmpty &&
        payableQuotes.isEmpty &&
        pendingConfirmOrders.isEmpty) {
      return const SizedBox.shrink();
    }

    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;

    final List<Widget> actionCards = [];

    for (final q in pendingQuotes.take(2)) {
      actionCards.add(
        _buildHomeActionRowCard(
          isDark: isDark,
          surface: surface,
          border: border,
          accentColor:
              isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
          icon: LucideIcons.fileText,
          title: 'Duyệt báo giá ${q.quoteCode}',
          subtitle: 'Chi phí dự kiến: ${formatVnd(q.totalEstimatedAmount)}',
          ctaLabel: 'Xem ngay',
          textPrimary: textPrimary,
          textSecondary: textSecondary,
          onTap: () => _openQuotationModal(q),
        ),
      );
    }

    for (final q in payableQuotes.take(2)) {
      actionCards.add(
        _buildHomeActionRowCard(
          isDark: isDark,
          surface: surface,
          border: border,
          accentColor: isDark ? const Color(0xFF60A5FA) : AppColors.primary,
          icon: LucideIcons.qrCode,
          title: q.hasPendingProof
              ? '${q.quoteCode} • Đang đối soát CK'
              : 'Thanh toán báo giá ${q.quoteCode}',
          subtitle: 'Tổng duyệt: ${formatVnd(q.totalApprovedAmount)}',
          ctaLabel: q.hasPendingProof ? 'Xem' : 'Thanh toán',
          textPrimary: textPrimary,
          textSecondary: textSecondary,
          onTap: () => _openQuotationModal(q),
        ),
      );
    }

    for (final ord in pendingConfirmOrders.take(2)) {
      final orderId = ord['id']?.toString() ?? '';
      final orderCode = ord['orderCode']?.toString() ?? '';
      final orderTitle = _resolveOrderTitle(ord);
      actionCards.add(
        _buildHomeActionRowCard(
          isDark: isDark,
          surface: surface,
          border: border,
          accentColor: isDark ? AppColors.brandCyan : AppColors.brandNavy,
          icon: LucideIcons.fileCheck2,
          title: 'Xác nhận đơn $orderCode',
          subtitle: orderTitle,
          ctaLabel: 'Xác nhận',
          textPrimary: textPrimary,
          textSecondary: textSecondary,
          onTap: () {
            if (orderId.isNotEmpty) {
              _openOrderDetail(orderId);
            }
          },
        ),
      );
    }

    return Padding(
      key: const ValueKey('home_action_required_section'),
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  'Xác nhận đơn',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${pendingQuotes.length + payableQuotes.length + pendingConfirmOrders.length}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...actionCards,
        ],
      ),
    );
  }

  Widget _buildHomeActionRowCard({
    required bool isDark,
    required Color surface,
    required Color border,
    required Color accentColor,
    required IconData icon,
    required String title,
    required String subtitle,
    required String ctaLabel,
    required Color textPrimary,
    required Color textSecondary,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: isDark ? 0.18 : 0.11),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: accentColor.withValues(alpha: isDark ? 0.42 : 0.22),
                  ),
                ),
                child: Text(
                  ctaLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Plan A - Module 3: Single Active Order Spotlight Card
  Widget _buildHomeActiveOrderSpotlight({required bool isDark}) {
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    Map<String, dynamic>? spotlightOrder;
    if (_orders.isNotEmpty) {
      spotlightOrder = _orders.where((o) {
        final st = (o['status'] ?? '').toString().toUpperCase();
        return st != 'DELIVERED' && st != 'CANCELLED' && st != 'RETURNED';
      }).firstOrNull ?? _orders.first;
    }

    return Column(
      key: const ValueKey('home_active_order_spotlight'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Đơn mới nhất',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              key: const ValueKey('home_spotlight_view_all'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                foregroundColor:
                    isDark ? AppColors.brandCyan : AppColors.brandBlue,
              ),
              onPressed: () {
                setState(() {
                  _selectedFilter = 'ALL';
                  _currentNavIndex = 1;
                });
              },
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Xem tất cả',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(width: 2),
                  Icon(LucideIcons.chevronRight, size: 14),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_isLoading && _orders.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.brandBlue,
                ),
              ),
            ),
          )
        else if (spotlightOrder == null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Icon(
                  LucideIcons.clipboardCheck,
                  size: 24,
                  color: isDark ? AppColors.brandCyan : AppColors.brandNavy,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Chưa có thiết bị đang sửa chữa',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Gửi yêu cầu mới để kỹ thuật viên tiếp nhận nhanh.',
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor:
                        isDark ? AppColors.brandCyan : AppColors.brandBlue,
                  ),
                  onPressed: _showNewRequestDialog,
                  child: const Text(
                    'Tạo yêu cầu',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          )
        else
          _buildHomeSpotlightOrderCard(
            ord: spotlightOrder,
            isDark: isDark,
            surface: surface,
            border: border,
            textPrimary: textPrimary,
            textSecondary: textSecondary,
          ),
      ],
    );
  }

  Widget _buildHomeSpotlightOrderCard({
    required Map<String, dynamic> ord,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final orderId = ord['id']?.toString() ?? '';
    final orderCode = ord['orderCode']?.toString() ?? '';
    final orderTitle = _resolveOrderTitle(ord);
    final status = (ord['status'] ?? 'PENDING').toString();
    final friendlyStatus = _translateStatusToVietnamese(
      status,
      (ord['statusLabel'] ?? ord['friendlyStatus'])?.toString(),
    );
    final statusColor = _getStatusColor(status);
    final statusBgColor = isDark
        ? statusColor.withValues(alpha: 0.18)
        : _getStatusBgColor(status);
    final isCompleted = status == 'COMPLETED' || status == 'DELIVERED';
    final timelineStep = _getTimelineStep(status);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (orderId.isNotEmpty) {
            _openOrderDetail(orderId);
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      orderCode,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusBgColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      friendlyStatus,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                orderTitle,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              _buildMiniProgressTimeline(
                timelineStep,
                isCompleted: isCompleted,
                isDelivered: status == 'DELIVERED',
                statusCode: status,
                workflowStepId: ord['workflowStepId']?.toString(),
                workflowStepName: ord['workflowStepName']?.toString(),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (isCompleted)
                    Builder(
                      builder: (_) {
                        final spotlightRating = _findOrderRating(orderCode);
                        if (spotlightRating != null) {
                          final stars = _parseRatingValue(spotlightRating);
                          return InkWell(
                            key: const ValueKey('home_spotlight_rated_badge'),
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _openOrderRatingSheet(
                              orderCode: orderCode,
                              deviceModel: orderTitle,
                              existingRating: spotlightRating,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 14,
                                    color: Color(0xFFF59E0B),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Đã đánh giá $stars/5',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF059669),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        return InkWell(
                          key: const ValueKey('home_spotlight_rate_btn'),
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _openOrderRatingSheet(
                            orderCode: orderCode,
                            deviceModel: orderTitle,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.16)
                                  : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFFFBBF24)
                                        .withValues(alpha: 0.42)
                                    : const Color(0xFFFDE68A),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 13,
                                  color: isDark
                                      ? const Color(0xFFFBBF24)
                                      : const Color(0xFFD97706),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Đánh giá đơn',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? const Color(0xFFFDE68A)
                                        : const Color(0xFF92400E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    )
                  else
                    const SizedBox.shrink(),
                  Flexible(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'Xem chi tiết tiến độ',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.brandCyan
                                  : AppColors.brandBlue,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          LucideIcons.chevronRight,
                          size: 14,
                          color: isDark
                              ? AppColors.brandCyan
                              : AppColors.brandBlue,
                        ),
                      ],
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

  // Plan A - Module 4: Workshop Address & Quick Directions Card
  Widget _buildHomeWorkshopQuickCard({required bool isDark}) {
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final iconColor = isDark ? AppColors.brandCyan : AppColors.brandNavy;

    return Container(
      key: const ValueKey('home_workshop_quick_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.mapPin, size: 18, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _aboutWorkshopName,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _workshopAddress,
            style: TextStyle(
              fontSize: 12.5,
              color: textPrimary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(LucideIcons.clock, size: 13, color: textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Giờ làm việc: $_workingHours',
                  style: TextStyle(fontSize: 11.5, color: textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  key: const ValueKey('home_workshop_directions_btn'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        isDark ? AppColors.brandBlue : AppColors.brandNavy,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _openGoogleMaps(directions: true),
                  icon: const Icon(LucideIcons.navigation, size: 15),
                  label: const Text(
                    'Chỉ đường',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('home_workshop_map_btn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: iconColor,
                    side: BorderSide(color: border),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _openSupportPage,
                  icon: const Icon(LucideIcons.map, size: 15),
                  label: const Text(
                    'Xem bản đồ',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 2. Dedicated Orders List Body (Navbar Tab 1: "Đơn hàng")
  Widget _buildOrdersListBody() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A);

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          _fetchOrders(),
          _fetchQuotations(),
        ]);
      },
      color: AppColors.brandBlue,
      child: ListView(
        key: const ValueKey('customer_orders_list_view'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          _buildSearchBar(),
          const SizedBox(height: 14),

          // PENDING QUOTATIONS ALERTS
          _buildPendingQuotationsBanners(),

          // QUICK FILTERS
          _buildFilterTabs(),
          const SizedBox(height: 18),

          // SECTION HEADER
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Đơn hàng sửa chữa',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDBEAFE),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_filteredOrders.length}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: const Color(0xFF2563EB),
                ),
                onPressed: _fetchOrders,
                icon: const Icon(LucideIcons.refreshCw, size: 13),
                label: const Text(
                  'Làm mới',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ORDER LIST / EMPTY STATE / LOADING
          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: CircularProgressIndicator(
                  color: Color(0xFF2563EB),
                ),
              ),
            )
          else if (_error != null)
            _buildErrorCard()
          else if (_filteredOrders.isEmpty)
            _buildEmptyState()
          else
            ..._filteredOrders.map(_buildOrderCard),

          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildFeatureIcon({
    String? assetPath,
    bool tintSvg = false,
    required IconData fallbackIcon,
    required Color fallbackColor,
    double size = 44,
    double svgSize = 32,
    double fallbackIconSize = 26,
  }) {
    if (assetPath != null && assetPath.isNotEmpty) {
      if (assetPath.toLowerCase().endsWith('.svg')) {
        return SizedBox(
          width: size,
          height: size,
          child: Center(
            child: SvgPicture.asset(
              assetPath,
              width: svgSize,
              height: svgSize,
              fit: BoxFit.contain,
              colorFilter: tintSvg
                  ? ColorFilter.mode(fallbackColor, BlendMode.srcIn)
                  : null,
            ),
          ),
        );
      }
      final cacheDim = (size * 3).round();
      return SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          fit: BoxFit.contain,
          cacheWidth: cacheDim,
          cacheHeight: cacheDim,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => Center(
            child: AnimatedLucideIcon(
              fallbackIcon,
              size: fallbackIconSize,
              color: fallbackColor,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: AnimatedLucideIcon(
          fallbackIcon,
          size: fallbackIconSize,
          color: fallbackColor,
        ),
      ),
    );
  }

  Widget _buildHomeFeatureGrid({
    required bool isDark,
    required int pendingConfirmCount,
  }) {
    final cardBg = isDark ? AppColors.surfaceDark : const Color(0xFFF0F5FE);
    final cardBorder = isDark ? AppColors.borderDark : const Color(0xFFE4EEFC);
    final labelColor =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF15295E);

    const slotKeys = [
      ValueKey('home_tile_create_order'),
      ValueKey('home_tile_services'),
      ValueKey('home_tile_warranty'),
      ValueKey('home_tile_protection'),
    ];
    final catalogSource = _serviceCatalog.isNotEmpty
        ? _serviceCatalog
        : ServiceCatalogItem.defaults;
    final featuredItems = <ServiceCatalogItem>[
      for (int i = 0; i < 4; i++)
        i < catalogSource.length
            ? catalogSource[i]
            : ServiceCatalogItem.defaults[i],
    ];
    final services = [
      for (int i = 0; i < 4; i++)
        (
          key: slotKeys[i],
          label: featuredItems[i].code == 'repair' &&
                  featuredItems[i].title == 'Sửa chữa biến tần'
              ? 'Sửa chữa\nbiến tần'
              : featuredItems[i].title,
          icon: featuredItems[i].iconData,
          onTap: () => _openServiceDetailPage(featuredItems[i]),
        ),
    ];

    Widget buildCard(
      ({Key key, String label, IconData icon, VoidCallback onTap}) item,
    ) {
      return Expanded(
        child: Container(
          height: 118,
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cardBorder),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF132668).withValues(
                  alpha: isDark ? 0.20 : 0.045,
                ),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              key: item.key,
              onTap: item.onTap,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF4CA4FD),
                          Color(0xFF1668E0),
                        ],
                      ).createShader(bounds),
                      blendMode: BlendMode.srcIn,
                      child: Icon(
                        item.icon,
                        size: 38,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      item.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.primary(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: labelColor,
                        height: 1.22,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('home_feature_grid'),
      children: [
        Row(
          children: [
            buildCard(services[0]),
            const SizedBox(width: 12),
            buildCard(services[1]),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            buildCard(services[2]),
            const SizedBox(width: 12),
            buildCard(services[3]),
          ],
        ),
      ],
    );
  }

  Future<void> _openNotificationsPage({
    String initialCategory = 'ALL',
  }) async {
    if (!_requireLogin('xem thông báo đơn hàng & báo giá')) return;
    _notificationsInitialCategory = initialCategory;
    _refreshPortalNotifications();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (pageCtx) {
          final isDark = Theme.of(pageCtx).brightness == Brightness.dark;
          return Scaffold(
            key: const ValueKey('customer_notifications_page'),
            backgroundColor: isDark
                ? AppColors.backgroundDark
                : OrderManagerPalette.surfaceLight,
            appBar: AppBar(
              centerTitle: true,
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              foregroundColor: SoftNavyHeaderBackground.foregroundColor(isDark),
              systemOverlayStyle: SoftNavyHeaderBackground.overlayStyle(isDark),
              flexibleSpace: CustomerProfileView.buildHeaderBackground(isDark),
              title: const Text(
                'Thông báo',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            body: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: CustomerProfileView.buildHeaderAmbientTransition(
                    isDark,
                  ),
                ),
                CustomerNotificationsView(
                  notifications: _portalNotifications,
                  unreadCount: _portalUnreadCount,
                  isLoading: _loadingNotifications,
                  orders: _orders,
                  quotations: _quotations,
                  initialCategory: _notificationsInitialCategory,
                  onRefresh: () async {
                    await Future.wait([
                      _refreshPortalNotifications(),
                      _fetchOrders(),
                      _fetchQuotations(),
                    ]);
                  },
                  onMarkAllRead: _markAllPortalNotificationsRead,
                  onTapNotification: _handlePortalNotificationItemTap,
                  onOpenOrder: _openOrderDetail,
                  onOpenQuotation: (q) => _openQuotationModal(q),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openServicesBookingPage() async {
    final defaultAddress =
        (_accountProfile?['companyAddress']?.toString() ?? '').trim();
    final baseUrl = context.read<AuthProvider>().api.activeBaseUrl;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CustomerServiceBookingPage(
          defaultAddress: defaultAddress,
          hotlineNumber: _hotlineNumber,
          hotlineLabel: _hotlineLabel,
          onCallHotline: () => _makePhoneCall(_hotlineNumber),
          onOpenChat: _openSupportChatPage,
          onRequireLogin: widget.isGuest ? _requireLogin : null,
          catalogItems: _serviceCatalog,
          baseUrl: baseUrl,
          onOpenServiceDetail: _openServiceDetailPage,
        ),
      ),
    );
  }

  Future<void> _openAllFeaturesPage(int pendingConfirmCount) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (pageCtx) {
          final isDark = Theme.of(pageCtx).brightness == Brightness.dark;
          final iconColor = isDark ? AppColors.brandCyan : AppColors.brandNavy;
          final textPrimary =
              isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
          final textSecondary = isDark
              ? AppColors.textSecondaryDark
              : AppColors.textSecondaryLight;
          final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
          final borderColor =
              isDark ? AppColors.borderDark : AppColors.borderLight;

          void runAfterClose(VoidCallback action) {
            Navigator.of(pageCtx).pop();
            if (!mounted) return;
            action();
          }

          final activeCatalog = _serviceCatalog.isNotEmpty
              ? _serviceCatalog
              : ServiceCatalogItem.defaults;

          final sections = [
            (
              title: 'DỊCH VỤ NỔI BẬT',
              items: [
                for (final item in activeCatalog)
                  (
                    key: ValueKey('all_features_service_${item.code}'),
                    label: item.title,
                    icon: item.iconData,
                    assetPath: null as String?,
                    tintSvg: false,
                    badge: null as String?,
                    onTap: () => runAfterClose(
                      () => _openServiceDetailPage(item),
                    ),
                  ),
              ],
            ),
            (
              title: 'DỊCH VỤ & ĐƠN HÀNG',
              items: [
                (
                  key: const ValueKey('all_features_tile_create_order'),
                  label: 'Tạo yêu cầu\nsửa chữa',
                  icon: LucideIcons.plusCircle,
                  assetPath: 'assets/icons/tao_yeu_cau_sua_chua.svg' as String?,
                  tintSvg: false,
                  badge: null as String?,
                  onTap: () => runAfterClose(_showNewRequestDialog),
                ),
                (
                  key: const ValueKey('all_features_tile_services'),
                  label: 'Đặt dịch vụ',
                  icon: LucideIcons.wrench,
                  assetPath: 'assets/icons/dich_vu.svg' as String?,
                  tintSvg: true,
                  badge: null as String?,
                  onTap: () => runAfterClose(_openServicesBookingPage),
                ),
                (
                  key: const ValueKey('all_features_tile_orders'),
                  label: 'Đơn hàng\nsửa chữa',
                  icon: LucideIcons.clipboardList,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: null as String?,
                  onTap: () => runAfterClose(() {
                    if (!_requireLogin('theo dõi đơn hàng sửa chữa')) return;
                    setState(() => _currentNavIndex = 1);
                  }),
                ),
                (
                  key: const ValueKey('all_features_tile_confirmations'),
                  label: 'Xác nhận\nđơn hàng',
                  icon: LucideIcons.fileCheck2,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: pendingConfirmCount > 0 ? 'Mới' : null,
                  onTap: () => runAfterClose(
                    () => _openNotificationsPage(
                      initialCategory: 'CONFIRMATION',
                    ),
                  ),
                ),
                (
                  key: const ValueKey('all_features_tile_scan_inverter_qr'),
                  label: 'Quét QR\nbiến tần',
                  icon: LucideIcons.qrCode,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: null as String?,
                  onTap: () => runAfterClose(_scanInverterQr),
                ),
                (
                  key: const ValueKey('all_features_tile_warranty'),
                  label: 'Sổ bảo hành\nđiện tử',
                  icon: LucideIcons.shieldCheck,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: null as String?,
                  onTap: () => runAfterClose(_openWarrantyPage),
                ),
              ],
            ),
            (
              title: 'HỖ TRỢ & PHẢN HỒI',
              items: [
                (
                  key: const ValueKey('all_features_tile_chat'),
                  label: 'Chat hỗ trợ\nkỹ thuật',
                  icon: LucideIcons.messageCircle,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: (!widget.isGuest && _supportChatUnreadCount > 0)
                      ? (_supportChatUnreadCount > 9
                            ? '9+'
                            : '$_supportChatUnreadCount')
                      : null,
                  onTap: () => runAfterClose(_openSupportChatPage),
                ),
                (
                  key: const ValueKey('all_features_tile_direct_call'),
                  label: 'Liên hệ\ntrực tiếp',
                  icon: LucideIcons.phoneCall,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: null as String?,
                  onTap: () => runAfterClose(
                    () => _makePhoneCall(_hotlineNumber),
                  ),
                ),
                (
                  key: const ValueKey('all_features_tile_feedback'),
                  label: 'Gửi phản hồi\ndịch vụ',
                  icon: LucideIcons.messageSquareHeart,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: null as String?,
                  onTap: () => runAfterClose(_openFeedbackPage),
                ),
                (
                  key: const ValueKey('all_features_tile_workshop'),
                  label: 'Tìm xưởng\n& Bản đồ',
                  icon: LucideIcons.mapPin,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: null as String?,
                  onTap: () => runAfterClose(_openSupportPage),
                ),
              ],
            ),
            (
              title: 'TÀI KHOẢN & HỆ THỐNG',
              items: [
                (
                  key: const ValueKey('all_features_tile_notifications'),
                  label: 'Thông báo',
                  icon: LucideIcons.bell,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: _portalUnreadCount > 0
                      ? (_portalUnreadCount > 9 ? '9+' : '$_portalUnreadCount')
                      : null,
                  onTap: () => runAfterClose(() => _openNotificationsPage()),
                ),
                (
                  key: const ValueKey('all_features_tile_profile'),
                  label: 'Hồ sơ\ncá nhân',
                  icon: LucideIcons.circleUserRound,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: null as String?,
                  onTap: () => runAfterClose(() {
                    setState(() => _currentNavIndex = 3);
                    _fetchAccountProfile();
                  }),
                ),
                (
                  key: const ValueKey('all_features_tile_settings'),
                  label: 'Cài đặt\nứng dụng',
                  icon: LucideIcons.slidersHorizontal,
                  assetPath: null as String?,
                  tintSvg: false,
                  badge: null as String?,
                  onTap: () => runAfterClose(_openSettingsFromHeader),
                ),
              ],
            ),
          ];

          return Scaffold(
            key: const ValueKey('customer_all_features_page'),
            backgroundColor: CustomerProfileView.pageBackground(isDark),
            appBar: CustomerProfileView.buildPortalAppBar(
              isDark: isDark,
              centerTitle: true,
              title: const Text(
                'Tất cả tính năng',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            body: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              itemCount: sections.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (_, sIdx) {
                final section = sections[sIdx];
                return Container(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.title,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: section.items.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1.05,
                        ),
                        itemBuilder: (_, idx) {
                          final item = section.items[idx];
                          return InkWell(
                            key: item.key,
                            borderRadius: BorderRadius.circular(14),
                            onTap: item.onTap,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 8,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      _buildFeatureIcon(
                                        assetPath: item.assetPath,
                                        tintSvg: item.tintSvg,
                                        fallbackIcon: item.icon,
                                        fallbackColor: iconColor,
                                        size: 40,
                                        svgSize: 28,
                                        fallbackIconSize: 25,
                                      ),
                                      if (item.badge != null)
                                        Positioned(
                                          top: -2,
                                          right: -8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.error,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              item.badge!,
                                              style: const TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    item.label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: textPrimary,
                                      height: 1.22,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  // 2. Feedback Body
  Widget _buildFeedbackBody() {
    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          _fetchOrders(),
          _fetchMyFeedbacks(),
        ]);
      },
      color: const Color(0xFF2563EB),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        children: [
          _buildFeedbackHeaderBanner(),
          const SizedBox(height: 16),
          _buildFeedbackTabSwitcher(),
          const SizedBox(height: 16),
          if (_feedbackViewMode == 'CREATE')
            _buildFeedbackCreateForm()
          else
            _buildFeedbackHistoryList(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildFeedbackHeaderBanner() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.brandNavy, AppColors.brandBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandNavy.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
            ),
            child: const Icon(LucideIcons.messageSquare, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phản hồi & Đánh giá dịch vụ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                SizedBox(height: 4),
                Text(
                  'Ý kiến của Quý khách là kim chỉ nam để LikeNew không ngừng nâng cao chất lượng.',
                  style: TextStyle(fontSize: 12, color: Color(0xFFE2E8F0), height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackTabSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _feedbackViewMode = 'CREATE'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _feedbackViewMode == 'CREATE' ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _feedbackViewMode == 'CREATE'
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.messageSquarePlus,
                        size: 15,
                        color: _feedbackViewMode == 'CREATE' ? AppColors.brandNavy : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Gửi phản hồi mới',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: _feedbackViewMode == 'CREATE' ? FontWeight.bold : FontWeight.w600,
                            color: _feedbackViewMode == 'CREATE' ? AppColors.brandNavy : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _feedbackViewMode = 'HISTORY'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _feedbackViewMode == 'HISTORY' ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: _feedbackViewMode == 'HISTORY'
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.history,
                        size: 15,
                        color: _feedbackViewMode == 'HISTORY' ? AppColors.brandNavy : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Lịch sử phản hồi (${_myFeedbacks.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: _feedbackViewMode == 'HISTORY' ? FontWeight.bold : FontWeight.w600,
                            color: _feedbackViewMode == 'HISTORY' ? AppColors.brandNavy : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackCreateForm() {
    final authUser = context.read<AuthProvider>().currentUser;
    final profileEmail = (_accountProfile?['email']?.toString() ?? authUser?.email ?? '').trim();
    final profilePhone = (_accountProfile?['phone']?.toString() ?? authUser?.phone ?? '').trim();
    if (_feedbackContactEmailController.text.isEmpty && profileEmail.isNotEmpty) {
      _feedbackContactEmailController.text = profileEmail;
    }
    if (_feedbackContactPhoneController.text.isEmpty && profilePhone.isNotEmpty) {
      _feedbackContactPhoneController.text = profilePhone;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Thanh liên hệ nhanh đa kênh (Chat trực tiếp / Zalo / Email)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Cần trao đổi ngay? Chọn kênh liên hệ nhanh:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                        foregroundColor: const Color(0xFF2563EB),
                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _openSupportChatPage,
                      icon: const Icon(LucideIcons.messageCircle, size: 14),
                      label: const Text('Chat', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                        foregroundColor: const Color(0xFF0068FF),
                        side: const BorderSide(color: Color(0xFFBAE6FD)),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _openZaloSupport,
                      icon: SvgPicture.asset(
                        'assets/icons/zalo.svg',
                        width: 16,
                        height: 16,
                        fit: BoxFit.contain,
                      ),
                      label: const Text('Zalo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                        foregroundColor: const Color(0xFFB45309),
                        side: const BorderSide(color: Color(0xFFFDE68A)),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _openEmailSupport,
                      icon: SvgPicture.asset(
                        'assets/icons/gmail.svg',
                        width: 16,
                        height: 16,
                        fit: BoxFit.contain,
                      ),
                      label: const Text('Email', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 1. Phân loại phản hồi
        const Text(
          '1. Mục đích phản hồi*',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildFeedbackTypeCard(
              type: 'SERVICE_QUALITY',
              title: 'Đánh giá',
              subtitle: 'Chất lượng đơn',
              icon: LucideIcons.star,
              activeColor: const Color(0xFFEAB308),
            ),
            const SizedBox(width: 8),
            _buildFeedbackTypeCard(
              type: 'WARRANTY_ISSUE',
              title: 'Khiếu nại',
              subtitle: 'Bảo hành / Lỗi lại',
              icon: LucideIcons.alertTriangle,
              activeColor: const Color(0xFFEF4444),
            ),
            const SizedBox(width: 8),
            _buildFeedbackTypeCard(
              type: 'SUGGESTION',
              title: 'Góp ý',
              subtitle: 'Cải tiến dịch vụ',
              icon: LucideIcons.lightbulb,
              activeColor: const Color(0xFF3B82F6),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // 2. Chọn đơn hàng liên quan
        const Text(
          '2. Chọn đơn hàng sửa chữa liên quan',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _feedbackSelectedOrderCode,
              hint: const Text('Chọn đơn hàng (hoặc ý kiến chung)', style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8))),
              items: [
                const DropdownMenuItem<String>(
                  value: null,
                  child: Text('Ý kiến chung (Không thuộc đơn cụ thể)', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                ),
                ..._orders.map((o) {
                  final code = (o['orderCode'] ?? '').toString();
                  final title = _resolveOrderTitle(o);
                  return DropdownMenuItem<String>(
                    value: code,
                    child: Text(
                      '$code - $title',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }),
              ],
              onChanged: (val) {
                setState(() => _feedbackSelectedOrderCode = val);
              },
            ),
          ),
        ),
        const SizedBox(height: 18),

        // 3. Đánh giá số sao (Nếu không phải Góp ý thuần)
        if (_feedbackType != 'SUGGESTION') ...[
          const Text(
            '3. Mức độ hài lòng của Quý khách*',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    final star = index + 1;
                    return GestureDetector(
                      onTap: () => setState(() => _feedbackRating = star),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          LucideIcons.star,
                          size: 36,
                          color: star <= _feedbackRating ? const Color(0xFFEAB308) : const Color(0xFFCBD5E1),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                Text(
                  _getRatingLabel(_feedbackRating),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: _getRatingColor(_feedbackRating),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],

        // 4. Thẻ đánh giá nhanh
        Text(
          _feedbackType == 'SERVICE_QUALITY'
              ? '4. Điểm Quý khách ấn tượng nhất'
              : (_feedbackType == 'WARRANTY_ISSUE'
                  ? '4. Vấn đề thiết bị đang gặp phải*'
                  : '3. Chủ đề đóng góp ý kiến*'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _getTagsForFeedbackType(_feedbackType).map((tag) {
            final isSelected = _feedbackSelectedTags.contains(tag);
            return FilterChip(
              label: Text(tag),
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? const Color(0xFF1D4ED8) : const Color(0xFF334155),
              ),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _feedbackSelectedTags.add(tag);
                  } else {
                    _feedbackSelectedTags.remove(tag);
                  }
                });
              },
              backgroundColor: Colors.white,
              selectedColor: const Color(0xFFDBEAFE),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),

        // 5. Nội dung phản hồi chi tiết
        const Text(
          '5. Nội dung phản hồi / góp ý chi tiết*',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: TextFormField(
            controller: _feedbackContentController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: _feedbackType == 'SERVICE_QUALITY'
                  ? 'Chia sẻ trải nghiệm sửa chữa và vận hành thiết bị của Quý khách...'
                  : (_feedbackType == 'WARRANTY_ISSUE'
                      ? 'Mô tả chi tiết lỗi phát sinh, mã lỗi trên màn hình hoặc yêu cầu hỗ trợ...'
                      : 'Ý kiến đóng góp giúp cải tiến dịch vụ, quy trình hoặc phần mềm...'),
              hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.all(14),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 6. Đính kèm hình ảnh
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                '6. Đính kèm hình ảnh hiện trường (Tùy chọn)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Chụp ảnh',
                  icon: const Icon(LucideIcons.camera, size: 20, color: Color(0xFF2563EB)),
                  onPressed: () => _pickFeedbackImage(ImageSource.camera),
                ),
                IconButton(
                  tooltip: 'Chọn từ thư viện',
                  icon: const Icon(LucideIcons.image, size: 20, color: Color(0xFF2563EB)),
                  onPressed: () => _pickFeedbackImage(ImageSource.gallery),
                ),
              ],
            ),
          ],
        ),
        if (_feedbackImages.isNotEmpty) ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 80,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _feedbackImages.length,
              separatorBuilder: (_, index) => const SizedBox(width: 10),
              itemBuilder: (ctx, i) {
                final file = _feedbackImages[i];
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(
                        File(file.path),
                        width: 80,
                        height: 80,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: -6,
                      right: -6,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _feedbackImages.removeAt(i));
                        },
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Color(0xFFEF4444),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(LucideIcons.x, size: 12, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 16),

        // 7. Yêu cầu khẩn cấp
        if (_feedbackType == 'WARRANTY_ISSUE') ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: _feedbackIsUrgent,
                  activeColor: const Color(0xFFDC2626),
                  onChanged: (v) => setState(() => _feedbackIsUrgent = v ?? false),
                ),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Yêu cầu kỹ sư gọi lại khẩn cấp',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF991B1B)),
                      ),
                      Text(
                        'Đánh dấu nếu dây chuyền nhà máy đang ngừng trệ do thiết bị gặp sự cố.',
                        style: TextStyle(fontSize: 11, color: Color(0xFFB91C1C)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ] else ...[
          const SizedBox(height: 10),
        ],

        // 7b. Kênh ưu tiên nhận phản hồi
        const Text(
          'Kênh Quý khách muốn nhận phản hồi*',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildPreferredChannelCard(
              value: 'IN_APP_CHAT',
              label: 'Chat trực tiếp',
              icon: LucideIcons.messageCircle,
              color: const Color(0xFF2563EB),
            ),
            const SizedBox(width: 8),
            _buildPreferredChannelCard(
              value: 'EMAIL',
              label: 'Qua Email',
              svgAsset: 'assets/icons/gmail.svg',
              color: const Color(0xFFD97706),
            ),
            const SizedBox(width: 8),
            _buildPreferredChannelCard(
              value: 'ZALO',
              label: 'Qua Zalo',
              svgAsset: 'assets/icons/zalo.svg',
              color: const Color(0xFF0068FF),
            ),
          ],
        ),
        if (_feedbackPreferredChannel == 'EMAIL') ...[
          const SizedBox(height: 10),
          TextFormField(
            controller: _feedbackContactEmailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'Email nhận phản hồi*',
              hintText: 'nhap-email@example.com',
              prefixIcon: const Icon(LucideIcons.mail, size: 16),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ] else if (_feedbackPreferredChannel == 'ZALO') ...[
          const SizedBox(height: 10),
          TextFormField(
            controller: _feedbackContactPhoneController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'Số điện thoại Zalo nhận phản hồi*',
              hintText: '09xxxxxxxx',
              prefixIcon: const Icon(LucideIcons.phone, size: 16),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
        const SizedBox(height: 18),

        // 8. Nút Gửi phản hồi
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _isSubmittingFeedback ? null : _submitFeedback,
            icon: _isSubmittingFeedback
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(LucideIcons.send, size: 18),
            label: Text(
              _isSubmittingFeedback ? 'Đang gửi phản hồi...' : 'Gửi phản hồi ngay',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPreferredChannelCard({
    required String value,
    required String label,
    IconData? icon,
    String? svgAsset,
    required Color color,
  }) {
    final selected = _feedbackPreferredChannel == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _feedbackPreferredChannel = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.1) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? color : const Color(0xFFE2E8F0),
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            children: [
              if (svgAsset != null)
                SvgPicture.asset(
                  svgAsset,
                  width: 20,
                  height: 20,
                  fit: BoxFit.contain,
                )
              else if (icon != null)
                Icon(icon, size: 20, color: selected ? color : const Color(0xFF64748B)),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  color: selected ? color : const Color(0xFF334155),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackTypeCard({
    required String type,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color activeColor,
  }) {
    final isSelected = _feedbackType == type;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _feedbackType = type;
            _feedbackSelectedTags.clear();
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? activeColor.withValues(alpha: 0.1) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? activeColor : const Color(0xFFE2E8F0),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 22, color: isSelected ? activeColor : const Color(0xFF64748B)),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? activeColor : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  color: isSelected ? activeColor.withValues(alpha: 0.8) : const Color(0xFF94A3B8),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getRatingLabel(int rating) {
    switch (rating) {
      case 5:
        return '🌟 Xuất sắc! Rất hài lòng';
      case 4:
        return '😊 Hài lòng, chất lượng tốt';
      case 3:
        return '😐 Bình thường / Tạm ổn';
      case 2:
        return '🙁 Chưa đạt kỳ vọng';
      case 1:
        return '😞 Rất không hài lòng';
      default:
        return 'Hài lòng';
    }
  }

  Color _getRatingColor(int rating) {
    if (rating >= 4) return const Color(0xFF16A34A);
    if (rating == 3) return const Color(0xFFD97706);
    return const Color(0xFFDC2626);
  }

  List<String> _getTagsForFeedbackType(String type) {
    if (type == 'SERVICE_QUALITY') {
      return [
        'Sửa chữa nhanh chóng',
        'Máy chạy rất êm & ổn định',
        'Kỹ thuật nhiệt tình',
        'Đóng gói & Giao nhận chu đáo',
        'Báo giá minh bạch',
        'Tư vấn kỹ thuật chuẩn xác',
      ];
    }
    if (type == 'WARRANTY_ISSUE') {
      return [
        'Máy bị báo lỗi lại',
        'Quạt tản nhiệt kêu to',
        'Cần kỹ sư gọi lại gấp',
        'Cần căn chỉnh lại thông số',
        'Hư hại vỏ trong lúc vận chuyển',
        'Tem niêm phong có vấn đề',
      ];
    }
    return [
      'Thời gian báo giá nhanh hơn',
      'Đề xuất thêm tính năng app',
      'Quy trình giao nhận máy',
      'Chính sách giá linh kiện',
      'Bổ sung hướng dẫn cài đặt mã lỗi',
    ];
  }

  Future<void> _pickFeedbackImage(ImageSource source) async {
    try {
      final img = await _imagePicker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (img != null) {
        setState(() {
          _feedbackImages.add(img);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể chọn ảnh: $e')),
        );
      }
    }
  }

  Future<void> _fetchMyFeedbacks() async {
    final api = context.read<AuthProvider>().api;
    try {
      final res = await api.get('/api/v1/customer/feedbacks?size=100');
      if (!mounted) return;
      List<dynamic>? rawList;
      if (res is Map<String, dynamic>) {
        if (res['content'] is List) {
          rawList = res['content'] as List;
        } else if (res['data'] is Map<String, dynamic> &&
            (res['data'] as Map<String, dynamic>)['content'] is List) {
          rawList = (res['data'] as Map<String, dynamic>)['content'] as List;
        }
      }
      if (rawList != null) {
        setState(() {
          _myFeedbacks = List<Map<String, dynamic>>.from(rawList!);
        });
      }
    } catch (_) {}
  }

  Future<void> _submitFeedback() async {
    final content = _feedbackContentController.text.trim();
    if (content.isEmpty && _feedbackSelectedTags.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text('Vui lòng chọn đánh giá nhanh hoặc nhập nội dung phản hồi.'),
        ),
      );
      return;
    }

    final contactEmail = _feedbackContactEmailController.text.trim();
    final contactPhone = _feedbackContactPhoneController.text.trim();
    if (_feedbackPreferredChannel == 'EMAIL' &&
        (contactEmail.isEmpty || !contactEmail.contains('@'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text('Vui lòng nhập Email hợp lệ để nhận phản hồi qua Email.'),
        ),
      );
      return;
    }
    if (_feedbackPreferredChannel == 'ZALO' && contactPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text('Vui lòng nhập số điện thoại Zalo để nhận phản hồi qua Zalo.'),
        ),
      );
      return;
    }

    setState(() => _isSubmittingFeedback = true);

    final selectedOrderModel = _feedbackSelectedOrderCode != null
        ? _orders
            .firstWhere(
              (o) => o['orderCode']?.toString() == _feedbackSelectedOrderCode,
              orElse: () => {},
            )['deviceName']
            ?.toString()
        : null;

    final api = context.read<AuthProvider>().api;
    try {
      final uploadedImageUrls = <String>[];
      for (final img in _feedbackImages) {
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last.toLowerCase();
        final contentType = ext == 'png'
            ? 'image/png'
            : ext == 'webp'
                ? 'image/webp'
                : 'image/jpeg';
        final uploadRes = await api.postMultipart(
          '/api/v1/customer/feedbacks/upload-image',
          fields: {},
          filename: img.name,
          bytes: bytes,
          contentType: contentType,
        );
        final dataObj = uploadRes is Map<String, dynamic>
            ? (uploadRes['data'] is Map<String, dynamic>
                ? uploadRes['data'] as Map<String, dynamic>
                : uploadRes)
            : null;
        final url = dataObj?['imageUrl']?.toString();
        if (url != null && url.isNotEmpty) {
          uploadedImageUrls.add(url);
        }
      }

      final payload = {
        'orderCode': _feedbackSelectedOrderCode ?? 'Ý kiến chung',
        'deviceModel': selectedOrderModel,
        'rating': _feedbackRating,
        'type': _feedbackType,
        'typeName': _feedbackType == 'SERVICE_QUALITY'
            ? 'Đánh giá chất lượng'
            : (_feedbackType == 'WARRANTY_ISSUE' ? 'Khiếu nại / Bảo hành' : 'Đóng góp ý kiến'),
        'tags': _feedbackSelectedTags.toList(),
        'content': content.isNotEmpty ? content : _feedbackSelectedTags.join(', '),
        'images': uploadedImageUrls,
        'isUrgent': _feedbackIsUrgent,
        'preferredChannel': _feedbackPreferredChannel,
        if (contactEmail.isNotEmpty) 'contactEmail': contactEmail,
        if (contactPhone.isNotEmpty) 'contactPhone': contactPhone,
      };

      final res = await api.post('/api/v1/customer/feedbacks', body: payload);
      if (!mounted) return;

      if (res is Map<String, dynamic>) {
        setState(() {
          _myFeedbacks.insert(0, res);
        });
      } else {
        await _fetchMyFeedbacks();
      }

      if (!mounted) return;
      setState(() {
        _isSubmittingFeedback = false;
        _feedbackContentController.clear();
        _feedbackSelectedTags.clear();
        _feedbackImages.clear();
        _feedbackViewMode = 'HISTORY';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF10B981),
          content: Text('Gửi phản hồi thành công! Kỹ thuật LikeNew sẽ xử lý và liên hệ lại sớm nhất.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmittingFeedback = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFDC2626),
          content: Text('Không thể gửi phản hồi: $e'),
        ),
      );
    }
  }

  Widget _buildFeedbackHistoryList() {
    if (_myFeedbacks.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                color: Color(0xFFEFF6FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.messageSquare, size: 28, color: Color(0xFF2563EB)),
            ),
            const SizedBox(height: 14),
            const Text(
              'Chưa có phản hồi nào',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 6),
            const Text(
              'Các phản hồi, đánh giá và giải đáp của kỹ thuật viên sẽ được lưu trữ tại đây.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => setState(() => _feedbackViewMode = 'CREATE'),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Gửi phản hồi đầu tiên'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: _myFeedbacks.map((fb) => _buildFeedbackHistoryCard(fb)).toList(),
    );
  }

  Widget _buildFeedbackHistoryCard(Map<String, dynamic> fb) {
    final status = (fb['status'] ?? 'PENDING').toString();
    final isResolved = status == 'RESOLVED';
    final isInProgress = status == 'IN_PROGRESS';
    final reply = fb['reply']?.toString();
    final rawReplies = fb['replies'];
    final replies = rawReplies is List
        ? rawReplies.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
    final preferredChannel = fb['preferredChannel']?.toString() ?? 'IN_APP_CHAT';
    final rating = fb['rating'] as int? ?? 5;
    final tags = (fb['tags'] as List?)?.map((e) => e.toString()).toList() ?? [];

    Color statusBg = const Color(0xFFFEF3C7);
    Color statusColor = const Color(0xFFB45309);
    String statusText = 'Đã tiếp nhận';

    if (isResolved) {
      statusBg = const Color(0xFFDCFCE7);
      statusColor = const Color(0xFF15803D);
      statusText = 'Đã giải quyết';
    } else if (isInProgress) {
      statusBg = const Color(0xFFDBEAFE);
      statusColor = const Color(0xFF1D4ED8);
      statusText = 'Đang xử lý';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      fb['typeName'] ?? 'Phản hồi',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                    ),
                  ),
                  if (fb['isUrgent'] == true) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('KHẨN CẤP', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFFDC2626))),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _feedbackChannelLabel(preferredChannel),
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF1D4ED8)),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.receipt, size: 14, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Text(
                    fb['orderCode'] ?? '',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
              Text(
                fb['createdAt'] ?? '',
                style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            ],
          ),

          if (fb['type'] != 'SUGGESTION') ...[
            const SizedBox(height: 6),
            Row(
              children: List.generate(5, (index) {
                return Icon(
                  LucideIcons.star,
                  size: 16,
                  color: index < rating ? const Color(0xFFEAB308) : const Color(0xFFE2E8F0),
                );
              }),
            ),
          ],

          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: tags.map((t) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Text(t, style: const TextStyle(fontSize: 11, color: Color(0xFF1D4ED8), fontWeight: FontWeight.w500)),
              )).toList(),
            ),
          ],

          if ((fb['content'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              fb['content'] ?? '',
              style: const TextStyle(fontSize: 13, color: Color(0xFF334155), height: 1.4),
            ),
          ],

          const SizedBox(height: 12),
          if (replies.isNotEmpty) ...[
            ...replies.map((r) {
              final rChannels = (r['channels'] as List?)
                      ?.map((e) => e.toString())
                      .where((e) => e.isNotEmpty)
                      .toList() ??
                  const <String>[];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF93C5FD)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.messageSquareCheck, size: 14, color: Color(0xFF2563EB)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${r['senderName'] ?? 'CSKH LikeNew'} phản hồi:',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E40AF),
                            ),
                          ),
                        ),
                        if (r['createdAt'] != null)
                          Text(
                            r['createdAt'].toString(),
                            style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      r['message']?.toString() ?? '',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF1E293B), height: 1.35),
                    ),
                    if (rChannels.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: rChannels
                            .map(
                              (ch) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Qua ${_feedbackChannelLabel(ch)}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1D4ED8),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ] else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: reply != null ? const Color(0xFF93C5FD) : const Color(0xFFE2E8F0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        reply != null ? LucideIcons.messageSquareCheck : LucideIcons.clock,
                        size: 14,
                        color: reply != null ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        reply != null ? 'Bộ phận Kỹ thuật / CSKH LikeNew phản hồi:' : 'Đang chờ bộ phận kỹ thuật tiếp nhận...',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: reply != null ? const Color(0xFF1E40AF) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                  if (reply != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      reply,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF1E293B), height: 1.35),
                    ),
                    if (fb['replyAt'] != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        fb['replyAt'],
                        style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _openSupportChatPage,
              icon: const Icon(LucideIcons.messageCircle, size: 13, color: Color(0xFF2563EB)),
              label: const Text(
                'Chat trực tiếp với CSKH',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF2563EB)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 3. Warranty Body — Danh sách các máy của bạn còn bảo hành
  Widget _buildWarrantyBody({
    void Function(String orderId)? onOpenOrder,
    void Function(String? orderCode)? onReportWarrantyIssue,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary = isDark
        ? AppColors.textPrimaryDark
        : OrderManagerPalette.onSurfaceLight;
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final primaryAccent = isDark
        ? const Color(0xFF60A5FA)
        : OrderManagerPalette.primaryDark;

    final allActiveMachines = _resolvedActiveWarranties;
    final query = _warrantySearchQuery.trim().toLowerCase();
    final filteredMachines = query.isEmpty
        ? allActiveMachines
        : allActiveMachines.where((item) {
            final name = (item['deviceName'] ?? '').toString().toLowerCase();
            final type = (item['deviceType'] ?? '').toString().toLowerCase();
            final serial =
                (item['serialNumber'] ?? '').toString().toLowerCase();
            final orderCode =
                (item['orderCode'] ?? '').toString().toLowerCase();
            final warrantyCode =
                (item['warrantyCode'] ?? '').toString().toLowerCase();
            return name.contains(query) ||
                type.contains(query) ||
                serial.contains(query) ||
                orderCode.contains(query) ||
                warrantyCode.contains(query);
          }).toList();

    final expiringSoonCount = allActiveMachines.where((item) {
      final rawDays = item['daysRemaining'];
      final days = rawDays is num ? rawDays.toInt() : int.tryParse('$rawDays');
      return days != null && days >= 0 && days <= 30;
    }).length;

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          _fetchActiveWarranties(),
          _fetchOrders(),
        ]);
      },
      color: OrderManagerPalette.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // Summary Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF132668), Color(0xFF1769E0)],
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF132668).withValues(alpha: 0.16),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        LucideIcons.shieldCheck,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Máy của bạn còn bảo hành',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Theo dõi thời hạn bảo hành điện tử theo từng thiết bị.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.86),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${allActiveMachines.length} máy còn bảo hành',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (expiringSoonCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$expiringSoonCount máy sắp hết hạn (≤30 ngày)',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (allActiveMachines.isNotEmpty) ...[
            TextField(
              onChanged: (val) => setState(() => _warrantySearchQuery = val),
              decoration: InputDecoration(
                hintText: 'Tìm theo tên máy, số Serial, mã đơn...',
                hintStyle: TextStyle(fontSize: 13, color: textSecondary),
                prefixIcon:
                    Icon(LucideIcons.search, size: 17, color: textSecondary),
                filled: true,
                fillColor: cardBg,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: primaryAccent, width: 1.4),
                ),
              ),
              style: TextStyle(fontSize: 13.5, color: textPrimary),
            ),
            const SizedBox(height: 14),
          ],

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Danh sách thiết bị (${filteredMachines.length})',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: primaryAccent,
                ),
                onPressed: () {
                  if (onReportWarrantyIssue != null) {
                    onReportWarrantyIssue(null);
                  } else {
                    setState(() {
                      _feedbackType = 'WARRANTY_ISSUE';
                      _feedbackViewMode = 'CREATE';
                    });
                    _openFeedbackPage();
                  }
                },
                icon: const Icon(LucideIcons.alertTriangle, size: 14),
                label: const Text(
                  'Báo sự cố',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (_isLoadingWarranties && allActiveMachines.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: const Center(
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            )
          else if (filteredMachines.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: isDark
                          ? OrderManagerPalette.primary.withValues(alpha: 0.16)
                          : OrderManagerPalette.primaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.shieldCheck,
                      size: 28,
                      color: primaryAccent,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    allActiveMachines.isEmpty
                        ? 'Bạn chưa có máy nào còn thời hạn bảo hành'
                        : 'Không tìm thấy máy phù hợp với từ khóa',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    allActiveMachines.isEmpty
                        ? 'Các thiết bị sửa chữa hoàn tất còn hạn bảo hành sẽ tự động hiển thị tại đây.'
                        : 'Vui lòng thử tìm bằng tên máy, số Serial hoặc mã đơn khác.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )
          else
            ...filteredMachines.map(
              (item) => _buildWarrantyOrderCard(
                item,
                onOpenOrder: onOpenOrder,
                onReportWarrantyIssue: onReportWarrantyIssue,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWarrantyOrderCard(
    Map<String, dynamic> item, {
    void Function(String orderId)? onOpenOrder,
    void Function(String? orderCode)? onReportWarrantyIssue,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? AppColors.textPrimaryDark
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : const Color(0xFF64748B);
    final metaBg = isDark ? const Color(0xFF162235) : const Color(0xFFF8FAFC);

    final orderId = (item['orderId'] ?? item['id'] ?? '').toString();
    final orderCode = (item['orderCode'] ?? '').toString();
    final warrantyCode = (item['warrantyCode'] ?? '').toString().trim();
    final deviceName = (item['deviceName'] ?? '').toString().trim().isNotEmpty
        ? (item['deviceName'] ?? '').toString().trim()
        : _resolveOrderTitle(item);
    final deviceType = (item['deviceType'] ?? '').toString().trim();
    final serialNumber = (item['serialNumber'] ?? '').toString().trim();
    final packageLabel = (item['warrantyPackageLabel'] ?? '').toString().trim();

    final rawDays = item['daysRemaining'];
    final daysRemaining =
        rawDays is num ? rawDays.toInt() : int.tryParse('$rawDays');
    final isExpiringSoon = daysRemaining != null && daysRemaining <= 30;

    final startRaw = (item['warrantyStartDate'] ??
            item['deliveredAt'] ??
            item['completedAt'] ??
            item['receivedAt'] ??
            '')
        .toString();
    final expiryRaw = (item['warrantyExpiry'] ?? '').toString();
    final startDateText =
        startRaw.isNotEmpty ? _formatVietnameseDate(startRaw) : '—';
    final expiryDateText =
        expiryRaw.isNotEmpty ? _formatVietnameseDate(expiryRaw) : 'Theo phiếu BH';

    final badgeBg = isExpiringSoon
        ? (isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7))
        : (isDark ? const Color(0xFF052E16) : const Color(0xFFDCFCE7));
    final badgeFg = isExpiringSoon
        ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309))
        : (isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D));
    final badgeText = daysRemaining == null
        ? 'Còn bảo hành'
        : (daysRemaining == 0
            ? 'Hết hạn hôm nay'
            : (isExpiringSoon
                ? 'Sắp hết hạn • Còn $daysRemaining ngày'
                : 'Còn $daysRemaining ngày'));

    return Container(
      key: ValueKey(
        'warranty_device_card_${item['deviceId'] ?? orderCode}',
      ),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E3A5F)
                      : const Color(0xFFE8EFF8),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.shieldCheck,
                  size: 18,
                  color: isDark ? const Color(0xFF60A5FA) : AppColors.brandBlue,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deviceName,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: badgeFg,
                            ),
                          ),
                        ),
                        if (deviceType.isNotEmpty)
                          Text(
                            deviceType,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textSecondary,
                            ),
                          ),
                        if (deviceType.isNotEmpty && serialNumber.isNotEmpty)
                          Text(
                            '•',
                            style: TextStyle(fontSize: 12, color: textSecondary),
                          ),
                        if (serialNumber.isNotEmpty)
                          Text(
                            'S/N: $serialNumber',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: textSecondary,
                              fontFamily: 'monospace',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: metaBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor.withValues(alpha: 0.65)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mã bảo hành',
                            style: TextStyle(fontSize: 10.5, color: textSecondary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            warrantyCode.isNotEmpty ? warrantyCode : orderCode,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gói bảo hành',
                            style: TextStyle(fontSize: 10.5, color: textSecondary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            packageLabel.isNotEmpty
                                ? packageLabel
                                : 'Tiêu chuẩn',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ngày bắt đầu',
                            style: TextStyle(fontSize: 10.5, color: textSecondary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            startDateText,
                            style: TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hạn bảo hành',
                            style: TextStyle(fontSize: 10.5, color: textSecondary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            expiryDateText,
                            style: TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                              color: isExpiringSoon ? badgeFg : textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                if (orderId.isNotEmpty)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      foregroundColor: isDark
                          ? const Color(0xFF60A5FA)
                          : AppColors.brandBlue,
                    ),
                    onPressed: () {
                      if (onOpenOrder != null) {
                        onOpenOrder(orderId);
                      } else {
                        _openOrderDetail(orderId);
                      }
                    },
                    icon: const Icon(LucideIcons.fileText, size: 13.5),
                    label: const Text(
                      'Xem đơn hàng',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    foregroundColor: const Color(0xFFEF4444),
                  ),
                  onPressed: () {
                    if (onReportWarrantyIssue != null) {
                      onReportWarrantyIssue(
                          orderCode.isNotEmpty ? orderCode : null);
                    } else {
                      setState(() {
                        if (orderCode.isNotEmpty) {
                          _feedbackSelectedOrderCode = orderCode;
                        }
                        _feedbackType = 'WARRANTY_ISSUE';
                        _feedbackViewMode = 'CREATE';
                      });
                      _openFeedbackPage();
                    }
                  },
                  icon: const Icon(LucideIcons.alertTriangle, size: 13.5),
                  label: const Text(
                    'Báo sự cố bảo hành',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 4. Support Body
  Widget _buildSupportBody() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary = isDark
        ? AppColors.textPrimaryDark
        : OrderManagerPalette.onSurfaceLight;
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final primaryAccent = isDark
        ? const Color(0xFF60A5FA)
        : OrderManagerPalette.primaryDark;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      children: [
        // Stitch Support Hero Emblem
        Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: isDark
                    ? OrderManagerPalette.primary.withValues(alpha: 0.16)
                    : OrderManagerPalette.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.headset,
                color: primaryAccent,
                size: 36,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Hỗ trợ Kỹ thuật & Tiếp nhận',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Đội ngũ kỹ sư LikeNew sẵn sàng hỗ trợ xử lý sự cố thiết bị 24/7.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isDark
                          ? OrderManagerPalette.primary.withValues(alpha: 0.16)
                          : OrderManagerPalette.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      LucideIcons.phone,
                      size: 20,
                      color: primaryAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _hotlineLabel,
                          style: TextStyle(
                            fontSize: 12,
                            color: textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _hotlineNumber,
                          style: AppTypography.metric(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: primaryAccent,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: OrderManagerPalette.primaryDark,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () => _makePhoneCall(_hotlineNumber),
                    icon: const Icon(LucideIcons.phoneCall, size: 15),
                    label: const Text(
                      'Gọi ngay',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              Divider(height: 24, color: borderColor),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      LucideIcons.clock,
                      size: 15,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Giờ làm việc xưởng: ',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          TextSpan(
                            text: '08:00 - 18:00 (Thứ 2 - Thứ 7)',
                            style: AppTypography.metric(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primaryAccent,
                    side: BorderSide(
                      color: primaryAccent.withValues(alpha: 0.45),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: _showSupportInfoSheet,
                  icon: const Icon(LucideIcons.circleHelp, size: 15),
                  label: const Text(
                    'Xem danh sách kênh liên hệ chi tiết',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8EFF8),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.mapPin, size: 16, color: AppColors.brandBlue),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Địa chỉ trung tâm kỹ thuật LikeNew',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: const Text(
                      'Cơ sở TP.HCM',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF059669)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _workshopAddress,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B), height: 1.4),
              ),
              const SizedBox(height: 8),
              const Text(
                '• Tiếp nhận máy trực tiếp tại xưởng hoặc qua các dịch vụ chuyển phát nhanh (Viettel Post, GHTK, xe khách liên tỉnh).',
                style: TextStyle(fontSize: 11, color: Color(0xFF64748B), fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildWorkshopMapCard(),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildWorkshopMapCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Icon(LucideIcons.map, size: 16, color: Color(0xFF2563EB)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Bản đồ vị trí xưởng',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                ),
                InkWell(
                  key: const ValueKey('btn-workshop-map-fullscreen'),
                  onTap: () => showWorkshopMapFullscreen(
                    context,
                    latitude: _workshopLat,
                    longitude: _workshopLng,
                    workshopTitle: 'Xưởng Inverter LikeNew',
                    workshopAddress: _workshopAddress,
                    onOpenDirections: () => _openGoogleMaps(directions: true),
                    onOpenExternalMap: () => _openGoogleMaps(directions: false),
                  ),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Mở toàn màn hình', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF2563EB))),
                        SizedBox(width: 4),
                        Icon(LucideIcons.maximize2, size: 12, color: Color(0xFF2563EB)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Interactive OpenStreetMap preview (pan/drag/zoom directly in place)
          SizedBox(
            height: 240,
            width: double.infinity,
            child: WorkshopMapView(
              latitude: _workshopLat,
              longitude: _workshopLng,
              workshopTitle: 'Xưởng Inverter LikeNew',
              workshopAddress: _workshopAddress,
            ),
          ),

          // Details & Actions row
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '243 QL1A',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Khu phố 4, P. Tam Bình (giáp An Phú Đông), TP. Hồ Chí Minh',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Circular Directions button
                    Material(
                      color: const Color(0xFF2563EB),
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: () => _openGoogleMaps(directions: true),
                        customBorder: const CircleBorder(),
                        child: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(LucideIcons.navigation, color: Colors.white, size: 20),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Circular Copy button
                    Material(
                      color: const Color(0xFFF1F5F9),
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: _copyWorkshopAddress,
                        customBorder: const CircleBorder(),
                        child: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(LucideIcons.copy, color: Color(0xFF475569), size: 20),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Action Buttons Row
                Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1D4ED8),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => _openGoogleMaps(directions: true),
                        icon: const Icon(LucideIcons.navigation, size: 16),
                        label: const Text(
                          'Chỉ đường',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 5,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF334155),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _openStreetView,
                        icon: const Icon(LucideIcons.camera, size: 16),
                        label: const Text(
                          'Xem phố',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

}

// Order Detail Bottom Sheet - Redesigned per Stitch Screen 2
class _OrderDetailSheet extends StatefulWidget {
  const _OrderDetailSheet({
    required this.orderId,
    required this.hotlineNumber,
    required this.onMakeCall,
    this.imagePicker,
    this.onConfirmationUpdated,
    this.matchedQuotation,
    this.onOpenQuotation,
    this.existingRating,
    this.onRateOrder,
  });

  final String orderId;
  final String hotlineNumber;
  final Future<void> Function(String) onMakeCall;
  final ImagePicker? imagePicker;
  final Future<void> Function()? onConfirmationUpdated;
  final RepairQuotationModel? matchedQuotation;
  final void Function(RepairQuotationModel)? onOpenQuotation;
  final Map<String, dynamic>? existingRating;
  final Future<Map<String, dynamic>?> Function(
    String orderCode,
    String deviceModel,
    Map<String, dynamic>? currentRating,
  )? onRateOrder;

  @override
  State<_OrderDetailSheet> createState() => _OrderDetailSheetState();
}

class _OrderDetailSheetState extends State<_OrderDetailSheet> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _detail;
  late Map<String, dynamic>? _orderRating = widget.existingRating;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    final api = context.read<AuthProvider>().api;
    try {
      final res = await api.get('/api/v1/customer/orders/${widget.orderId}');
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        setState(() {
          _detail = res;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải chi tiết đơn hàng';
        _loading = false;
      });
    }
  }

  int _getStepIndex(String status) {
    switch (status) {
      case 'PENDING':
        return 0;
      case 'WAITING_FOR_CHECK':
      case 'CHECKING':
      case 'CHECKED':
        return 1;
      case 'IN_PROGRESS':
        return 2;
      case 'COMPLETED':
        return 3;
      case 'DELIVERED':
        return 4;
      default:
        return 1;
    }
  }

  void _showFullImage(String imageUrl) {
    final api = context.read<AuthProvider>().api;
    final resolvedUrl = api.resolveUrl(imageUrl);
    final headers = api.mediaHeadersFor(resolvedUrl);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              child: Image.network(
                resolvedUrl,
                headers: headers.isNotEmpty ? headers : null,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Text('Không thể tải hình ảnh', style: TextStyle(color: Colors.white)),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(LucideIcons.x, color: Colors.white, size: 28),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép: $text'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openOrderConfirmationSheet() async {
    if (widget.matchedQuotation != null && widget.onOpenQuotation != null) {
      widget.onOpenQuotation!(widget.matchedQuotation!);
      return;
    }
    final detail = _detail;
    if (detail == null) return;
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OrderConfirmationSheet(
        orderId: widget.orderId,
        orderDetail: detail,
        hotlineNumber: widget.hotlineNumber,
        onMakeCall: widget.onMakeCall,
        imagePicker: widget.imagePicker,
      ),
    );
    if (updated == true && mounted) {
      await _loadDetail();
      await widget.onConfirmationUpdated?.call();
    }
  }

  String _getStaffInitials(String name) {
    if (name.trim().isEmpty) return 'KT';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.92;
    final status = (_detail?['status'] ?? 'PENDING').toString();
    final friendlyStatus = _CustomerPortalMobilePageState._translateStatusToVietnamese(
      status,
      (_detail?['statusLabel'] ?? _detail?['friendlyStatus'])?.toString(),
    );
    final orderCode = _detail?['orderCode']?.toString() ?? '';
    final orderTitle = _detail != null
        ? _CustomerPortalMobilePageState._resolveOrderTitle(_detail!)
        : '';
    final orderDescription = (_detail?['description'] ?? '').toString().trim();
    final receivedAtRaw = (_detail?['receivedAt'] ?? _detail?['receivedDate'])?.toString();
    final receivedDate = _CustomerPortalMobilePageState._formatVietnameseDate(
      receivedAtRaw,
      includeTime: true,
    );
    final estimatedDate = _CustomerPortalMobilePageState._formatVietnameseDate(
      (_detail?['estimatedDone'] ?? _detail?['expectedDeliveryDate'])?.toString(),
    );
    final completedAtRaw = _detail?['completedAt']?.toString();
    final completedDate = _CustomerPortalMobilePageState._formatVietnameseDate(
      completedAtRaw,
      includeTime: true,
    );
    final deliveredAtRaw = _detail?['deliveredAt']?.toString();
    final deliveredDate = _CustomerPortalMobilePageState._formatVietnameseDate(
      deliveredAtRaw,
      includeTime: true,
    );
    final underWarranty = _detail?['underWarranty'] == true;
    final assignedTechName = (_detail?['assignedTechnicianName'] ?? '').toString().trim();
    final assignedTechCode = (_detail?['assignedTechnicianCode'] ?? '').toString().trim();
    final receivedByName = (_detail?['receivedByName'] ?? '').toString().trim();
    final devices = (_detail?['devices'] as List?) ?? [];
    final updates = (_detail?['updates'] as List?) ?? [];
    final media = (_detail?['media'] as List?) ?? [];

    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle pill
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFCBD5E1),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Modal Header (Stitch Design)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFDBEAFE)),
                  ),
                  child: const Icon(LucideIcons.fileSpreadsheet, size: 20, color: Color(0xFF2563EB)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              orderCode,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                                fontFamily: 'monospace',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _CustomerPortalMobilePageState._getStatusBgColor(status),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _CustomerPortalMobilePageState._getStatusBorderColor(status),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _CustomerPortalMobilePageState._getStatusIcon(status),
                                    size: 11,
                                    color: _CustomerPortalMobilePageState._getStatusColor(status),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      friendlyStatus,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: _CustomerPortalMobilePageState._getStatusColor(status),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (orderTitle.isNotEmpty)
                        Text(
                          orderTitle,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 20, color: Color(0xFF64748B)),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Scrollable Body
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
                : _error != null
                    ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                    : ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          // 1. 5-Stage Stepper Card
                          _buildStepperCard(
                            status,
                            receivedDate: receivedDate,
                            completedDate: completedDate,
                            deliveredDate: deliveredDate,
                          ),
                          const SizedBox(height: 16),

                          // Order Metadata Summary Card from Database
                          if (receivedDate.isNotEmpty ||
                              estimatedDate.isNotEmpty ||
                              completedDate.isNotEmpty ||
                              deliveredDate.isNotEmpty ||
                              orderDescription.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Expanded(
                                        child: Row(
                                          children: [
                                            Icon(LucideIcons.clipboardList, size: 15, color: Color(0xFF2563EB)),
                                            SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                'Thông tin tiếp nhận',
                                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: underWarranty ? const Color(0xFFECFDF5) : const Color(0xFFF1F5F9),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          underWarranty ? 'Trong bảo hành' : 'Dịch vụ sửa chữa',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: underWarranty ? const Color(0xFF059669) : const Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  if (receivedDate.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        'Ngày tiếp nhận: $receivedDate',
                                        style: const TextStyle(fontSize: 12, color: Color(0xFF334155)),
                                      ),
                                    ),
                                  if (estimatedDate.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        'Dự kiến hoàn thành: $estimatedDate',
                                        style: const TextStyle(fontSize: 12, color: Color(0xFF334155)),
                                      ),
                                    ),
                                  if (completedDate.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        'Ngày hoàn thành: $completedDate',
                                        style: const TextStyle(fontSize: 12, color: Color(0xFF059669), fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  if (deliveredDate.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        'Ngày bàn giao: $deliveredDate',
                                        style: const TextStyle(fontSize: 12, color: Color(0xFF0D9488), fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  if (orderDescription.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        'Ghi chú tình trạng: $orderDescription',
                                        style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.35),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],

                          // 2. Equipment Section
                          Row(
                            children: [
                              const Icon(LucideIcons.cpu, size: 16, color: Color(0xFF2563EB)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Thiết bị (${devices.length})',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ...devices.map((dev) {
                            final rawSerial = (dev['serialNumber'] ?? '').toString().trim();
                            final serial = rawSerial.isNotEmpty ? rawSerial : 'Chưa cập nhật';
                            final devName = (dev['deviceName'] ?? dev['modelName'] ?? '').toString().trim();
                            final devType = (dev['deviceType'] ?? dev['model'] ?? '').toString().trim();
                            final String devDisplayName;
                            if (devName.isNotEmpty) {
                              devDisplayName = (devType.isNotEmpty && !devName.toLowerCase().contains(devType.toLowerCase()))
                                  ? '$devName ($devType)'
                                  : devName;
                            } else if (devType.isNotEmpty) {
                              devDisplayName = devType;
                            } else {
                              devDisplayName = orderTitle.isNotEmpty ? orderTitle : 'Thiết bị sửa chữa';
                            }
                            final devStatus = (dev['status'] ?? status).toString();
                            final devStatusLabel = _CustomerPortalMobilePageState._translateStatusToVietnamese(
                              devStatus,
                              (dev['statusLabel'] ?? dev['friendlyStatus'])?.toString(),
                            );
                            final devIssue = (dev['description'] ?? dev['issueDescription'] ?? dev['symptom'] ?? '').toString().trim();
                            final devWarranty = dev['underWarranty'] == true;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: const Color(0xFFE0E7FF)),
                                    ),
                                    child: const Icon(LucideIcons.memoryStick, color: Color(0xFF4F46E5), size: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                devDisplayName,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFEFF6FF),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  devStatusLabel,
                                                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8)),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            const Text('Số sê-ri: ', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                            Flexible(
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFF1F5F9),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  serial,
                                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'monospace', color: Color(0xFF1E293B)),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                            if (rawSerial.isNotEmpty) ...[
                                              const SizedBox(width: 6),
                                              InkWell(
                                                onTap: () => _copyToClipboard(rawSerial),
                                                child: const Padding(
                                                  padding: EdgeInsets.all(2),
                                                  child: Icon(LucideIcons.copy, size: 13, color: Color(0xFF2563EB)),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (devIssue.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            'Tình trạng: $devIssue',
                                            style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                                          ),
                                        ],
                                        if (devWarranty) ...[
                                          const SizedBox(height: 4),
                                          const Text(
                                            'Bảo hành: Thiết bị trong thời hạn bảo hành',
                                            style: TextStyle(fontSize: 11, color: Color(0xFF059669), fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          const SizedBox(height: 18),

                          // 3. Technical Log Section (Nhật ký kỹ thuật & Thao tác)
                          const Row(
                            children: [
                              Icon(LucideIcons.fileCheck2, size: 16, color: Color(0xFF059669)),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Nhật ký kỹ thuật & Thao tác',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.02),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Builder(
                                  builder: (context) {
                                    // Construct connected vertical timeline events from actual database records
                                    final List<Map<String, dynamic>> timelineEvents = [];
                                    DateTime? parseIso(String? raw) {
                                      if (raw == null || raw.trim().isEmpty) return null;
                                      return DateTime.tryParse(raw.trim())?.toLocal();
                                    }

                                    // Event 1: Tiếp nhận đơn tại xưởng
                                    if (receivedDate.isNotEmpty) {
                                      timelineEvents.add({
                                        'title': 'Tiếp nhận thiết bị tại xưởng',
                                        'date': receivedDate,
                                        'sortTime': parseIso(receivedAtRaw),
                                        'phase': 0,
                                        'message': orderDescription.isNotEmpty
                                            ? orderDescription
                                            : 'Tiếp nhận thiết bị, kiểm tra sơ bộ ngoại quan và lập phiếu kỹ thuật.',
                                        'actor': receivedByName.isNotEmpty
                                            ? 'Người tiếp nhận: $receivedByName'
                                            : (assignedTechName.isNotEmpty
                                                ? 'Tiếp nhận: $assignedTechName'
                                                : 'Chi nhánh Kỹ thuật Inverter Like-New'),
                                        'icon': LucideIcons.packageCheck,
                                        'color': const Color(0xFF2563EB),
                                      });
                                    }

                                    // Event 2..N: Updates from technical logs
                                    for (final up in updates) {
                                      final upTitle = (up['workflowStepName'] ?? up['title'] ?? '').toString().trim();
                                      final upRawDate = (up['publishedAt'] ?? up['createdAt'])?.toString();
                                      final upDate = _CustomerPortalMobilePageState._formatVietnameseDate(
                                        upRawDate,
                                        includeTime: true,
                                      );
                                      final upMessage = (up['message'] ?? up['content'] ?? '').toString().trim();
                                      final upActor = (up['author'] ?? up['authorName'] ?? up['staffName'])?.toString().trim();
                                      final upMedia = (up['media'] is List) ? (up['media'] as List) : const [];
                                      Color evDotColor = const Color(0xFF10B981);
                                      final rawHex = (up['workflowStepColor'] ?? '').toString().trim().replaceFirst('#', '');
                                      if (rawHex.length == 6) {
                                        final parsed = int.tryParse('FF$rawHex', radix: 16);
                                        if (parsed != null) evDotColor = Color(parsed);
                                      }
                                      timelineEvents.add({
                                        'title': upTitle.isNotEmpty ? upTitle : 'Ghi nhận tiến độ kỹ thuật',
                                        'date': upDate,
                                        'sortTime': parseIso(upRawDate),
                                        'phase': 1,
                                        'message': upMessage,
                                        'actor': (upActor != null && upActor.isNotEmpty)
                                            ? 'KTV: $upActor'
                                            : (assignedTechName.isNotEmpty
                                                ? 'KTV: $assignedTechName'
                                                : 'Bộ phận Kỹ thuật & Đo kiểm'),
                                        'icon': LucideIcons.wrench,
                                        'color': evDotColor,
                                        'media': upMedia,
                                      });
                                    }

                                    // Milestone: Chạy thử tải & Nghiệm thu
                                    if ((status == 'COMPLETED' || status == 'DELIVERED') && completedDate.isNotEmpty) {
                                      final hasCompleted = updates.any((u) {
                                        final t = (u['title'] ?? '').toString().toLowerCase();
                                        return t.contains('hoàn thành') || t.contains('tải') || t.contains('nghiệm thu');
                                      });
                                      if (!hasCompleted) {
                                        timelineEvents.add({
                                          'title': 'Chạy thử tải 100% & Nghiệm thu xuất xưởng',
                                          'date': completedDate,
                                          'sortTime': parseIso(completedAtRaw),
                                          'phase': 2,
                                          'message': 'Đo xung PWM, kiểm tra dòng kích IGBT và thử tải công suất thực tế ổn định.',
                                          'actor': assignedTechName.isNotEmpty
                                              ? 'KTV nghiệm thu: $assignedTechName'
                                              : 'Phòng Đo kiểm & Nghiệm thu',
                                          'icon': LucideIcons.checkCircle2,
                                          'color': const Color(0xFF059669),
                                        });
                                      }
                                    }

                                    // Milestone: Bàn giao khách hàng
                                    if (status == 'DELIVERED' && deliveredDate.isNotEmpty) {
                                      final hasDelivered = updates.any((u) {
                                        final t = (u['title'] ?? '').toString().toLowerCase();
                                        return t.contains('bàn giao');
                                      });
                                      if (!hasDelivered) {
                                        timelineEvents.add({
                                          'title': 'Đã bàn giao cho khách hàng',
                                          'date': deliveredDate,
                                          'sortTime': parseIso(deliveredAtRaw),
                                          'phase': 3,
                                          'message': 'Thiết bị đã được bàn giao hoàn tất cho khách hàng kèm tem bảo hành kỹ thuật.',
                                          'actor': receivedByName.isNotEmpty
                                              ? 'Bàn giao: $receivedByName'
                                              : (assignedTechName.isNotEmpty
                                                  ? 'Bàn giao: $assignedTechName'
                                                  : 'Bộ phận Giao nhận & Khách hàng'),
                                          'icon': LucideIcons.badgeCheck,
                                          'color': const Color(0xFF0D9488),
                                        });
                                      }
                                    }

                                    // Sắp xếp toàn bộ mốc nhật ký theo đúng thứ tự thời gian (từ cũ -> mới)
                                    timelineEvents.sort((a, b) {
                                      final ta = a['sortTime'] as DateTime?;
                                      final tb = b['sortTime'] as DateTime?;
                                      if (ta != null && tb != null) {
                                        final cmp = ta.compareTo(tb);
                                        if (cmp != 0) return cmp;
                                      } else if (ta != null) {
                                        return -1;
                                      } else if (tb != null) {
                                        return 1;
                                      }
                                      return (a['phase'] as int).compareTo(b['phase'] as int);
                                    });

                                    if (timelineEvents.isEmpty) {
                                      return const Text(
                                        'Kỹ thuật viên đang kiểm tra và sẽ sớm cập nhật kết quả.',
                                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontStyle: FontStyle.italic),
                                      );
                                    }

                                    return Column(
                                      children: List.generate(timelineEvents.length, (idx) {
                                        final ev = timelineEvents[idx];
                                        final isLast = idx == timelineEvents.length - 1;
                                        final evTitle = ev['title'] as String;
                                        final evDate = ev['date'] as String;
                                        final evMessage = ev['message'] as String;
                                        final evActor = ev['actor'] as String;
                                        final evIcon = ev['icon'] as IconData;
                                        final evColor = ev['color'] as Color;
                                        final evMedia = (ev['media'] is List) ? (ev['media'] as List) : const [];

                                        return IntrinsicHeight(
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              // Connected Timeline Rail
                                              SizedBox(
                                                width: 24,
                                                child: Column(
                                                  children: [
                                                    Container(
                                                      width: 20,
                                                      height: 20,
                                                      decoration: BoxDecoration(
                                                        color: evColor.withValues(alpha: 0.12),
                                                        shape: BoxShape.circle,
                                                        border: Border.all(color: evColor, width: 2),
                                                      ),
                                                      child: Center(
                                                        child: Icon(evIcon, size: 10, color: evColor),
                                                      ),
                                                    ),
                                                    if (!isLast)
                                                      Expanded(
                                                        child: Container(
                                                          width: 2,
                                                          color: const Color(0xFFE2E8F0),
                                                          margin: const EdgeInsets.symmetric(vertical: 3),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 10),

                                              // Event Details
                                              Expanded(
                                                child: Padding(
                                                  padding: EdgeInsets.only(bottom: isLast ? 4 : 16),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Row(
                                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                        children: [
                                                          Expanded(
                                                            child: Text(
                                                              evTitle,
                                                              style: const TextStyle(
                                                                fontSize: 12.5,
                                                                fontWeight: FontWeight.bold,
                                                                color: Color(0xFF1E293B),
                                                              ),
                                                              maxLines: 1,
                                                              overflow: TextOverflow.ellipsis,
                                                            ),
                                                          ),
                                                          if (evDate.isNotEmpty) ...[
                                                            const SizedBox(width: 8),
                                                            Text(
                                                              evDate,
                                                              style: const TextStyle(
                                                                fontSize: 10.5,
                                                                color: Color(0xFF94A3B8),
                                                                fontWeight: FontWeight.w500,
                                                              ),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                      if (evMessage.isNotEmpty) ...[
                                                        const SizedBox(height: 3),
                                                        Text(
                                                          evMessage,
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            color: Color(0xFF475569),
                                                            height: 1.35,
                                                          ),
                                                        ),
                                                      ],
                                                      if (evMedia.isNotEmpty) ...[
                                                        const SizedBox(height: 8),
                                                        SizedBox(
                                                          height: 70,
                                                          child: ListView.separated(
                                                            scrollDirection: Axis.horizontal,
                                                            itemCount: evMedia.length,
                                                            separatorBuilder: (_, _) => const SizedBox(width: 8),
                                                            itemBuilder: (context, mIdx) {
                                                              final item = evMedia[mIdx];
                                                              final rawUrl = (item is Map
                                                                      ? (item['fileUrl'] ?? item['mediaUrl'] ?? item['imageUrl'] ?? '')
                                                                      : '')
                                                                  .toString();
                                                              if (rawUrl.isEmpty) return const SizedBox.shrink();
                                                              final mediaType = (item is Map ? (item['mediaType'] ?? '') : '').toString().toUpperCase();
                                                              final itemCaption = (item is Map ? (item['caption'] ?? '') : '').toString().trim();
                                                              final isVideo = mediaType == 'VIDEO' ||
                                                                  mediaType.startsWith('VIDEO/') ||
                                                                  RegExp(r'\.(mp4|mov|m4v|webm|avi|mkv|3gp)$', caseSensitive: false)
                                                                      .hasMatch(rawUrl.split('?').first);
                                                              final api = context.read<AuthProvider>().api;
                                                              final resolvedUrl = api.resolveUrl(rawUrl);
                                                              final headers = api.mediaHeadersFor(resolvedUrl);
                                                              return GestureDetector(
                                                                onTap: () {
                                                                  if (isVideo) {
                                                                    showDialog<void>(
                                                                      context: context,
                                                                      builder: (_) => VideoPlayerDialog(
                                                                        videoUrl: resolvedUrl,
                                                                        title: itemCaption.isNotEmpty ? itemCaption : 'Video trạng thái',
                                                                      ),
                                                                    );
                                                                  } else {
                                                                    _showFullImage(rawUrl);
                                                                  }
                                                                },
                                                                child: ClipRRect(
                                                                  borderRadius: BorderRadius.circular(8),
                                                                  child: isVideo
                                                                      ? Container(
                                                                          width: 70,
                                                                          height: 70,
                                                                          color: const Color(0xFF0F172A),
                                                                          child: const Column(
                                                                            mainAxisAlignment: MainAxisAlignment.center,
                                                                            children: [
                                                                              Icon(Icons.play_circle_fill_rounded, size: 26, color: Colors.white),
                                                                              SizedBox(height: 2),
                                                                              Text(
                                                                                'VIDEO',
                                                                                style: TextStyle(
                                                                                  fontSize: 9,
                                                                                  fontWeight: FontWeight.w700,
                                                                                  color: Colors.white70,
                                                                                ),
                                                                              ),
                                                                            ],
                                                                          ),
                                                                        )
                                                                      : Image.network(
                                                                          resolvedUrl,
                                                                          headers: headers.isNotEmpty ? headers : null,
                                                                          width: 70,
                                                                          height: 70,
                                                                          fit: BoxFit.cover,
                                                                          errorBuilder: (_, _, _) => Container(
                                                                            width: 70,
                                                                            height: 70,
                                                                            color: const Color(0xFFF1F5F9),
                                                                            child: const Icon(LucideIcons.image, size: 20, color: Color(0xFF94A3B8)),
                                                                          ),
                                                                        ),
                                                                ),
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                      ],
                                                      if (evActor.isNotEmpty) ...[
                                                        const SizedBox(height: 4),
                                                        Row(
                                                          children: [
                                                            const Icon(LucideIcons.userCheck, size: 11, color: Color(0xFF64748B)),
                                                            const SizedBox(width: 4),
                                                            Flexible(
                                                              child: Text(
                                                                evActor,
                                                                style: const TextStyle(
                                                                  fontSize: 10.5,
                                                                  color: Color(0xFF64748B),
                                                                  fontWeight: FontWeight.w600,
                                                                ),
                                                                maxLines: 1,
                                                                overflow: TextOverflow.ellipsis,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    );
                                  },
                                ),

                                // Real Technician / Receiver Profile Box from Database (only if assigned/recorded)
                                if (assignedTechName.isNotEmpty || receivedByName.isNotEmpty) ...[
                                  const Divider(height: 20, color: Color(0xFFF1F5F9)),
                                  Row(
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF1F5F9),
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                        ),
                                        child: Center(
                                          child: Text(
                                            _getStaffInitials(assignedTechName.isNotEmpty ? assignedTechName : receivedByName),
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF334155)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              assignedTechName.isNotEmpty
                                                  ? 'Kỹ thuật viên: $assignedTechName'
                                                  : 'Người tiếp nhận: $receivedByName',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            if (assignedTechCode.isNotEmpty)
                                              Text(
                                                'Mã nhân sự: $assignedTechCode',
                                                style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              )
                                            else if (assignedTechName.isNotEmpty && receivedByName.isNotEmpty)
                                              Text(
                                                'Tiếp nhận bởi: $receivedByName',
                                                style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          // 4. Evidence Media Photos (Hình ảnh kiểm tra & Đo đạc)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    const Icon(LucideIcons.camera, size: 16, color: Color(0xFF0284C7)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Hình ảnh kiểm tra & Đo đạc (${media.length})',
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (media.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                const Text('Xem tất cả', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (media.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE2E8F0).withValues(alpha: 0.6),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      LucideIcons.camera,
                                      size: 22,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'Kỹ thuật viên sẽ cập nhật ảnh sau khi đo kiểm',
                                    style: TextStyle(
                                      color: Color(0xFF334155),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Hình ảnh bo mạch, xung kích IGBT và tem kiểm định tải sẽ xuất hiện tại đây khi nghiệm thu.',
                                    style: TextStyle(
                                      color: Color(0xFF94A3B8),
                                      fontSize: 11,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          else
                            SizedBox(
                              height: 120,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: media.map((med) {
                                  final rawUrl = med['mediaUrl']?.toString() ?? med['fileUrl']?.toString() ?? '';
                                  final caption = (med['caption'] ?? '').toString().trim();
                                  final mediaType = (med['mediaType'] ?? '').toString().toUpperCase();
                                  final isVideo = mediaType == 'VIDEO' ||
                                      mediaType.startsWith('VIDEO/') ||
                                      RegExp(r'\.(mp4|mov|m4v|webm|avi|mkv|3gp)$', caseSensitive: false)
                                          .hasMatch(rawUrl.split('?').first);
                                  final api = context.read<AuthProvider>().api;
                                  final resolvedUrl = api.resolveUrl(rawUrl);
                                  final headers = api.mediaHeadersFor(resolvedUrl);

                                  return GestureDetector(
                                    onTap: () {
                                      if (isVideo) {
                                        showDialog<void>(
                                          context: context,
                                          builder: (_) => VideoPlayerDialog(
                                            videoUrl: resolvedUrl,
                                            title: caption.isNotEmpty ? caption : 'Video đính kèm',
                                          ),
                                        );
                                      } else {
                                        _showFullImage(resolvedUrl);
                                      }
                                    },
                                    child: Container(
                                      margin: const EdgeInsets.only(right: 12),
                                      width: 120,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: const Color(0xFFE2E8F0)),
                                        color: isVideo ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          if (isVideo)
                                            const Center(
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.play_circle_fill_rounded, size: 36, color: Colors.white),
                                                  SizedBox(height: 4),
                                                  Text(
                                                    'VIDEO',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w700,
                                                      color: Colors.white70,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          else
                                            Image.network(
                                              resolvedUrl,
                                              headers: headers.isNotEmpty ? headers : null,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) => const Center(
                                                child: Icon(LucideIcons.imageOff, size: 24, color: Color(0xFF94A3B8)),
                                              ),
                                            ),
                                          if (caption.isNotEmpty)
                                            Positioned(
                                              bottom: 0,
                                              left: 0,
                                              right: 0,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                                color: Colors.black54,
                                                child: Text(
                                                  caption,
                                                  style: const TextStyle(fontSize: 9, color: Colors.white),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          if (status == 'COMPLETED' || status == 'DELIVERED') ...[
                            const SizedBox(height: 18),
                            _buildOrderRatingSection(
                              orderCode: orderCode,
                              orderTitle: orderTitle,
                            ),
                          ],
                          const SizedBox(height: 24),
                        ],
                      ),
          ),

          // Sticky Footer Actions (Order Confirmation + Phone Call)
          Builder(
            builder: (footerCtx) {
              final isDark = Theme.of(footerCtx).brightness == Brightness.dark;
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark : Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: isDark
                          ? AppColors.borderDark
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_detail != null &&
                        _CustomerPortalMobilePageState._isAwaitingCustomerConfirmation(_detail!)) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                              : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFFFBBF24).withValues(alpha: 0.4)
                                : const Color(0xFFFDE68A),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.triangleAlert,
                              size: 15,
                              color: isDark
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFFD97706),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Cảnh báo: Đơn hàng đang chờ bạn xác nhận phương án / báo giá.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? const Color(0xFFFDE68A)
                                      : const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        key: const ValueKey('order_confirm_button'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              isDark ? AppColors.brandBlue : AppColors.brandNavy,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFF94A3B8),
                          disabledForegroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _detail == null ? null : _openOrderConfirmationSheet,
                        icon: const Icon(LucideIcons.circleCheckBig, size: 16),
                        label: const Text(
                          'Xác nhận đơn hàng',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        key: const ValueKey('order_contact_button'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => widget.onMakeCall(widget.hotlineNumber),
                        icon: const Icon(LucideIcons.phoneCall, size: 16),
                        label: Text(
                          'Liên hệ kỹ thuật (${widget.hotlineNumber})',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOrderRatingSection({
    required String orderCode,
    required String orderTitle,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final existing = _orderRating;
    if (existing != null) {
      final rawRating = existing['rating'];
      final rating = rawRating is num
          ? rawRating.toInt().clamp(1, 5)
          : int.tryParse(rawRating?.toString() ?? '')?.clamp(1, 5) ?? 5;
      final content = (existing['content'] ?? '').toString().trim();
      final reply = (existing['reply'] ?? '').toString().trim();

      return Container(
        key: const ValueKey('order_detail_rated_card'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF10B981).withValues(alpha: 0.14)
              : const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? const Color(0xFF34D399).withValues(alpha: 0.35)
                : const Color(0xFFA7F3D0),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.star_rounded,
                  size: 18,
                  color: Color(0xFFF59E0B),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Đánh giá của bạn',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: isDark
                          ? const Color(0xFF6EE7B7)
                          : const Color(0xFF065F46),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '$rating/5 sao',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFF34D399)
                        : const Color(0xFF047857),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: List.generate(5, (i) {
                return Icon(
                  i < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 18,
                  color: i < rating
                      ? const Color(0xFFF59E0B)
                      : (isDark
                          ? AppColors.borderDark
                          : const Color(0xFFCBD5E1)),
                );
              }),
            ),
            if (content.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                content,
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : const Color(0xFF064E3B),
                  height: 1.4,
                ),
              ),
            ],
            if (reply.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.surfaceSubtleDark
                      : Colors.white.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Phản hồi LikeNew: $reply',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFF6EE7B7)
                        : const Color(0xFF065F46),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
            : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? const Color(0xFFFBBF24).withValues(alpha: 0.4)
              : const Color(0xFFFDE68A),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.star_rounded,
                size: 18,
                color: isDark
                    ? const Color(0xFFFBBF24)
                    : const Color(0xFFD97706),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đánh giá chất lượng đơn hàng',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFF92400E),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Đơn hàng đã hoàn thành. Hãy chia sẻ đánh giá sao và nhận xét để giúp đội ngũ kỹ thuật LikeNew phục vụ tốt hơn.',
            style: TextStyle(
              fontSize: 12,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : const Color(0xFF78350F),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const ValueKey('order_detail_rate_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: widget.onRateOrder == null
                  ? null
                  : () async {
                      final created = await widget.onRateOrder!(
                        orderCode,
                        orderTitle,
                        _orderRating,
                      );
                      if (created != null && mounted) {
                        setState(() => _orderRating = created);
                      }
                    },
              icon: const Icon(Icons.star_rounded, size: 16),
              label: const Text(
                'Đánh giá đơn hàng ngay',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 5-Stage Stepper Card inside Sheet (Stitch Screen 2)
  Widget _buildStepperCard(
    String status, {
    String receivedDate = '',
    String completedDate = '',
    String deliveredDate = '',
  }) {
    final isDelivered = status == 'DELIVERED';
    final isCompleted = status == 'COMPLETED';
    final currentStep = _getStepIndex(status);
    final steps = ['Tiếp nhận', 'Kiểm tra', 'Sửa chữa', 'Kiểm tra tải', 'Bàn giao'];
    final deliveryTime = deliveredDate.isNotEmpty ? deliveredDate : completedDate;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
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
              const Flexible(
                child: Text(
                  'TIẾN TRÌNH KỸ THUẬT',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: Color(0xFF94A3B8),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isDelivered
                        ? const Color(0xFFECFDF5)
                        : (isCompleted ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDelivered
                          ? const Color(0xFFA7F3D0)
                          : (isCompleted ? const Color(0xFFBFDBFE) : const Color(0xFFE2E8F0)),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isDelivered ? LucideIcons.checkCheck : LucideIcons.clock,
                        size: 11,
                        color: isDelivered ? const Color(0xFF059669) : const Color(0xFF2563EB),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          isDelivered
                              ? 'Đã bàn giao'
                              : (isCompleted ? 'Đã nghiệm thu tải' : 'Bước ${currentStep + 1}/5'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isDelivered
                                ? const Color(0xFF065F46)
                                : (isCompleted ? const Color(0xFF1D4ED8) : const Color(0xFF475569)),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(steps.length, (stepIdx) {
              final isDone = isDelivered || stepIdx < currentStep || (isCompleted && stepIdx <= 3);
              final isCurrent = !isDelivered && stepIdx == currentStep && !(isCompleted && stepIdx <= 3);

              Color bg;
              if (isDone) {
                bg = const Color(0xFF10B981);
              } else if (isCurrent) {
                bg = const Color(0xFF2563EB);
              } else {
                bg = const Color(0xFFE2E8F0);
              }

              return Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 2,
                            color: stepIdx == 0
                                ? Colors.transparent
                                : (isDone || isCurrent ? const Color(0xFF10B981) : const Color(0xFFE2E8F0)),
                          ),
                        ),
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: bg,
                          child: isDone
                              ? const Icon(LucideIcons.check, size: 11, color: Colors.white)
                              : (isCurrent
                                  ? const Icon(LucideIcons.clock, size: 10, color: Colors.white)
                                  : Text('${stepIdx + 1}',
                                      style: const TextStyle(
                                          fontSize: 9, color: Color(0xFF64748B), fontWeight: FontWeight.bold))),
                        ),
                        Expanded(
                          child: Container(
                            height: 2,
                            color: stepIdx == steps.length - 1
                                ? Colors.transparent
                                : (isDone ? const Color(0xFF10B981) : const Color(0xFFE2E8F0)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 28,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            steps[stepIdx],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: (isCurrent || isDone) ? FontWeight.bold : FontWeight.w500,
                              color: isCurrent
                                  ? const Color(0xFF1D4ED8)
                                  : (isDone ? const Color(0xFF047857) : const Color(0xFF94A3B8)),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (stepIdx == 0 && receivedDate.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              receivedDate,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF64748B),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ] else if (stepIdx == 4 && isDelivered && deliveryTime.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              deliveryTime,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF059669),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

String _formatProfilePhone(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  if (!RegExp(r'^[+\d\s().-]+$').hasMatch(trimmed)) {
    return trimmed;
  }
  final digits = trimmed.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 10 && digits.startsWith('0')) {
    return '${digits.substring(0, 4)} ${digits.substring(4, 7)} ${digits.substring(7)}';
  }
  if (digits.length == 11 && digits.startsWith('0')) {
    return '${digits.substring(0, 4)} ${digits.substring(4, 7)} ${digits.substring(7)}';
  }
  if (digits.length == 11 && digits.startsWith('84')) {
    final local = '0${digits.substring(2)}';
    return '${local.substring(0, 4)} ${local.substring(4, 7)} ${local.substring(7)}';
  }
  return trimmed;
}
