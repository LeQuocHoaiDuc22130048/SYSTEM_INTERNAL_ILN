import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../models/app_permission.dart';
import '../../models/inverter.dart';
import '../../theme/app_colors.dart';
import '../../utils/auth_provider.dart';
import '../../utils/backend_data_provider.dart';
import '../modal_top_bar.dart';
import 'inverter_form_sheet.dart';

class InverterDetailSheet extends StatefulWidget {
  final InverterItem inverter;

  const InverterDetailSheet({super.key, required this.inverter});

  @override
  State<InverterDetailSheet> createState() => _InverterDetailSheetState();
}

class _InverterDetailSheetState extends State<InverterDetailSheet> {
  late InverterItem _inverter;
  List<InverterHistoryItem> _history = [];
  bool _loadingHistory = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _inverter = widget.inverter;
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _loadingHistory = true);
    try {
      final list = await context.read<BackendDataProvider>().getInverterHistory(
        _inverter.id,
      );
      if (mounted) setState(() => _history = list);
    } catch (_) {
      // ignore
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  Future<void> _refreshInverter() async {
    final backend = context.read<BackendDataProvider>();
    await backend.loadInverters();
    final updated = backend.inverters.cast<InverterItem?>().firstWhere(
      (i) => i?.id == _inverter.id,
      orElse: () => null,
    );
    if (mounted && updated != null) {
      setState(() => _inverter = updated);
    }
    await _loadHistory();
  }

  Future<void> _showCheckoutDialog() async {
    final purposeCtrl = TextEditingController();
    final customerCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xuất / Cho mượn biến tần'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: purposeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Mục đích xuất kho *',
                  hintText: 'Cho khách mượn dự phòng, giao khách...',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: customerCtrl,
                decoration: const InputDecoration(
                  labelText: 'Khách hàng / Dự án',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Ghi chú'),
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận xuất'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<BackendDataProvider>().checkoutInverter(
        _inverter.id,
        purpose: purposeCtrl.text.trim().isEmpty
            ? 'Xuất biến tần từ kho'
            : purposeCtrl.text.trim(),
        customerOrProject: customerCtrl.text,
        note: noteCtrl.text,
      );
      await _refreshInverter();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xuất biến tần khỏi kho')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showReturnDialog() async {
    final locationCtrl = TextEditingController(
      text: _inverter.currentLocationCode ?? _inverter.location ?? '',
    );
    final noteCtrl = TextEditingController();
    String condition = _inverter.conditionStatus;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nhận trả biến tần về kho'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: condition,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tình trạng trả'),
                  items: const [
                    DropdownMenuItem(value: 'NEW', child: Text('Mới 100%')),
                    DropdownMenuItem(value: 'LIKENEW', child: Text('Likenew')),
                    DropdownMenuItem(value: 'REPAIRED', child: Text('Đã sửa chữa')),
                    DropdownMenuItem(value: 'USED', child: Text('Đã qua sử dụng')),
                    DropdownMenuItem(value: 'FAULTY', child: Text('Đang lỗi')),
                    DropdownMenuItem(value: 'SCRAP', child: Text('Xác máy')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => condition = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: const InputDecoration(labelText: 'Vị trí xếp kho'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Ghi chú'),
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Xác nhận trả kho'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<BackendDataProvider>().returnInverter(
        _inverter.id,
        conditionStatus: condition,
        location: locationCtrl.text,
        notes: noteCtrl.text,
      );
      await _refreshInverter();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã nhận trả biến tần về kho')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteInverter() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa biến tần'),
        content: Text('Xác nhận xóa "${_inverter.name}" (${_inverter.qrCode}) khỏi kho?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<BackendDataProvider>().deleteInverter(_inverter.id);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa biến tần khỏi kho')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final canManage =
        auth.can(AppPermission.manageWarehouse) || auth.can(AppPermission.updateBoards);
    final canCheckout =
        auth.can(AppPermission.checkoutBoards) || auth.can(AppPermission.manageWarehouse);
    final canReturn =
        auth.can(AppPermission.returnBoards) || auth.can(AppPermission.manageWarehouse);
    final statusColor = InverterItem.statusColor(_inverter.status);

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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const ModalTopBar(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  InverterItem.statusLabel(_inverter.status),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                              if (_inverter.sourceOrderCode != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Từ đơn ${_inverter.sourceOrderCode}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF6D28D9),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _inverter.name,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canManage)
                      IconButton(
                        tooltip: 'Sửa',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: _busy
                            ? null
                            : () async {
                                final res = await showModalBottomSheet<List<InverterItem>>(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (_) => InverterFormSheet(
                                    editingInverter: _inverter,
                                  ),
                                );
                                if (res != null && res.isNotEmpty && mounted) {
                                  setState(() => _inverter = res.first);
                                }
                              },
                      ),
                    if (canManage && _inverter.status != 'CHECKED_OUT')
                      IconButton(
                        tooltip: 'Xóa',
                        icon: const Icon(Icons.delete_outline, color: AppColors.error),
                        onPressed: _busy ? null : _deleteInverter,
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // QR Card
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.backgroundDark
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark ? AppColors.borderDark : AppColors.borderLight,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: QrImageView(
                                data: _inverter.qrCode,
                                size: 92,
                                version: QrVersions.auto,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'MÃ QR BIẾN TẦN',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _inverter.qrCode,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0284C7),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      Clipboard.setData(
                                        ClipboardData(text: _inverter.qrCode),
                                      );
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Đã sao chép mã QR: ${_inverter.qrCode}',
                                          ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.copy, size: 15),
                                    label: const Text('Sao chép mã'),
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Active checkout info
                      if (_inverter.activeCheckoutInfo != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            border: Border.all(color: const Color(0xFFFDBA74)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Đang xuất cho: ${_inverter.activeCheckoutInfo!.takenByName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF9A3412),
                                ),
                              ),
                              if (_inverter.activeCheckoutInfo!.purpose != null)
                                Text('Mục đích: ${_inverter.activeCheckoutInfo!.purpose}'),
                              if (_inverter.activeCheckoutInfo!.customerOrProject != null)
                                Text(
                                  'Khách / Dự án: ${_inverter.activeCheckoutInfo!.customerOrProject}',
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Mapped Order / Customer / Received Date
                      if (_inverter.sourceOrderCode != null ||
                          _inverter.customerName != null ||
                          _inverter.customerPhone != null ||
                          _inverter.receivedDate != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.backgroundDark
                                : const Color(0xFFF5F3FF),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.borderDark
                                  : const Color(0xFFDDD6FE),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Thông tin Đơn hàng, Khách hàng & Ngày nhận',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF5B21B6),
                                ),
                              ),
                              const SizedBox(height: 6),
                              _InfoRow(
                                'Mã đơn hàng',
                                _inverter.sourceOrderCode ?? '—',
                              ),
                              _InfoRow(
                                'Khách hàng',
                                _inverter.customerName ?? '—',
                              ),
                              if (_inverter.customerPhone != null &&
                                  _inverter.customerPhone!.isNotEmpty)
                                _InfoRow('SĐT khách', _inverter.customerPhone!),
                              _InfoRow(
                                'Ngày nhận',
                                _inverter.receivedDate != null
                                    ? (DateTime.tryParse(
                                                _inverter.receivedDate!,
                                              ) !=
                                              null
                                          ? DateFormat('dd/MM/yyyy').format(
                                              DateTime.parse(
                                                _inverter.receivedDate!,
                                              ),
                                            )
                                          : _inverter.receivedDate!)
                                    : '—',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Specs
                      _InfoRow('Hãng sản xuất', _inverter.brand ?? '—'),
                      _InfoRow('Công suất', _inverter.powerRating ?? '—'),
                      _InfoRow('Điện áp', _inverter.voltageSpec ?? '—'),
                      _InfoRow('Số Serial (S/N)', _inverter.serialNumber ?? '—'),
                      _InfoRow(
                        'Tình trạng',
                        InverterItem.conditionLabel(_inverter.conditionStatus),
                      ),
                      _InfoRow('Vị trí kho', _inverter.displayLocation),
                      if (_inverter.description != null &&
                          _inverter.description!.isNotEmpty)
                        _InfoRow('Mô tả', _inverter.description!),
                      if (_inverter.note != null && _inverter.note!.isNotEmpty)
                        _InfoRow('Ghi chú', _inverter.note!),

                      const SizedBox(height: 16),
                      Text(
                        'Lịch sử xuất / trả (${_history.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_loadingHistory)
                        const Center(child: CircularProgressIndicator())
                      else if (_history.isEmpty)
                        const Text(
                          'Chưa có lịch sử xuất / trả.',
                          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                        )
                      else
                        ..._history.map(
                          (h) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: isDark
                                    ? AppColors.borderDark
                                    : AppColors.borderLight,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        h.takenByName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      h.checkoutStatus == 'OPEN'
                                          ? 'Đang mượn'
                                          : 'Đã trả',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: h.checkoutStatus == 'OPEN'
                                            ? const Color(0xFFEA580C)
                                            : const Color(0xFF16A34A),
                                      ),
                                    ),
                                  ],
                                ),
                                if (h.purpose != null)
                                  Text(
                                    h.purpose!,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                if (h.takenAt != null)
                                  Text(
                                    'Xuất: ${DateFormat('dd/MM/yyyy HH:mm').format(h.takenAt!.toLocal())}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Row(
                  children: [
                    if (_inverter.status == 'AVAILABLE' && canCheckout)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _busy ? null : _showCheckoutDialog,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFEA580C),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.outbox_rounded, size: 18),
                          label: const Text('Xuất / Cho mượn'),
                        ),
                      ),
                    if (_inverter.status == 'CHECKED_OUT' && canReturn)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _busy ? null : _showReturnDialog,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.assignment_return_rounded, size: 18),
                          label: const Text('Nhận trả về kho'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
