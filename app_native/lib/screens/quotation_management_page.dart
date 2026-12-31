import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_permission.dart';
import '../models/repair_order.dart';
import '../models/repair_quotation.dart';
import '../theme/app_colors.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';
import '../utils/media_auth_headers.dart';
import '../widgets/quotation_pricing_catalog_sheet.dart';
import '../widgets/staff_quotation_sheet.dart';

enum _QuotationFilterPreset {
  all,
  pendingOrders,
  pendingApproval,
  sent,
  pendingVerify,
  unpaid,
  paid,
  draft,
  closed,
}

class QuotationManagementPage extends StatefulWidget {
  const QuotationManagementPage({super.key, this.targetQuotationId});

  final String? targetQuotationId;

  @override
  State<QuotationManagementPage> createState() =>
      _QuotationManagementPageState();
}

class _QuotationManagementPageState extends State<QuotationManagementPage> {
  static const Color _navy = Color(0xFF143266);
  static final _vndFormat = NumberFormat('#,###', 'vi_VN');

  bool _loading = true;
  bool _actionLoading = false;
  String? _error;

  List<RepairQuotationModel> _quotations = [];
  List<PendingQuotationOrderModel> _pendingOrders = [];

  _QuotationFilterPreset _filter = _QuotationFilterPreset.all;
  String _searchQuery = '';
  bool _openedInitialTarget = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  String _formatVnd(double amount) => '${_vndFormat.format(amount.round())} đ';

  String _formatDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return '—';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return DateFormat('dd/MM/yyyy HH:mm').format(parsed.toLocal());
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final api = context.read<AuthProvider>().api;
      final results = await Future.wait<dynamic>([
        api.get(
          '/api/v1/repair-quotations',
          queryParameters: {'page': '0', 'size': '100'},
        ),
        api.get('/api/v1/repair-quotations/pending-orders'),
      ]);
      if (!mounted) return;

      final qRaw = results[0];
      final List<dynamic> qListRaw = qRaw is Map<String, dynamic> &&
              qRaw['content'] is List
          ? qRaw['content'] as List
          : (qRaw is List ? qRaw : const []);

      final parsedQuotations = qListRaw
          .whereType<Map<String, dynamic>>()
          .map(RepairQuotationModel.fromJson)
          .toList();

      final pRaw = results[1];
      final parsedPending = pRaw is List
          ? pRaw
              .whereType<Map<String, dynamic>>()
              .map(PendingQuotationOrderModel.fromJson)
              .toList()
          : <PendingQuotationOrderModel>[];

      setState(() {
        _quotations = parsedQuotations;
        _pendingOrders = parsedPending;
        _loading = false;
        _error = null;
      });

