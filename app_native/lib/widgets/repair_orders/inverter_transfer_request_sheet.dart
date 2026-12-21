import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/inverter_transfer_request.dart';
import '../../models/repair_order.dart';
import '../../theme/app_colors.dart';
import '../../utils/auth_provider.dart';
import '../../utils/backend_data_provider.dart';
import '../modal_top_bar.dart';

class OrderInverterTransferCard extends StatefulWidget {
  final RepairOrder order;
  final VoidCallback? onUpdated;

  const OrderInverterTransferCard({
    super.key,
    required this.order,
    this.onUpdated,
  });

  @override
  State<OrderInverterTransferCard> createState() =>
      _OrderInverterTransferCardState();
}

class _OrderInverterTransferCardState extends State<OrderInverterTransferCard> {
  InverterTransferRequest? _req;
  bool _loading = true;
  bool _reviewing = false;

  @override
  void initState() {
    super.initState();
    _loadLatest();
  }

  @override
  void didUpdateWidget(covariant OrderInverterTransferCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order.id != widget.order.id) {
      _loadLatest();
    }
  }

  Future<void> _loadLatest() async {
    setState(() => _loading = true);
    try {
      final latest = await context
          .read<BackendDataProvider>()
          .getLatestTransferRequestByOrder(widget.order.id);
      if (mounted) setState(() => _req = latest);
    } catch (_) {
      if (mounted) setState(() => _req = null);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreateSheet() async {
    final created = await showModalBottomSheet<InverterTransferRequest>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => InverterTransferRequestSheet(order: widget.order),
    );
    if (created != null && mounted) {
      setState(() => _req = created);
      widget.onUpdated?.call();
    }
  }

  Future<void> _quickReview({required bool approve}) async {
    final req = _req;
    if (req == null) return;
    final noteCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          approve ? 'Chấp nhận chuyển vào Kho' : 'Từ chối chuyển kho',
        ),
        content: TextField(
          controller: noteCtrl,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: approve ? 'Ghi chú duyệt (tùy chọn)' : 'Lý do từ chối',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  approve ? const Color(0xFF16A34A) : AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(approve ? 'Chấp nhận' : 'Từ chối'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _reviewing = true);
    try {
      final backend = context.read<BackendDataProvider>();
      final updated = approve
          ? await backend.approveInverterTransferRequest(
              req.id,
              reviewNote: noteCtrl.text,
            )
          : await backend.rejectInverterTransferRequest(
              req.id,
              reviewNote: noteCtrl.text,
            );
      if (!mounted) return;
      setState(() => _req = updated);
      widget.onUpdated?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? 'Đã chấp nhận chuyển biến tần vào Kho (QR: ${updated.createdInverterQrCode ?? 'đã tạo'})'
                : 'Đã từ chối yêu cầu chuyển kho',
          ),
          backgroundColor: approve ? AppColors.success : AppColors.warning,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi: ${e.toString().replaceFirst("Exception: ", "")}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.order.status == RepairOrderStatus.cancelled) {
      return const SizedBox.shrink();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAdmin = context.watch<AuthProvider>().isAdminOrAbove;
    final req = _req;

    final Color borderColor = req?.isApproved == true
        ? const Color(0xFF86EFAC)
        : req?.isPending == true
        ? const Color(0xFFF59E0B)
        : (isDark ? AppColors.borderDark : const Color(0xFFCBD5E1));
    final Color bgColor = isDark
        ? AppColors.surfaceDark
        : (req?.isApproved == true
              ? const Color(0xFFF0FDF4)
              : req?.isPending == true
              ? const Color(0xFFFFFBEB)
              : const Color(0xFFF8FAFC));

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: req?.isPending == true ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.electric_bolt_rounded,
                color: Color(0xFF0284C7),
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Chuyển qua Kho Biến Tần',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
              if (req?.isApproved == true)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Đã vào kho',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF15803D),
                    ),
                  ),
                )
              else if (req?.isPending == true)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Chờ Admin duyệt',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _loading
                ? 'Đang kiểm tra trạng thái chuyển kho...'
                : req?.isApproved == true
                ? 'Biến tần đã nhập Kho (QR: ${req!.createdInverterQrCode ?? 'đã cấp'}${req.targetLocation != null ? ', Vị trí: ${req.targetLocation}' : ''}).'
                : req?.isPending == true
                ? 'Yêu cầu bởi ${req!.requestedByName} — đang chờ Admin chấp nhận.'
                : req?.isRejected == true
                ? 'Yêu cầu trước bị từ chối${req!.reviewNote != null ? ': "${req.reviewNote}"' : ''}. Bạn có thể gửi lại.'
                : 'Nhân viên tạo yêu cầu chuyển biến tần qua Kho Biến Tần để Admin duyệt.',
            style: TextStyle(
              fontSize: 12,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
          ),
          const SizedBox(height: 10),
          if (req?.isPending == true && isAdmin)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    onPressed: _reviewing
                        ? null
                        : () => _quickReview(approve: false),
                    child: const Text('Từ chối'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _reviewing
                        ? null
                        : () => _quickReview(approve: true),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text(
                      'Chấp nhận chuyển kho',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            )
          else if (req == null || req.isRejected)
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                key: const ValueKey('btn-request-inverter-transfer'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                ),
                onPressed: _loading ? null : _openCreateSheet,
                icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                label: const Text('Yêu cầu chuyển qua kho'),
              ),
            ),
        ],
      ),
    );
  }
}

