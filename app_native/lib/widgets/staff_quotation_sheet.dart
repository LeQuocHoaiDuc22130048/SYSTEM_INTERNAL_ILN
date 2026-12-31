import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../models/app_permission.dart';
import '../models/repair_order.dart';
import '../models/repair_quotation.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';
import '../utils/media_auth_headers.dart';

class StaffOrderQuotationCard extends StatefulWidget {
  final RepairOrder order;
  final VoidCallback? onOrderStatusChanged;

  const StaffOrderQuotationCard({
    super.key,
    required this.order,
    this.onOrderStatusChanged,
  });

  @override
  State<StaffOrderQuotationCard> createState() =>
      _StaffOrderQuotationCardState();
}

class _StaffOrderQuotationCardState extends State<StaffOrderQuotationCard> {
  static const Color _navy = Color(0xFF143266);

  bool _loading = true;
  bool _actionLoading = false;
  List<RepairQuotationModel> _quotations = [];
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _loadQuotations();
  }

  Future<void> _loadQuotations() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get(
        '/api/v1/repair-quotations/by-order/${widget.order.id}',
      );
      if (!mounted) return;
      final list = res is List
          ? res
              .whereType<Map<String, dynamic>>()
              .map(RepairQuotationModel.fromJson)
              .toList()
          : <RepairQuotationModel>[];
      setState(() {
        _quotations = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMsg = 'Không thể tải báo giá cho đơn này.';
        _loading = false;
      });
    }
  }

  RepairQuotationModel? get _activeQuotation {
    if (_quotations.isEmpty) return null;
    for (final q in _quotations) {
      if (q.status != 'CANCELLED' && q.status != 'REJECTED') {
        return q;
      }
    }
    return _quotations.first;
  }

  Future<void> _sendQuotation(RepairQuotationModel quotation) async {
    if (_actionLoading) return;
    setState(() => _actionLoading = true);
    try {
      final auth = context.read<AuthProvider>();
      final res = await auth.api.post('/api/v1/repair-quotations/${quotation.id}/send');
      final nextStatus = res is Map<String, dynamic> ? res['status']?.toString() : null;
      await _loadQuotations();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextStatus == 'PENDING_APPROVAL'
                  ? 'Đã gửi báo giá ${quotation.quoteCode} tới quản lý duyệt.'
                  : 'Đã gửi báo giá ${quotation.quoteCode} cho khách.',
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

  Future<void> _reviewApproval(
    RepairQuotationModel quotation,
    bool approved,
  ) async {
    if (_actionLoading) return;
    String? rejectReason;
    if (!approved) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: const Text('Yêu cầu chỉnh sửa báo giá'),
          content: TextField(
            controller: ctrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Lý do không duyệt',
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
      if (ok != true || !mounted) return;
      rejectReason = ctrl.text.trim();
      if (rejectReason.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng nhập lý do từ chối duyệt.')),
        );
        return;
      }
    }

    setState(() => _actionLoading = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post(
        '/api/v1/repair-quotations/${quotation.id}/review-approval',
        body: {
          'approved': approved,
          if (rejectReason != null && rejectReason.isNotEmpty)
            'rejectionReason': rejectReason,
        },
      );
      await _loadQuotations();
      widget.onOrderStatusChanged?.call();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approved
                  ? 'Đã duyệt và gửi báo giá ${quotation.quoteCode} tới khách hàng.'
                  : 'Đã trả báo giá ${quotation.quoteCode} về nháp để nhân viên chỉnh sửa.',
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

  Future<void> _cancelQuotation(RepairQuotationModel quotation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Hủy báo giá'),
        content: Text('Hủy báo giá ${quotation.quoteCode}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Đóng'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: const Text('Hủy báo giá'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _actionLoading = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post('/api/v1/repair-quotations/${quotation.id}/cancel');
      await _loadQuotations();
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

  Future<void> _verifyProof(PaymentProofModel proof, bool approved) async {
    String? rejectReason;
    if (!approved) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: const Text('Từ chối chứng từ'),
          content: TextField(
            controller: ctrl,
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
      if (ok != true || !mounted) return;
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
      await _loadQuotations();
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

  Future<void> _openCreateModal() async {
    if (widget.order.customerId == null || widget.order.customerId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng liên kết khách hàng với đơn hàng trước khi tạo báo giá.'),
        ),
      );
      return;
    }

    final created = await showModalBottomSheet<RepairQuotationModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StaffCreateQuotationSheet(order: widget.order),
    );
    if (created != null && mounted) {
      await _loadQuotations();
      widget.onOrderStatusChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeQuotation;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.fileSpreadsheet, size: 17, color: _navy),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Báo giá & Thanh toán khách hàng',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              if (active == null ||
                  active.status == 'CANCELLED' ||
                  active.status == 'REJECTED')
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: _loading ? null : _openCreateModal,
                  icon: const Icon(LucideIcons.plus, size: 14),
                  label: const Text(
                    'Tạo báo giá',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_errorMsg != null)
            Text(
              _errorMsg!,
              style: const TextStyle(fontSize: 12, color: Color(0xFFBE123C)),
            )
          else if (active == null)
            const Text(
              'Chưa có báo giá nào cho đơn này. Nhấn "Tạo báo giá" để lập chi phí và ghép nhiều máy của cùng khách hàng (nếu có).',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            )
          else
            _buildQuotationDetails(active),
        ],
      ),
    );
  }

  Widget _buildQuotationDetails(RepairQuotationModel q) {
    final auth = context.watch<AuthProvider>();
    final api = auth.api;
    final isManagerOrAbove = auth.can(AppPermission.approveRepairQuotations);
    final statusColor = switch (q.status) {
      'PENDING_APPROVAL' => const Color(0xFF6D28D9),
      'APPROVED' => const Color(0xFF059669),
      'PARTIAL_APPROVED' => const Color(0xFF0284C7),
      'SENT' => const Color(0xFFD97706),
      'REJECTED' || 'CANCELLED' => const Color(0xFFE11D48),
      _ => const Color(0xFF475569),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Text(
                q.quoteCode,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                q.statusLabel.isNotEmpty ? q.statusLabel : q.status,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
            ),
            const Spacer(),
            Text(
              formatVnd(
                q.totalApprovedAmount > 0
                    ? q.totalApprovedAmount
                    : q.totalEstimatedAmount,
              ),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: _navy,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...q.items.map((it) {
          final isCurrent = it.repairOrderId == widget.order.id;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isCurrent ? Colors.white : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isCurrent
                    ? const Color(0xFF93C5FD)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${it.orderCode} • ${it.deviceName}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        '${it.decisionLabel}${it.selectedWarrantyLabel != null ? ' • ${it.selectedWarrantyLabel}' : ''}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatVnd(it.finalAmount),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          );
        }),

        if (q.status == 'PENDING_APPROVAL') ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F3FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFDDD6FE)),
            ),
            child: Text(
              'Đang chờ Admin / Quản lý duyệt trước khi gửi khách hàng'
              '${q.submittedByName != null && q.submittedByName!.isNotEmpty ? ' • Người lập: ${q.submittedByName}' : ''}.',
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF5B21B6),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],

        if (q.status == 'DRAFT' &&
            q.adminRejectionReason != null &&
            q.adminRejectionReason!.isNotEmpty) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Text(
              'Quản lý yêu cầu sửa${q.approvedByName != null ? ' (${q.approvedByName})' : ''}: ${q.adminRejectionReason}',
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF991B1B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],

        if (q.status == 'PENDING_APPROVAL' && isManagerOrAbove) ...[
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed:
                      _actionLoading ? null : () => _reviewApproval(q, true),
                  icon: const Icon(LucideIcons.check, size: 14),
                  label: const Text('Duyệt & Gửi khách'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFE11D48),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed:
                    _actionLoading ? null : () => _reviewApproval(q, false),
                child: const Text('Yêu cầu sửa'),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],

        if (q.status == 'DRAFT' ||
            q.status == 'PENDING_APPROVAL' ||
            q.status == 'SENT') ...[
          const SizedBox(height: 6),
          Row(
            children: [
              if (q.status == 'DRAFT')
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _navy,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _actionLoading ? null : () => _sendQuotation(q),
                    icon: const Icon(LucideIcons.send, size: 14),
                    label: Text(
                      isManagerOrAbove ? 'Gửi khách hàng' : 'Gửi quản lý duyệt',
                    ),
                  ),
                ),
              if (q.status == 'DRAFT') const SizedBox(width: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFE11D48),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: _actionLoading ? null : () => _cancelQuotation(q),
                child: const Text('Hủy báo giá'),
              ),
            ],
          ),
        ],

        if (q.paymentProofs.isNotEmpty) ...[
          const Divider(height: 16),
          const Text(
            'Chứng từ thanh toán từ khách:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          ...q.paymentProofs.map((proof) {
            final url = api.resolveUrl(proof.proofFileUrl);
            final isPending = proof.status == 'PENDING_VERIFY';
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.network(
                          url,
                          headers: mediaAuthHeaders(context, url),
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(LucideIcons.fileText, size: 24),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${formatVnd(proof.amount)} • ${proof.statusLabel}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (proof.note != null && proof.note!.isNotEmpty)
                              Text(
                                proof.note!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (isPending) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF059669),
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: _actionLoading
                                ? null
                                : () => _verifyProof(proof, true),
                            child: const Text('Xác nhận đã nhận tiền'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFE11D48),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: _actionLoading
                              ? null
                              : () => _verifyProof(proof, false),
                          child: const Text('Từ chối'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}

double _parseVndInput(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return double.tryParse(digits) ?? 0;
}

String _formatNumberDots(num value) {
  final rounded = value.round();
  if (rounded <= 0) return '';
  final digits = rounded.toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buf.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buf.write('.');
    }
  }
  return buf.toString();
}

class _VndInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(text: '');
    }
    final parsed = int.tryParse(digits) ?? 0;
    final formatted = _formatNumberDots(parsed);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _DraftLineRow {
  final TextEditingController descCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController priceCtrl;

  _DraftLineRow({
    String description = '',
    int quantity = 1,
    double unitPrice = 0,
  })  : descCtrl = TextEditingController(text: description),
        qtyCtrl = TextEditingController(text: quantity.toString()),
        priceCtrl = TextEditingController(
          text: unitPrice > 0 ? _formatNumberDots(unitPrice) : '',
        );

  int get quantity {
    final parsed = int.tryParse(qtyCtrl.text.trim()) ?? 0;
    return parsed < 0 ? 0 : parsed;
  }

  double get unitPrice => _parseVndInput(priceCtrl.text);

  double get lineTotal => quantity * unitPrice;

  bool get isBlank => descCtrl.text.trim().isEmpty && unitPrice <= 0;

  void dispose() {
    descCtrl.dispose();
    qtyCtrl.dispose();
    priceCtrl.dispose();
  }
}