      if (!_openedInitialTarget &&
          widget.targetQuotationId != null &&
          widget.targetQuotationId!.isNotEmpty) {
        _openedInitialTarget = true;
        final matched = parsedQuotations.where(
          (q) => q.id == widget.targetQuotationId,
        );
        if (matched.isNotEmpty && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openQuotationDetailSheet(matched.first);
          });
        }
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
        _error = 'Không thể tải danh sách báo giá.';
        _loading = false;
      });
    }
  }

  int get _pendingApprovalCount =>
      _quotations.where((q) => q.status == 'PENDING_APPROVAL').length;

  int get _sentCount => _quotations.where((q) => q.status == 'SENT').length;

  int get _pendingVerifyCount =>
      _quotations.where((q) => q.hasPendingProof).length;

  int get _unpaidCount => _quotations
      .where(
        (q) =>
            (q.status == 'APPROVED' || q.status == 'PARTIAL_APPROVED') &&
            q.totalApprovedAmount > 0 &&
            !q.hasVerifiedPayment,
      )
      .length;

  int get _paidCount =>
      _quotations.where((q) => q.hasVerifiedPayment).length;

  int get _draftCount => _quotations.where((q) => q.status == 'DRAFT').length;

  List<RepairQuotationModel> get _filteredQuotations {
    final q = _searchQuery.trim().toLowerCase();
    return _quotations.where((item) {
      switch (_filter) {
        case _QuotationFilterPreset.pendingApproval:
          if (item.status != 'PENDING_APPROVAL') return false;
          break;
        case _QuotationFilterPreset.sent:
          if (item.status != 'SENT') return false;
          break;
        case _QuotationFilterPreset.pendingVerify:
          if (!item.hasPendingProof) return false;
          break;
        case _QuotationFilterPreset.unpaid:
          final approved =
              item.status == 'APPROVED' || item.status == 'PARTIAL_APPROVED';
          if (!approved || item.totalApprovedAmount <= 0 || item.hasVerifiedPayment) {
            return false;
          }
          break;
        case _QuotationFilterPreset.paid:
          if (!item.hasVerifiedPayment) return false;
          break;
        case _QuotationFilterPreset.draft:
          if (item.status != 'DRAFT') return false;
          break;
        case _QuotationFilterPreset.closed:
          if (item.status != 'REJECTED' &&
              item.status != 'CANCELLED' &&
              item.status != 'EXPIRED') {
            return false;
          }
          break;
        case _QuotationFilterPreset.all:
        case _QuotationFilterPreset.pendingOrders:
          break;
      }

      if (q.isEmpty) return true;
      final hay = [
        item.quoteCode,
        item.customerName,
        item.customerPhone ?? '',
        item.title ?? '',
        ...item.items.map((i) => '${i.orderCode} ${i.deviceName} ${i.serialNumber ?? ''}'),
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  List<PendingQuotationOrderModel> get _filteredPendingOrders {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _pendingOrders;
    return _pendingOrders.where((ord) {
      final hay = [
        ord.orderCode,
        ord.customerName,
        ord.customerPhone ?? '',
        ord.deviceName,
        ord.serialNumber ?? '',
        ord.latestInspectionMessage ?? '',
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  Future<void> _sendQuotation(RepairQuotationModel q) async {
    if (_actionLoading) return;
    setState(() => _actionLoading = true);
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.post('/api/v1/repair-quotations/${q.id}/send');
      final nextStatus =
          res is Map<String, dynamic> ? res['status']?.toString() : null;
      await _loadData(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextStatus == 'PENDING_APPROVAL'
                  ? 'Đã gửi báo giá ${q.quoteCode} chờ quản lý duyệt.'
                  : 'Đã gửi báo giá ${q.quoteCode} tới khách hàng.',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }

  Future<bool> _reviewApproval(
    RepairQuotationModel q,
    bool approved,
  ) async {
    if (_actionLoading) return false;
    String? rejectReason;
    if (!approved) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: const Text('Yêu cầu chỉnh sửa báo giá'),
          content: TextField(
            controller: ctrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Lý do trả về nháp *',
              hintText: 'Nhập nội dung cần nhân viên điều chỉnh...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dlgCtx, true),
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return false;
      rejectReason = ctrl.text.trim();
      if (rejectReason.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng nhập lý do từ chối duyệt.')),
        );
        return false;
      }
    }

    setState(() => _actionLoading = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post(
        '/api/v1/repair-quotations/${q.id}/review-approval',
        body: {
          'approved': approved,
          if (rejectReason != null && rejectReason.isNotEmpty)
            'rejectionReason': rejectReason,
        },
      );
      await _loadData(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approved
                  ? 'Đã duyệt và gửi báo giá ${q.quoteCode} tới khách hàng.'
                  : 'Đã trả báo giá ${q.quoteCode} về nháp để chỉnh sửa.',
            ),
          ),
        );
      }
      return true;
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }

  Future<bool> _cancelQuotation(RepairQuotationModel q) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Hủy báo giá'),
        content: Text('Bạn có chắc muốn hủy báo giá ${q.quoteCode}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Đóng'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: const Text('Hủy báo giá'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return false;

    setState(() => _actionLoading = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post('/api/v1/repair-quotations/${q.id}/cancel');
      await _loadData(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã hủy báo giá ${q.quoteCode}.')),
        );
      }
      return true;
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }

  Future<bool> _verifyProof(PaymentProofModel proof, bool approved) async {
    String? rejectReason;
    if (!approved) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: const Text('Từ chối chứng từ thanh toán'),
          content: TextField(
            controller: ctrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Lý do từ chối',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dlgCtx, true),
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return false;
      rejectReason = ctrl.text.trim();
    }

    setState(() => _actionLoading = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post(
        '/api/v1/repair-quotations/payment-proofs/${proof.id}/verify',
        body: {
          'approved': approved,
          if (rejectReason != null && rejectReason.isNotEmpty)
            'rejectionReason': rejectReason,
        },
      );
      await _loadData(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approved
                  ? 'Đã xác nhận thanh toán thành công.'
                  : 'Đã từ chối chứng từ thanh toán.',
            ),
          ),
        );
      }
      return true;
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }

  Future<void> _openCreateForPendingOrder(
    PendingQuotationOrderModel pending,
  ) async {
    if (pending.customerId == null || pending.customerId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đơn hàng chưa liên kết hồ sơ khách hàng. Vui lòng gán khách hàng trước khi lập báo giá.',
          ),
        ),
      );
      return;
    }

    final repairOrder = RepairOrder(
      id: pending.id,
      orderNumber: pending.orderCode,
      deviceName: pending.deviceName,
      customerId: pending.customerId,
      customerName:
          pending.customerName.isNotEmpty ? pending.customerName : 'Khách hàng',
      customerPhone: pending.customerPhone,
      status: _parseRepairStatus(pending.status),
      serialNumber: pending.serialNumber,
      createdAt:
          DateTime.tryParse(pending.receivedAt ?? '') ?? DateTime.now(),
      description: pending.latestInspectionMessage ?? pending.description,
    );

    final created = await showModalBottomSheet<RepairQuotationModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StaffCreateQuotationSheet(order: repairOrder),
    );
    if (created != null && mounted) {
      await _loadData(silent: true);
      if (mounted) {
        setState(() => _filter = _QuotationFilterPreset.all);
      }
    }
  }

  RepairOrderStatus _parseRepairStatus(String raw) {
    switch (raw.toUpperCase()) {
      case 'WAITING_FOR_CHECK':
        return RepairOrderStatus.waitingForCheck;
      case 'CHECKING':
        return RepairOrderStatus.checking;
      case 'CHECKED':
        return RepairOrderStatus.checked;
      case 'IN_PROGRESS':
        return RepairOrderStatus.inProgress;
      case 'COMPLETED':
        return RepairOrderStatus.completed;
      case 'DELIVERED':
        return RepairOrderStatus.delivered;
      case 'CANCELLED':
        return RepairOrderStatus.cancelled;
      case 'RETURNED':
        return RepairOrderStatus.returned;
      default:
        return RepairOrderStatus.pending;
    }
  }

  ({Color bg, Color fg, String label}) _statusStyle(
    String status,
    String? fallbackLabel,
    bool isDark,
  ) {
    switch (status.toUpperCase()) {
      case 'PENDING_APPROVAL':
        return (
          bg: isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7),
          fg: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
          label: 'Chờ QL duyệt',
        );
      case 'SENT':
        return (
          bg: isDark ? const Color(0xFF172554) : const Color(0xFFDBEAFE),
          fg: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
          label: 'Chờ khách duyệt',
        );
      case 'APPROVED':
        return (
          bg: isDark ? const Color(0xFF052E16) : const Color(0xFFDCFCE7),
          fg: isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
          label: 'Khách đã duyệt',
        );
      case 'PARTIAL_APPROVED':
        return (
          bg: isDark ? const Color(0xFF042F2E) : const Color(0xFFCCFBF1),
          fg: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E),
          label: 'Duyệt một phần',
        );
      case 'DRAFT':
        return (
          bg: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
          fg: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
          label: 'Bản nháp',
        );
      case 'REJECTED':
        return (
          bg: isDark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2),
          fg: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
          label: 'Khách từ chối',
        );
      case 'CANCELLED':
      case 'EXPIRED':
        return (
          bg: isDark ? const Color(0xFF27272A) : const Color(0xFFF4F4F5),
          fg: isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B),
          label: status == 'EXPIRED' ? 'Hết hạn' : 'Đã hủy',
        );
      default:
        return (
          bg: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
          fg: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
          label: (fallbackLabel != null && fallbackLabel.isNotEmpty)
              ? fallbackLabel
              : status,
        );
    }
  }

  Future<void> _callCustomerPhone(String rawPhone) async {
    final cleaned = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    try {
      await launchUrl(uri);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể mở cuộc gọi tới $rawPhone.')),
        );
      }
    }
  }

  Color _severityDotColor(String? severity) {
    switch ((severity ?? '').toUpperCase()) {
      case 'CRITICAL':
        return const Color(0xFFDC2626);
      case 'HIGH':
        return const Color(0xFFD97706);
      case 'LOW':
        return const Color(0xFF16A34A);
      default:
        return const Color(0xFF2563EB);
    }
  }

  Future<void> _openQuotationDetailSheet(RepairQuotationModel quotation) async {
    final auth = context.read<AuthProvider>();
    final canApprove =
        auth.isAdminOrAbove || auth.can(AppPermission.approveRepairQuotations);
    final canManage =
        auth.isAdminOrAbove || auth.can(AppPermission.manageRepairQuotations);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final bg = isDark ? AppColors.backgroundDark : const Color(0xFFF3F6FB);
        final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
        final subtleBg =
            isDark ? const Color(0xFF162235) : const Color(0xFFF8FAFC);
        final borderColor =
            isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
        final textPrimary =
            isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A);
        final textSecondary =
            isDark ? AppColors.textSecondaryDark : const Color(0xFF64748B);
        final accentNavy = isDark ? const Color(0xFF60A5FA) : _navy;
        final st = _statusStyle(quotation.status, quotation.statusLabel, isDark);
        final phone = (quotation.customerPhone ?? '').trim();

        final showApprovalActions =
            quotation.status == 'PENDING_APPROVAL' && canApprove;
        final showSendAction = quotation.status == 'DRAFT' && canManage;
        final showCancelAction = (quotation.status == 'DRAFT' ||
                quotation.status == 'PENDING_APPROVAL' ||
                quotation.status == 'SENT') &&
            canManage;

        Widget metaInfoRow(IconData icon, String label, String value) {
          return Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Row(
              children: [
                Icon(icon, size: 13.5, color: textSecondary),
                const SizedBox(width: 7),
                Text(
                  '$label: ',
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Container(
          key: ValueKey('quotation_detail_sheet_${quotation.id}'),
          height: MediaQuery.sizeOf(sheetCtx).height * 0.9,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // Sticky Crisp Header with Drag Handle
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cardBg,
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                padding: const EdgeInsets.fromLTRB(16, 10, 12, 14),
                child: Column(
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    quotation.quoteCode,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: st.bg,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      st.label,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: st.fg,
                                      ),
                                    ),
                                  ),
                                  if (quotation.hasVerifiedPayment)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: const Text(
                                        'Đã thanh toán',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF15803D),
                                        ),
                                      ),
                                    )
                                  else if (quotation.hasPendingProof)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF3E8FF),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: const Text(
                                        'Chờ đối soát TT',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF7C3AED),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        LucideIcons.user,
                                        size: 13.5,
                                        color: textSecondary,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          quotation.customerName,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (phone.isNotEmpty)
                                    InkWell(
                                      onTap: () => _callCustomerPhone(phone),
                                      borderRadius: BorderRadius.circular(999),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF1E3A5F)
                                              : const Color(0xFFEFF6FF),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              LucideIcons.phone,
                                              size: 11.5,
                                              color: accentNavy,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              phone,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: accentNavy,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Material(
                          color: subtleBg,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.pop(sheetCtx),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Icon(
                                LucideIcons.x,
                                size: 18,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Scrollable Detail Content
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  children: [
                    // Financial Summary Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? 0.16 : 0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF172554)
                                            .withValues(alpha: 0.45)
                                        : const Color(0xFFF0F5FF),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark
                                          ? const Color(0xFF1E3A8A)
                                          : const Color(0xFFDBEAFE),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Tổng dự kiến',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _formatVnd(
                                          quotation.totalEstimatedAmount,
                                        ),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: accentNavy,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF052E16)
                                            .withValues(alpha: 0.5)
                                        : const Color(0xFFF0FDF4),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark
                                          ? const Color(0xFF14532D)
                                          : const Color(0xFFBBF7D0),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Khách đã duyệt',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _formatVnd(
                                          quotation.totalApprovedAmount,
                                        ),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: isDark
                                              ? const Color(0xFF4ADE80)
                                              : const Color(0xFF15803D),
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Divider(height: 16, thickness: 1, color: borderColor),
                          metaInfoRow(
                            LucideIcons.calendar,
                            'Ngày tạo',
                            _formatDate(quotation.createdAt),
                          ),
                          if (quotation.submittedByName != null &&
                              quotation.submittedByName!.trim().isNotEmpty)
                            metaInfoRow(
                              LucideIcons.userCheck,
                              'Người lập',
                              quotation.submittedByName!,
                            ),
                          if (quotation.sentAt != null &&
                              quotation.sentAt!.trim().isNotEmpty)
                            metaInfoRow(
                              LucideIcons.send,
                              'Ngày gửi khách',
                              _formatDate(quotation.sentAt),
                            ),
                          if (quotation.approvedByName != null &&
                              quotation.approvedByName!.trim().isNotEmpty)
                            metaInfoRow(
                              LucideIcons.shieldCheck,
                              'Quản lý duyệt',
                              quotation.approvedByName!,
                            ),
                          if (quotation.expiresAt != null &&
                              quotation.expiresAt!.trim().isNotEmpty)
                            metaInfoRow(
                              LucideIcons.clock,
                              'Hạn hiệu lực',
                              _formatDate(quotation.expiresAt),
                            ),
                          if (quotation.note != null &&
                              quotation.note!.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: subtleBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: borderColor),
                              ),
                              child: Text(
                                'Ghi chú: ${quotation.note}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                          if (quotation.adminRejectionReason != null &&
                              quotation.adminRejectionReason!
                                  .trim()
                                  .isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF450A0A)
                                    : const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isDark
                                      ? const Color(0xFF991B1B)
                                      : const Color(0xFFFECACA),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    LucideIcons.alertCircle,
                                    size: 15,
                                    color: Color(0xFFDC2626),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Lý do yêu cầu sửa: ${quotation.adminRejectionReason}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? const Color(0xFFFCA5A5)
                                            : const Color(0xFFB91C1C),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Section Header: Devices
                    Row(
                      children: [
                        Icon(LucideIcons.cpu, size: 15, color: accentNavy),
                        const SizedBox(width: 6),
                        Text(
                          'Danh sách thiết bị (${quotation.items.length})',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    for (final item in quotation.items)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black
                                  .withValues(alpha: isDark ? 0.16 : 0.03),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Device Card Header Strip
                            Container(
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                              decoration: BoxDecoration(
                                color: subtleBg,
                                border: Border(
                                  bottom: BorderSide(color: borderColor),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.orderCode,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: accentNavy,
                                                letterSpacing: 0.2,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              item.deviceName,
                                              style: TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                                color: textPrimary,
                                                height: 1.25,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _decisionBadge(item.decision, isDark),
                                    ],
                                  ),
                                  if (item.serialNumber != null &&
                                      item.serialNumber!.trim().isNotEmpty) ...[
                                    const SizedBox(height: 5),
                                    Row(
                                      children: [
                                        Icon(
                                          LucideIcons.barcode,
                                          size: 12.5,
                                          color: textSecondary,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'S/N: ${item.serialNumber}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: textSecondary,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            // Device Body
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (item.diagnosedErrors.isNotEmpty) ...[
                                    Text(
                                      'LỖI KỸ THUẬT CHẨN ĐOÁN',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                        color: textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: item.diagnosedErrors.map((err) {
                                        final dotColor =
                                            _severityDotColor(err.severity);
                                        return Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: subtleBg,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border:
                                                Border.all(color: borderColor),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  color: dotColor,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  err.label,
                                                  style: TextStyle(
                                                    fontSize: 11.8,
                                                    fontWeight: FontWeight.w600,
                                                    color: textPrimary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],

                                  if (item.lineItems.isNotEmpty) ...[
                                    if (item.diagnosedErrors.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: borderColor,
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    Text(
                                      'CHI TIẾT HẠNG MỤC & CHI PHÍ',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                        color: textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    for (int li = 0;
                                        li < item.lineItems.length;
                                        li++) ...[
                                      Builder(
                                        builder: (_) {
                                          final line = item.lineItems[li];
                                          return Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 7,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        line.description,
                                                        style: TextStyle(
                                                          fontSize: 12.8,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: textPrimary,
                                                          height: 1.35,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        'SL: ${line.quantity} × ${_formatVnd(line.unitPrice)}',
                                                        style: TextStyle(
                                                          fontSize: 11.2,
                                                          color: textSecondary,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Text(
                                                  _formatVnd(line.amount),
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    color: textPrimary,
                                                    fontFeatures: const [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                      if (li < item.lineItems.length - 1)
                                        Divider(
                                          height: 1,
                                          thickness: 1,
                                          color: borderColor
                                              .withValues(alpha: 0.55),
                                        ),
                                    ],
                                  ],

                                  if (item.warrantyOptions.length > 1) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: item.warrantyOptions.map((opt) {
                                        final isSelected =
                                            item.selectedWarrantyCode ==
                                                opt.code;
                                        return Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? (isDark
                                                    ? const Color(0xFF1E3A5F)
                                                    : const Color(0xFFEFF6FF))
                                                : subtleBg,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                              color: isSelected
                                                  ? accentNavy
                                                  : borderColor,
                                            ),
                                          ),
                                          child: Text(
                                            '${opt.label}${opt.fee > 0 ? ' (+${_formatVnd(opt.fee)})' : ' (Miễn phí)'}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: isSelected
                                                  ? accentNavy
                                                  : textSecondary,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],

                                  if (item.rejectReason != null &&
                                      item.rejectReason!
                                          .trim()
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF450A0A)
                                            : const Color(0xFFFEF2F2),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        'Lý do khách từ chối: ${item.rejectReason}',
                                        style: TextStyle(
                                          fontSize: 11.8,
                                          color: isDark
                                              ? const Color(0xFFFCA5A5)
                                              : const Color(0xFFB91C1C),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            // Device Subtotal & Warranty Footer Strip
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF162235)
                                    : const Color(0xFFF0F5FF),
                                border: Border(
                                  top: BorderSide(color: borderColor),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    LucideIcons.shieldCheck,
                                    size: 14.5,
                                    color: accentNavy,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      item.selectedWarrantyLabel ??
                                          'Bảo hành tiêu chuẩn',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _formatVnd(
                                      item.finalAmount > 0
                                          ? item.finalAmount
                                          : item.baseCost,
                                    ),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: accentNavy,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Bank Transfer Info (if available)
                    if (quotation.bankInfo != null &&
                        quotation.bankInfo!.bankAccountNumber
                            .trim()
                            .isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.landmark,
                                  size: 15,
                                  color: accentNavy,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Thông tin chuyển khoản',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            metaInfoRow(
                              LucideIcons.building2,
                              'Ngân hàng',
                              quotation.bankInfo!.bankName,
                            ),
                            metaInfoRow(
                              LucideIcons.creditCard,
                              'Số tài khoản',
                              quotation.bankInfo!.bankAccountNumber,
                            ),
                            metaInfoRow(
                              LucideIcons.user,
                              'Chủ tài khoản',
                              quotation.bankInfo!.bankAccountHolder,
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Payment Proofs
                    if (quotation.paymentProofs.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.receipt,
                            size: 15,
                            color: accentNavy,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Chứng từ thanh toán (${quotation.paymentProofs.length})',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final proof in quotation.paymentProofs)
                        _buildPaymentProofCard(
                          proof,
                          canManage: canManage,
                          isDark: isDark,
                          cardBg: cardBg,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          onVerified: () => Navigator.pop(sheetCtx),
                        ),
                    ],
                  ],
                ),
              ),

              // Full-Width Sticky Bottom Action Bar
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cardBg,
                  border: Border(top: BorderSide(color: borderColor)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black
                          .withValues(alpha: isDark ? 0.25 : 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showApprovalActions) ...[
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 46,
                                  child: OutlinedButton.icon(
                                    key: const ValueKey(
                                      'quotation_reject_approval_btn',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFDC2626),
                                      side: const BorderSide(
                                        color: Color(0xFFFCA5A5),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _actionLoading
                                        ? null
                                        : () async {
                                            final ok = await _reviewApproval(
                                              quotation,
                                              false,
                                            );
                                            if (ok && sheetCtx.mounted) {
                                              Navigator.pop(sheetCtx);
                                            }
                                          },
                                    icon: const Icon(
                                      LucideIcons.rotateCcw,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Yêu cầu sửa',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 46,
                                  child: ElevatedButton.icon(
                                    key: const ValueKey(
                                      'quotation_approve_send_btn',
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF15803D),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _actionLoading
                                        ? null
                                        : () async {
                                            final ok = await _reviewApproval(
                                              quotation,
                                              true,
                                            );
                                            if (ok && sheetCtx.mounted) {
                                              Navigator.pop(sheetCtx);
                                            }
                                          },
                                    icon: const Icon(
                                      LucideIcons.check,
                                      size: 16,
                                    ),
                                    label: const Text(
                                      'Duyệt & Gửi khách',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (showCancelAction) ...[
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              height: 40,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFFDC2626),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: _actionLoading
                                    ? null
                                    : () async {
                                        final ok =
                                            await _cancelQuotation(quotation);
                                        if (ok && sheetCtx.mounted) {
                                          Navigator.pop(sheetCtx);
                                        }
                                      },
                                icon:
                                    const Icon(LucideIcons.xCircle, size: 14.5),
                                label: const Text(
                                  'Hủy báo giá',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ],
                        ] else if (showSendAction) ...[
                          Row(
                            children: [
                              if (showCancelAction) ...[
                                Expanded(
                                  child: SizedBox(
                                    height: 46,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFFDC2626),
                                        side: const BorderSide(
                                          color: Color(0xFFFCA5A5),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      onPressed: _actionLoading
                                          ? null
                                          : () async {
                                              final ok = await _cancelQuotation(
                                                quotation,
                                              );
                                              if (ok && sheetCtx.mounted) {
                                                Navigator.pop(sheetCtx);
                                              }
                                            },
                                      icon: const Icon(
                                        LucideIcons.xCircle,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Hủy báo giá',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: SizedBox(
                                  height: 46,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _navy,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _actionLoading
                                        ? null
                                        : () async {
                                            await _sendQuotation(quotation);
                                            if (sheetCtx.mounted) {
                                              Navigator.pop(sheetCtx);
                                            }
                                          },
                                    icon: const Icon(
                                      LucideIcons.send,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Gửi báo giá',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ] else if (showCancelAction) ...[
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 46,
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFDC2626),
                                      backgroundColor: isDark
                                          ? const Color(0xFF450A0A)
                                              .withValues(alpha: 0.4)
                                          : const Color(0xFFFEF2F2),
                                      side: BorderSide(
                                        color: isDark
                                            ? const Color(0xFF991B1B)
                                            : const Color(0xFFFECACA),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _actionLoading
                                        ? null
                                        : () async {
                                            final ok = await _cancelQuotation(
                                              quotation,
                                            );
                                            if (ok && sheetCtx.mounted) {
                                              Navigator.pop(sheetCtx);
                                            }
                                          },
                                    icon: const Icon(
                                      LucideIcons.xCircle,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Hủy báo giá',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (phone.isNotEmpty) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 46,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _navy,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      onPressed: () =>
                                          _callCustomerPhone(phone),
                                      icon: const Icon(
                                        LucideIcons.phoneCall,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Gọi khách hàng',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ] else ...[
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: textPrimary,
                                side: BorderSide(color: borderColor),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () => Navigator.pop(sheetCtx),
                              child: const Text(
                                'Đóng',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPaymentProofCard(
    PaymentProofModel proof, {
    required bool canManage,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required VoidCallback onVerified,
  }) {
    final api = context.read<AuthProvider>().api;
    final resolvedUrl = api.resolveUrl(proof.proofFileUrl);
    final headers = mediaAuthHeaders(context, resolvedUrl);

    final isPending = proof.status == 'PENDING_VERIFY';
    final isVerified = proof.status == 'VERIFIED';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  proof.amount > 0
                      ? _formatVnd(proof.amount)
                      : 'Chứng từ chuyển khoản',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isVerified
                      ? const Color(0xFFDCFCE7)
                      : (isPending
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFFEE2E2)),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isVerified
                      ? 'Đã xác nhận'
                      : (isPending ? 'Chờ đối soát' : 'Đã từ chối'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isVerified
                        ? const Color(0xFF15803D)
                        : (isPending
                            ? const Color(0xFFB45309)
                            : const Color(0xFFB91C1C)),
                  ),
                ),
              ),
            ],
          ),
          if (proof.transferContent.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Nội dung CK: ${proof.transferContent}',
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
          ],
          if (resolvedUrl.isNotEmpty) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                resolvedUrl,
                headers: headers,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 70,
                  alignment: Alignment.center,
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF1F5F9),
                  child: Text(
                    'Không tải được ảnh chứng từ',
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                ),
              ),
            ),
          ],
          if (isPending && canManage) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                    ),
                    onPressed: _actionLoading
                        ? null
                        : () async {
                            final ok = await _verifyProof(proof, false);
                            if (ok) onVerified();
                          },
                    child: const Text('Từ chối'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _actionLoading
                        ? null
                        : () async {
                            final ok = await _verifyProof(proof, true);
                            if (ok) onVerified();
                          },
                    child: const Text('Xác nhận TT'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _decisionBadge(String decision, bool isDark) {
    switch (decision.toUpperCase()) {
      case 'APPROVED':
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF052E16) : const Color(0xFFDCFCE7),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Đã duyệt',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
            ),
          ),
        );
      case 'REJECTED':
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Từ chối',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
            ),
          ),
        );
      default:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Chờ duyệt',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color:
                  isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canConfigureCatalog =
        auth.isAdminOrAbove || auth.can(AppPermission.manageRepairPricing);
    final canApprove =
        auth.isAdminOrAbove || auth.can(AppPermission.approveRepairQuotations);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : const Color(0xFFF6F9FE);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A);
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF64748B);

    final isPendingMode = _filter == _QuotationFilterPreset.pendingOrders;
    final quotations = _filteredQuotations;
    final pendingOrders = _filteredPendingOrders;

    return Scaffold(
      key: const ValueKey('admin_quotation_management_page'),
      backgroundColor: pageBg,
      body: RefreshIndicator(
        onRefresh: () => _loadData(silent: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header row
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Quản lý báo giá',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Duyệt báo giá, đối soát thanh toán & bảng giá chuẩn',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (canConfigureCatalog)
                          OutlinedButton.icon(
                            key: const ValueKey('open_pricing_catalog_btn'),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              foregroundColor: isDark
                                  ? const Color(0xFF60A5FA)
                                  : _navy,
                              side: BorderSide(color: borderColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => showQuotationPricingCatalogSheet(
                              context,
                              onChanged: () => _loadData(silent: true),
                            ),
                            icon: const Icon(LucideIcons.settings, size: 14),
                            label: const Text(
                              'Bảng giá',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Tải lại',
                          onPressed: _loading ? null : () => _loadData(),
                          icon: const Icon(LucideIcons.refreshCw, size: 17),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 4-tile KPI Strip
                    Row(
                      children: [
                        Expanded(
                          child: _kpiTile(
                            title: 'Chờ duyệt',
                            count: _pendingApprovalCount,
                            color: const Color(0xFFD97706),
                            selected:
                                _filter == _QuotationFilterPreset.pendingApproval,
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            onTap: () => setState(
                              () => _filter =
                                  _QuotationFilterPreset.pendingApproval,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _kpiTile(
                            title: 'Chờ khách',
                            count: _sentCount,
                            color: const Color(0xFF2563EB),
                            selected: _filter == _QuotationFilterPreset.sent,
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            onTap: () => setState(
                              () => _filter = _QuotationFilterPreset.sent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _kpiTile(
                            title: 'Đối soát',
                            count: _pendingVerifyCount,
                            color: const Color(0xFF7C3AED),
                            selected:
                                _filter == _QuotationFilterPreset.pendingVerify,
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            onTap: () => setState(
                              () =>
                                  _filter = _QuotationFilterPreset.pendingVerify,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _kpiTile(
                            title: 'Chờ lập giá',
                            count: _pendingOrders.length,
                            color: const Color(0xFF059669),
                            selected:
                                _filter == _QuotationFilterPreset.pendingOrders,
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            onTap: () => setState(
                              () =>
                                  _filter = _QuotationFilterPreset.pendingOrders,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Search Bar
                    TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'Tìm mã báo giá, khách hàng, SĐT, máy...',
                        hintStyle:
                            TextStyle(fontSize: 13, color: textSecondary),
                        prefixIcon: Icon(
                          LucideIcons.search,
                          size: 16,
                          color: textSecondary,
                        ),
                        filled: true,
                        fillColor: cardBg,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                      style: TextStyle(fontSize: 13.5, color: textPrimary),
                    ),
                    const SizedBox(height: 10),

                    // Filter Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _filterChip(
                            'Tất cả (${_quotations.length})',
                            _QuotationFilterPreset.all,
                          ),
                          _filterChip(
                            'Chờ lập giá (${_pendingOrders.length})',
                            _QuotationFilterPreset.pendingOrders,
                          ),
                          _filterChip(
                            'Chờ QL duyệt ($_pendingApprovalCount)',
                            _QuotationFilterPreset.pendingApproval,
                          ),
                          _filterChip(
                            'Chờ khách ($_sentCount)',
                            _QuotationFilterPreset.sent,
                          ),
                          _filterChip(
                            'Chờ đối soát ($_pendingVerifyCount)',
                            _QuotationFilterPreset.pendingVerify,
                          ),
                          _filterChip(
                            'Chưa TT ($_unpaidCount)',
                            _QuotationFilterPreset.unpaid,
                          ),
                          _filterChip(
                            'Đã TT ($_paidCount)',
                            _QuotationFilterPreset.paid,
                          ),
                          _filterChip(
                            'Nháp ($_draftCount)',
                            _QuotationFilterPreset.draft,
                          ),
                          _filterChip(
                            'Hủy / Từ chối',
                            _QuotationFilterPreset.closed,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () => _loadData(),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (isPendingMode)
              pendingOrders.isEmpty
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text(
                          'Không có đơn hàng nào đang chờ lập báo giá.',
                          style: TextStyle(color: textSecondary, fontSize: 13.5),
                        ),
                      ),
                    )
                  : SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      sliver: SliverList.builder(
                        itemCount: pendingOrders.length,
                        itemBuilder: (_, idx) => _buildPendingOrderCard(
                          pendingOrders[idx],
                          isDark: isDark,
                          cardBg: cardBg,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                      ),
                    )
            else if (quotations.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    'Không có phiếu báo giá nào phù hợp bộ lọc.',
                    style: TextStyle(color: textSecondary, fontSize: 13.5),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                sliver: SliverList.builder(
                  itemCount: quotations.length,
                  itemBuilder: (_, idx) => _buildQuotationCard(
                    quotations[idx],
                    canApprove: canApprove,
                    isDark: isDark,
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kpiTile({
    required String title,
    required int count,
    required Color color,
    required bool selected,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: isDark ? 0.22 : 0.1) : cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : borderColor,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, _QuotationFilterPreset preset) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 11.5)),
        selected: _filter == preset,
        onSelected: (_) => setState(() => _filter = preset),
      ),
    );
  }

  Widget _buildPendingOrderCard(
    PendingQuotationOrderModel ord, {
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final preview =
        ord.latestInspectionMessage ?? ord.latestInspectionTitle ?? ord.description;
    return Container(
      key: ValueKey('pending_quotation_order_${ord.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E3A5F)
                      : const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  ord.orderCode,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isDark ? const Color(0xFF93C5FD) : _navy,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                ord.statusLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF059669),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ord.deviceName,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${ord.customerName.isNotEmpty ? ord.customerName : 'Chưa gán KH'}'
            '${ord.customerPhone != null && ord.customerPhone!.isNotEmpty ? ' • ${ord.customerPhone}' : ''}',
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
          if (preview != null && preview.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              preview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: textSecondary, height: 1.4),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _navy,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => _openCreateForPendingOrder(ord),
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text(
                'Lập báo giá',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuotationCard(
    RepairQuotationModel q, {
    required bool canApprove,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final st = _statusStyle(q.status, q.statusLabel, isDark);
    final deviceSummary = q.items.isEmpty
        ? (q.title ?? 'Báo giá sửa chữa')
        : (q.items.length == 1
            ? '${q.items.first.orderCode} • ${q.items.first.deviceName}'
            : '${q.items.length} thiết bị (${q.items.first.deviceName}, ...)');

    return InkWell(
      key: ValueKey('quotation_card_${q.id}'),
      onTap: () => _openQuotationDetailSheet(q),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  q.quoteCode,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: st.bg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    st.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: st.fg,
                    ),
                  ),
                ),
                if (q.hasPendingProof)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3E8FF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Chờ đối soát TT',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
                  )
                else if (q.hasVerifiedPayment)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Đã thanh toán',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              q.customerName,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              deviceSummary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.2, color: textSecondary),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _formatDate(q.createdAt),
                    style: TextStyle(fontSize: 11.5, color: textSecondary),
                  ),
                ),
                Text(
                  _formatVnd(
                    q.totalApprovedAmount > 0
                        ? q.totalApprovedAmount
                        : q.totalEstimatedAmount,
                  ),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? const Color(0xFF60A5FA) : _navy,
                  ),
                ),
              ],
            ),
            if (q.status == 'PENDING_APPROVAL' && canApprove) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: const Color(0xFFDC2626),
                    ),
                    onPressed: _actionLoading
                        ? null
                        : () => _reviewApproval(q, false),
                    icon: const Icon(LucideIcons.rotateCcw, size: 13),
                    label: const Text(
                      'Yêu cầu sửa',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _actionLoading
                        ? null
                        : () => _reviewApproval(q, true),
                    icon: const Icon(LucideIcons.check, size: 13),
                    label: const Text(
                      'Duyệt & Gửi khách',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
