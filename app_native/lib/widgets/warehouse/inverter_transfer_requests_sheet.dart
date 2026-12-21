import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/inverter.dart';
import '../../models/inverter_transfer_request.dart';
import '../../theme/app_colors.dart';
import '../../utils/auth_provider.dart';
import '../../utils/backend_data_provider.dart';
import '../modal_top_bar.dart';

class InverterTransferRequestsSheet extends StatefulWidget {
  const InverterTransferRequestsSheet({super.key});

  @override
  State<InverterTransferRequestsSheet> createState() =>
      _InverterTransferRequestsSheetState();
}

class _InverterTransferRequestsSheetState
    extends State<InverterTransferRequestsSheet> {
  String _filter = 'ALL';
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BackendDataProvider>().loadInverterTransferRequests();
    });
  }

  Future<void> _showReviewDialog(
    InverterTransferRequest req, {
    required bool approve,
  }) async {
    final locCtrl = TextEditingController(text: req.targetLocation ?? '');
    final noteCtrl = TextEditingController();
    String condition = req.conditionStatus;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            approve
                ? 'Chấp nhận chuyển qua Kho'
                : 'Từ chối yêu cầu chuyển kho',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${req.orderCode} — ${req.inverterName}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (req.serialNumber != null && req.serialNumber!.isNotEmpty)
                  Text('S/N: ${req.serialNumber}'),
                const SizedBox(height: 12),
                if (approve) ...[
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Vị trí lưu kho (Kệ / Ngăn)',
                      hintText: 'VD: KHO-BT1',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: condition,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tình trạng biến tần',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'REPAIRED', child: Text('Đã sửa chữa')),
                      DropdownMenuItem(value: 'LIKENEW', child: Text('Likenew')),
                      DropdownMenuItem(value: 'NEW', child: Text('Mới 100%')),
                      DropdownMenuItem(value: 'USED', child: Text('Đã qua sử dụng')),
                      DropdownMenuItem(value: 'FAULTY', child: Text('Đang lỗi')),
                      DropdownMenuItem(value: 'SCRAP', child: Text('Xác máy')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => condition = v);
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: approve ? 'Ghi chú duyệt' : 'Lý do từ chối',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: approve ? const Color(0xFF16A34A) : AppColors.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(approve ? 'Chấp nhận nhập kho' : 'Xác nhận từ chối'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _processing = true);
    try {
      final backend = context.read<BackendDataProvider>();
      if (approve) {
        final res = await backend.approveInverterTransferRequest(
          req.id,
          targetLocation: locCtrl.text,
          conditionStatus: condition,
          reviewNote: noteCtrl.text,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã chuyển biến tần vào kho! QR: ${res.createdInverterQrCode ?? 'đã cấp'}',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        await backend.rejectInverterTransferRequest(
          req.id,
          reviewNote: noteCtrl.text,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã từ chối yêu cầu chuyển kho')),
        );
      }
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
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backend = context.watch<BackendDataProvider>();
    final isAdmin = context.watch<AuthProvider>().isAdminOrAbove;
    final all = backend.inverterTransferRequests;
    final pendingCount = all.where((r) => r.isPending).length;
    final filtered = _filter == 'ALL'
        ? all
        : all.where((r) => r.status == _filter).toList();

    return Material(
      color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const ModalTopBar(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.swap_horiz_rounded,
                      color: Color(0xFFD97706),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Yêu cầu chuyển qua Kho Biến Tần ($pendingCount chờ duyệt)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _chip('Tất cả (${all.length})', 'ALL'),
                    const SizedBox(width: 6),
                    _chip('Chờ duyệt ($pendingCount)', 'PENDING'),
                    const SizedBox(width: 6),
                    _chip('Đã duyệt', 'APPROVED'),
                    const SizedBox(width: 6),
                    _chip('Từ chối', 'REJECTED'),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              Flexible(
                child: filtered.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Chưa có yêu cầu chuyển kho nào.',
                          style: TextStyle(color: Color(0xFF64748B)),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, idx) {
                          final req = filtered[idx];
                          final badgeColor = req.isPending
                              ? const Color(0xFFD97706)
                              : req.isApproved
                              ? const Color(0xFF16A34A)
                              : AppColors.error;
                          final badgeText = req.isPending
                              ? 'Chờ Admin duyệt'
                              : req.isApproved
                              ? 'Đã nhập kho'
                              : 'Đã từ chối';

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.backgroundDark
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: req.isPending
                                    ? const Color(0xFFF59E0B)
                                    : (isDark
                                          ? AppColors.borderDark
                                          : AppColors.borderLight),
                                width: req.isPending ? 1.5 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${req.orderCode} · ${req.inverterName}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: badgeColor.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        badgeText,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: badgeColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                if (req.customerName != null &&
                                    req.customerName!.isNotEmpty)
                                  Text(
                                    'Khách hàng: ${req.customerName}'
                                    '${req.customerPhone != null && req.customerPhone!.isNotEmpty ? ' (${req.customerPhone})' : ''}'
                                    '${req.receivedDate != null && req.receivedDate!.isNotEmpty ? ' · Nhận: ${req.receivedDate}' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                Text(
                                  'Người yêu cầu: ${req.requestedByName}'
                                  '${req.requestedAt != null ? ' · ${DateFormat('dd/MM HH:mm').format(req.requestedAt!.toLocal())}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                if (req.serialNumber != null &&
                                    req.serialNumber!.isNotEmpty)
                                  Text(
                                    'S/N: ${req.serialNumber} · ${InverterItem.conditionLabel(req.conditionStatus)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                if (req.reason != null && req.reason!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Lý do: ${req.reason}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                if (req.createdInverterQrCode != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Mã QR kho: ${req.createdInverterQrCode}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0284C7),
                                      ),
                                    ),
                                  ),
                                if (req.isPending && isAdmin) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppColors.error,
                                          ),
                                          onPressed: _processing
                                              ? null
                                              : () => _showReviewDialog(
                                                  req,
                                                  approve: false,
                                                ),
                                          child: const Text('Từ chối'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 2,
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xFF16A34A),
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: _processing
                                              ? null
                                              : () => _showReviewDialog(
                                                  req,
                                                  approve: true,
                                                ),
                                          icon: const Icon(Icons.check, size: 16),
                                          label: const Text(
                                            'Chấp nhận chuyển kho',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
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

  Widget _chip(String label, String value) {
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => setState(() => _filter = value),
      visualDensity: VisualDensity.compact,
    );
  }
}