class _DraftDeviceForm {
  final String repairOrderId;
  final String orderCode;
  final String deviceName;
  final TextEditingController errorsCtrl = TextEditingController();
  final List<_DraftLineRow> lines = [_DraftLineRow()];
  String selectedWarrantyCode = 'STANDARD_6M';
  double selectedWarrantyFee = 0;

  _DraftDeviceForm({
    required this.repairOrderId,
    required this.orderCode,
    required this.deviceName,
  });

  double get linesTotal =>
      lines.fold<double>(0, (sum, row) => sum + row.lineTotal);

  double get deviceTotal => linesTotal + selectedWarrantyFee;

  void dispose() {
    errorsCtrl.dispose();
    for (final l in lines) {
      l.dispose();
    }
  }
}

class StaffCreateQuotationSheet extends StatefulWidget {
  final RepairOrder order;

  const StaffCreateQuotationSheet({super.key, required this.order});

  @override
  State<StaffCreateQuotationSheet> createState() =>
      _StaffCreateQuotationSheetState();
}

class _StaffCreateQuotationSheetState extends State<StaffCreateQuotationSheet> {
  static const Color _navy = Color(0xFF143266);

  static const List<RepairPricingCatalogItemModel> _fallbackCatalog = [
    RepairPricingCatalogItemModel(
      id: 'fb-igbt',
      code: 'ERR-IGBT',
      name: 'Thay công suất IGBT / Module công suất',
      category: 'TECHNICAL_FAULT',
      defaultPrice: 1800000,
    ),
    RepairPricingCatalogItemModel(
      id: 'fb-relay',
      code: 'ERR-RELAY',
      name: 'Thay cụm Relay đóng ngắt AC',
      category: 'TECHNICAL_FAULT',
      defaultPrice: 950000,
    ),
    RepairPricingCatalogItemModel(
      id: 'fb-cap',
      code: 'ERR-CAP',
      name: 'Thay tụ nguồn DC Bus / lọc nguồn',
      category: 'PART',
      defaultPrice: 800000,
    ),
    RepairPricingCatalogItemModel(
      id: 'fb-board',
      code: 'ERR-BOARD',
      name: 'Sửa bo mạch điều khiển / nguồn phụ',
      category: 'TECHNICAL_FAULT',
      defaultPrice: 1200000,
    ),
    RepairPricingCatalogItemModel(
      id: 'fb-labor',
      code: 'LABOR-STD',
      name: 'Công kỹ thuật vệ sinh & kiểm tra tải xưởng',
      category: 'LABOR',
      defaultPrice: 500000,
    ),
  ];