class InverterTransferRequestSheet extends StatefulWidget {
  final RepairOrder order;

  const InverterTransferRequestSheet({super.key, required this.order});

  @override
  State<InverterTransferRequestSheet> createState() =>
      _InverterTransferRequestSheetState();
}

class _InverterTransferRequestSheetState
    extends State<InverterTransferRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _powerCtrl;
  late final TextEditingController _serialCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _reasonCtrl;
  late final TextEditingController _noteCtrl;

  String _conditionStatus = 'REPAIRED';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final primary =
        widget.order.devices.isNotEmpty ? widget.order.devices.first : null;
    _nameCtrl = TextEditingController(
      text: primary?.deviceName ?? widget.order.deviceName,
    );
    _brandCtrl = TextEditingController();
    _modelCtrl = TextEditingController(text: primary?.deviceType ?? '');
    _powerCtrl = TextEditingController();
    _serialCtrl = TextEditingController(
      text: primary?.serialNumber ?? widget.order.serialNumber ?? '',
    );
    _locationCtrl = TextEditingController();
    _reasonCtrl = TextEditingController();
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _modelCtrl.dispose();
    _powerCtrl.dispose();
    _serialCtrl.dispose();
    _locationCtrl.dispose();
    _reasonCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final created = await context
          .read<BackendDataProvider>()
          .createInverterTransferRequest(
            repairOrderId: widget.order.id,
            inverterName: _nameCtrl.text,
            brand: _brandCtrl.text,
            model: _modelCtrl.text,
            powerRating: _powerCtrl.text,
            serialNumber: _serialCtrl.text,
            conditionStatus: _conditionStatus,
            targetLocation: _locationCtrl.text,
            reason: _reasonCtrl.text,
            note: _noteCtrl.text,
          );
      if (!mounted) return;
      Navigator.pop(context, created);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã gửi yêu cầu chuyển kho! Admin sẽ nhận thông báo để duyệt.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi: ${e.toString().replaceFirst("Exception: ", "")}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Material(
      color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + bottomInset),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ModalTopBar(),
                  const SizedBox(height: 6),
                  Text(
                    'Yêu cầu chuyển kho — ${widget.order.orderNumber}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Đơn ${widget.order.orderNumber} · KH: ${widget.order.customerName} — Thông tin đơn hàng, khách hàng và ngày nhận sẽ tự ánh xạ sang Kho Biến Tần khi Admin duyệt.',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Tên biến tần *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Vui lòng nhập tên biến tần'
                                : null,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _brandCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Hãng',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _powerCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Công suất',
                                    hintText: '7.5kW',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _serialCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Số Serial (S/N — Bắt buộc) *',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Số Serial (S/N) không được để trống'
                                : null,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _conditionStatus,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Tình trạng',
                                    border: OutlineInputBorder(),
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'REPAIRED',
                                      child: Text(
                                        'Đã sửa chữa',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'LIKENEW',
                                      child: Text(
                                        'Likenew',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'NEW',
                                      child: Text(
                                        'Mới 100%',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'USED',
                                      child: Text(
                                        'Đã sử dụng',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'FAULTY',
                                      child: Text(
                                        'Đang lỗi',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'SCRAP',
                                      child: Text(
                                        'Xác máy',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _conditionStatus = v);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _locationCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Vị trí dự kiến',
                                    hintText: 'KHO-BT1',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _reasonCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Lý do chuyển qua kho *',
                              hintText: 'Khách thanh lý, lưu kho dự phòng...',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Vui lòng nhập lý do chuyển kho'
                                : null,
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _noteCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Ghi chú kỹ thuật',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed:
                              _submitting ? null : () => Navigator.pop(context),
                          child: const Text('Hủy'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: _submitting ? null : _submit,
                          icon: _submitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 17),
                          label: const Text(
                            'Gửi Admin duyệt',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