  static const List<WarrantyOptionModel> _fallbackWarrantyPackages = [
    WarrantyOptionModel(
      code: 'STANDARD_6M',
      label: 'Bảo hành 6 tháng',
      description: 'Gói tiêu chuẩn',
      months: 6,
      fee: 0,
    ),
    WarrantyOptionModel(
      code: 'EXTENDED_12M',
      label: 'Bảo hành 1 năm',
      description: 'Bảo vệ toàn diện linh kiện',
      months: 12,
      fee: 500000,
    ),
  ];

  bool _loadingOrders = true;
  bool _submitting = false;
  String? _error;
  List<PendingQuotationOrderModel> _mergeCandidates = [];
  List<RepairPricingCatalogItemModel> _catalog = _fallbackCatalog;
  List<WarrantyOptionModel> _warrantyPackages = _fallbackWarrantyPackages;
  final Map<String, _DraftDeviceForm> _forms = {};

  double get _grandTotal =>
      _forms.values.fold<double>(0, (sum, f) => sum + f.deviceTotal);

  @override
  void initState() {
    super.initState();
    _forms[widget.order.id] = _DraftDeviceForm(
      repairOrderId: widget.order.id,
      orderCode: widget.order.orderNumber,
      deviceName: widget.order.deviceName,
    );
    _loadPendingOrders();
    _loadPricingCatalog();
    _loadWarrantyPackages();
  }

  Future<void> _loadWarrantyPackages() async {
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get('/api/v1/repair-pricing/warranty-packages');
      if (!mounted) return;
      final list = res is List
          ? res
              .whereType<Map<String, dynamic>>()
              .where((m) => m['isActive'] != false)
              .map(
                (m) => WarrantyOptionModel(
                  code: (m['code'] ?? '').toString(),
                  label: (m['label'] ?? '').toString(),
                  description: m['description']?.toString(),
                  months: (m['months'] as num?)?.toInt() ?? 6,
                  fee: (m['defaultFee'] as num?)?.toDouble() ?? 0,
                ),
              )
              .where((w) => w.code.isNotEmpty)
              .toList()
          : <WarrantyOptionModel>[];
      if (list.isNotEmpty) {
        setState(() {
          _warrantyPackages = list;
          for (final form in _forms.values) {
            final match = list.where((w) => w.code == form.selectedWarrantyCode);
            if (match.isEmpty) {
              form.selectedWarrantyCode = list.first.code;
              form.selectedWarrantyFee = list.first.fee;
            }
          }
        });
      }
    } catch (_) {
      // Giữ danh sách gói bảo hành mặc định
    }
  }

  @override
  void dispose() {
    for (final f in _forms.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPricingCatalog() async {
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get('/api/v1/repair-pricing/catalog');
      if (!mounted) return;
      final items = res is List
          ? res
              .whereType<Map<String, dynamic>>()
              .map(RepairPricingCatalogItemModel.fromJson)
              .where((item) => item.isActive)
              .toList()
          : <RepairPricingCatalogItemModel>[];
      if (items.isNotEmpty) {
        setState(() => _catalog = items);
      }
    } catch (_) {
      // Giữ danh mục mặc định nếu chưa tải được bảng giá
    }
  }

  void _applyCatalogItemToForm(
    _DraftDeviceForm form,
    RepairPricingCatalogItemModel item,
  ) {
    setState(() {
      if (form.lines.length == 1 && form.lines.first.isBlank) {
        form.lines.first.descCtrl.text = item.name;
        form.lines.first.qtyCtrl.text = '1';
        form.lines.first.priceCtrl.text =
            item.defaultPrice > 0 ? _formatNumberDots(item.defaultPrice) : '';
      } else {
        form.lines.add(
          _DraftLineRow(
            description: item.name,
            quantity: 1,
            unitPrice: item.defaultPrice,
          ),
        );
      }

      if (item.category == 'TECHNICAL_FAULT') {
        final existing = form.errorsCtrl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (!existing.any((e) => e.toLowerCase() == item.name.toLowerCase())) {
          existing.add(item.name);
          form.errorsCtrl.text = existing.join(', ');
        }
      }
    });
  }

  Future<void> _openCatalogPicker(_DraftDeviceForm form) async {
    final searchCtrl = TextEditingController();
    String selectedCategory = 'ALL';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final kw = searchCtrl.text.trim().toLowerCase();
            final filtered = _catalog.where((item) {
              if (selectedCategory != 'ALL' &&
                  item.category != selectedCategory) {
                return false;
              }
              if (kw.isEmpty) return true;
              return item.name.toLowerCase().contains(kw) ||
                  item.code.toLowerCase().contains(kw) ||
                  (item.description?.toLowerCase().contains(kw) ?? false);
            }).toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.82,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.listChecks,
                            size: 19, color: _navy),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Chọn nhanh từ Bảng giá sửa chữa',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                'Áp dụng cho ${form.orderCode} • ${form.deviceName}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetCtx),
                          icon: const Icon(LucideIcons.x, size: 19),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setModalState(() {}),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(LucideIcons.search, size: 16),
                        hintText: 'Tìm lỗi kỹ thuật, linh kiện, công sửa...',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        for (final cat in const [
                          ('ALL', 'Tất cả'),
                          ('TECHNICAL_FAULT', 'Lỗi kỹ thuật'),
                          ('PART', 'Linh kiện'),
                          ('LABOR', 'Công kỹ thuật'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                cat.$2,
                                style: const TextStyle(fontSize: 12),
                              ),
                              selected: selectedCategory == cat.$1,
                              onSelected: (_) =>
                                  setModalState(() => selectedCategory = cat.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 12),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'Không tìm thấy hạng mục phù hợp.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final item = filtered[idx];
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  _applyCatalogItemToForm(form, item);
                                  Navigator.pop(sheetCtx);
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${item.categoryLabel}${item.powerTier != null && item.powerTier != 'ALL' ? ' • ${item.powerTier}' : ''}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF64748B),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            formatVnd(item.defaultPrice),
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: _navy,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            '+ Chọn',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF2563EB),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    searchCtrl.dispose();
  }

  Future<void> _loadPendingOrders() async {
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get(
        '/api/v1/repair-quotations/pending-orders',
        queryParameters: {'customerId': widget.order.customerId},
      );
      if (!mounted) return;
      final list = res is List
          ? res
              .whereType<Map<String, dynamic>>()
              .map(PendingQuotationOrderModel.fromJson)
              .where((o) => o.id != widget.order.id)
              .toList()
          : <PendingQuotationOrderModel>[];
      setState(() {
        _mergeCandidates = list;
        _loadingOrders = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingOrders = false);
    }
  }

  void _toggleMergeOrder(PendingQuotationOrderModel ord, bool selected) {
    setState(() {
      if (selected) {
        _forms.putIfAbsent(
          ord.id,
          () => _DraftDeviceForm(
            repairOrderId: ord.id,
            orderCode: ord.orderCode,
            deviceName: ord.deviceName,
          ),
        );
      } else {
        final removed = _forms.remove(ord.id);
        removed?.dispose();
      }
    });
  }

  Future<void> _submit({required bool sendImmediately}) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final itemsPayload = <Map<String, dynamic>>[];
      for (final form in _forms.values) {
        final lineItems = form.lines
            .where((l) => l.descCtrl.text.trim().isNotEmpty)
            .map((l) => {
                  'description': l.descCtrl.text.trim(),
                  'quantity': l.quantity > 0 ? l.quantity : 1,
                  'unitPrice': l.unitPrice,
                })
            .toList();
        if (lineItems.isEmpty) {
          throw ApiException(
            400,
            'Vui lòng nhập ít nhất 1 hạng mục chi phí cho ${form.orderCode}.',
          );
        }

        final errors = form.errorsCtrl.text
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .map((s) => {'label': s, 'severity': 'HIGH'})
            .toList();

        final selectedPkg = _warrantyPackages.firstWhere(
          (w) => w.code == form.selectedWarrantyCode,
          orElse: () => _warrantyPackages.first,
        );
        final warrantyOptions = <Map<String, dynamic>>[
          {
            'code': selectedPkg.code,
            'label': selectedPkg.label,
            'description': selectedPkg.description ?? '',
            'months': selectedPkg.months,
            'fee': form.selectedWarrantyFee,
          },
        ];

        itemsPayload.add({
          'repairOrderId': form.repairOrderId,
          'diagnosedErrors': errors,
          'lineItems': lineItems,
          'warrantyOptions': warrantyOptions,
        });
      }

      final api = context.read<AuthProvider>().api;
      final res = await api.post(
        '/api/v1/repair-quotations',
        body: {
          'customerId': widget.order.customerId,
          'title': _forms.length > 1
              ? 'Báo giá sửa chữa ${_forms.length} thiết bị'
              : 'Báo giá sửa chữa ${widget.order.orderNumber}',
          'sendImmediately': sendImmediately,
          'items': itemsPayload,
        },
      );
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        Navigator.pop(context, RepairQuotationModel.fromJson(res));
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Tạo báo giá thất bại. Vui lòng thử lại.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.of(context).size.height;
    final auth = context.watch<AuthProvider>();
    final isManagerOrAbove = auth.can(AppPermission.approveRepairQuotations);
    return Container(
      constraints: BoxConstraints(maxHeight: screenH * 0.92),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
            child: Row(
              children: [
                const Icon(LucideIcons.filePlus2, size: 20, color: _navy),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Lập báo giá (${_forms.length} thiết bị)',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, size: 20),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_error != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1F2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFBE123C),
                        ),
                      ),
                    ),
                  ],

                  if (!isManagerOrAbove) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F3FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFDDD6FE)),
                      ),
                      child: const Text(
                        'Báo giá do nhân viên lập sẽ được gửi tới Admin / Quản lý duyệt trước khi gửi chính thức cho khách hàng.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF5B21B6),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],

                  if (!_loadingOrders && _mergeCandidates.isNotEmpty) ...[
                    const Text(
                      'GHÉP ĐƠN KHÁC CỦA CÙNG KHÁCH HÀNG (NẾU CÓ):',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ..._mergeCandidates.map((cand) {
                      final checked = _forms.containsKey(cand.id);
                      return CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: checked,
                        onChanged: (v) => _toggleMergeOrder(cand, v == true),
                        title: Text(
                          '${cand.orderCode} • ${cand.deviceName}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          cand.statusLabel,
                          style: const TextStyle(fontSize: 11),
                        ),
                      );
                    }),
                    const Divider(height: 20),
                  ],

                  ..._forms.values.map((form) => _buildDeviceFormCard(form)),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tổng cộng (${_forms.length} thiết bị):',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                      ),
                    ),
                    Text(
                      formatVnd(_grandTotal),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: _navy,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _submitting
                            ? null
                            : () => _submit(sendImmediately: false),
                        child: const Text('Lưu nháp'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _navy,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _submitting
                            ? null
                            : () => _submit(sendImmediately: true),
                        icon: const Icon(LucideIcons.send, size: 15),
                        label: Text(
                          _submitting
                              ? 'Đang gửi...'
                              : isManagerOrAbove
                                  ? 'Tạo & Gửi khách ngay'
                                  : 'Tạo & Gửi QL duyệt',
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

  Widget _buildDeviceFormCard(_DraftDeviceForm form) {
    final quickItems = _catalog.take(5).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${form.orderCode} • ${form.deviceName}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  formatVnd(form.deviceTotal),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: form.errorsCtrl,
            decoration: const InputDecoration(
              labelText: 'Lỗi chẩn đoán (cách nhau bởi dấu phẩy)',
              hintText: 'VD: Hỏng IGBT, Cháy relay đóng ngắt',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Hạng mục chi phí sửa chữa:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF2563EB),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => _openCatalogPicker(form),
                icon: const Icon(LucideIcons.listChecks, size: 15),
                label: const Text(
                  'Chọn từ bảng giá',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (quickItems.isNotEmpty) ...[
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: quickItems.map((item) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: const Color(0xFFF1F5F9),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      label: Text(
                        '+ ${item.name} (${formatVnd(item.defaultPrice)})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      onPressed: () => _applyCatalogItemToForm(form, item),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          const SizedBox(height: 8),
          ...List.generate(form.lines.length, (idx) {
            final row = form.lines[idx];
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Hạng mục #${idx + 1}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Thành tiền: ${formatVnd(row.lineTotal)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: row.lineTotal > 0
                              ? _navy
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                      if (form.lines.length > 1) ...[
                        const SizedBox(width: 4),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => setState(() {
                            final removed = form.lines.removeAt(idx);
                            removed.dispose();
                          }),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              LucideIcons.trash2,
                              size: 15,
                              color: Color(0xFFE11D48),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: row.descCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Tên hạng mục / linh kiện / công sửa',
                      hintText: 'VD: Thay Module IGBT, Công kiểm tra tải...',
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: row.qtyCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Số lượng (SL)',
                            hintText: '1',
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 6,
                        child: TextField(
                          controller: row.priceCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [_VndInputFormatter()],
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Đơn giá (VNĐ)',
                            hintText: 'VD: 1.500.000',
                            suffixText: 'đ',
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          const Text(
            'Gói bảo hành (chọn 1)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _warrantyPackages.map((pkg) {
              final feeText = pkg.fee > 0 ? '+${formatVnd(pkg.fee)}' : 'Miễn phí';
              return ChoiceChip(
                label: Text(
                  '${pkg.label} ($feeText)',
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: form.selectedWarrantyCode == pkg.code,
                onSelected: (_) => setState(() {
                  form.selectedWarrantyCode = pkg.code;
                  form.selectedWarrantyFee = pkg.fee;
                }),
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              TextButton.icon(
                onPressed: () =>
                    setState(() => form.lines.add(_DraftLineRow())),
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text('Thêm hạng mục'),
              ),
              const Spacer(),
              Text(
                'Tạm tính máy: ${formatVnd(form.deviceTotal)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

