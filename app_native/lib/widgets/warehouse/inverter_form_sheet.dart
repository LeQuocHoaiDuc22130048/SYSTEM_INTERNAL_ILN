import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/inverter.dart';
import '../../screens/customer_picker_sheet.dart';
import '../../theme/app_colors.dart';
import '../../utils/backend_data_provider.dart';
import '../modal_top_bar.dart';

class InverterFormSheet extends StatefulWidget {
  final InverterItem? editingInverter;

  const InverterFormSheet({super.key, this.editingInverter});

  @override
  State<InverterFormSheet> createState() => _InverterFormSheetState();
}

class _InverterFormSheetState extends State<InverterFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _serialCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _powerCtrl;
  late final TextEditingController _voltageCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _orderCodeCtrl;
  late final TextEditingController _receivedDateCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _noteCtrl;

  String? _selectedCustomerId;
  String? _selectedCustomerName;
  String? _selectedCustomerPhone;
  bool _customerCleared = false;

  String _conditionStatus = 'LIKENEW';
  String _status = 'AVAILABLE';
  bool _saving = false;

  static const _conditions = [
    ('NEW', 'Mới 100%'),
    ('LIKENEW', 'Likenew'),
    ('REPAIRED', 'Đã sửa chữa'),
    ('USED', 'Đã qua sử dụng'),
    ('FAULTY', 'Đang lỗi'),
    ('SCRAP', 'Xác máy'),
  ];

  static const _statuses = [
    ('AVAILABLE', 'Sẵn sàng'),
    ('MAINTENANCE', 'Bảo trì'),
    ('SOLD', 'Đã bán'),
    ('SCRAPPED', 'Thanh lý'),
  ];

  @override
  void initState() {
    super.initState();
    final inv = widget.editingInverter;
    _serialCtrl = TextEditingController(
      text: inv?.serialNumber ?? inv?.qrCode ?? '',
    );
    _nameCtrl = TextEditingController(text: inv?.name ?? '');
    _brandCtrl = TextEditingController(text: inv?.brand ?? '');
    _powerCtrl = TextEditingController(text: inv?.powerRating ?? '');
    _voltageCtrl = TextEditingController(text: inv?.voltageSpec ?? '');
    _locationCtrl = TextEditingController(
      text: inv?.currentLocationCode ?? inv?.location ?? '',
    );
    _orderCodeCtrl = TextEditingController(text: inv?.sourceOrderCode ?? '');
    _selectedCustomerId = inv?.customerId;
    _selectedCustomerName = inv?.customerName;
    _selectedCustomerPhone = inv?.customerPhone;
    _receivedDateCtrl = TextEditingController(text: inv?.receivedDate ?? '');
    _qtyCtrl = TextEditingController(text: '1');
    _descCtrl = TextEditingController(text: inv?.description ?? '');
    _noteCtrl = TextEditingController(text: inv?.note ?? '');
    _conditionStatus = inv?.conditionStatus ?? 'LIKENEW';
    _status = inv?.status ?? 'AVAILABLE';
  }

  @override
  void dispose() {
    _serialCtrl.dispose();
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _powerCtrl.dispose();
    _voltageCtrl.dispose();
    _locationCtrl.dispose();
    _orderCodeCtrl.dispose();
    _receivedDateCtrl.dispose();
    _qtyCtrl.dispose();
    _descCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCustomer() async {
    final picked = await showCustomerPickerSheet(context);
    if (picked != null && mounted) {
      setState(() {
        _selectedCustomerId = picked.id;
        _selectedCustomerName = picked.customerName;
        _selectedCustomerPhone = picked.phone;
        _customerCleared = false;
      });
    }
  }

  Future<void> _pickReceivedDate() async {
    final initial =
        DateTime.tryParse(_receivedDateCtrl.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() {
        _receivedDateCtrl.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final backend = context.read<BackendDataProvider>();
      final editing = widget.editingInverter;
      if (editing != null) {
        final updated = await backend.updateInverter(
          editing.id,
          serialNumber: _serialCtrl.text,
          name: _nameCtrl.text,
          brand: _brandCtrl.text,
          powerRating: _powerCtrl.text,
          voltageSpec: _voltageCtrl.text,
          conditionStatus: _conditionStatus,
          status: editing.status == 'CHECKED_OUT' ? null : _status,
          location: _locationCtrl.text,
          sourceOrderCode: _orderCodeCtrl.text,
          customerId: _selectedCustomerId,
          clearCustomer: _customerCleared && _selectedCustomerId == null,
          receivedDate: _receivedDateCtrl.text,
          description: _descCtrl.text,
          note: _noteCtrl.text,
        );
        if (!mounted) return;
        Navigator.pop(context, [updated]);
      } else {
        final qty = (int.tryParse(_qtyCtrl.text.trim()) ?? 1).clamp(1, 100);
        final created = await backend.createInverters(
          serialNumber: _serialCtrl.text,
          name: _nameCtrl.text,
          brand: _brandCtrl.text,
          powerRating: _powerCtrl.text,
          voltageSpec: _voltageCtrl.text,
          conditionStatus: _conditionStatus,
          location: _locationCtrl.text,
          sourceOrderCode: _orderCodeCtrl.text,
          customerId: _selectedCustomerId,
          receivedDate: _receivedDateCtrl.text,
          description: _descCtrl.text,
          note: _noteCtrl.text,
          quantity: qty,
        );
        if (!mounted) return;
        Navigator.pop(context, created);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi: ${e.toString().replaceFirst("Exception: ", "")}'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final editing = widget.editingInverter;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final hasCustomer =
        (_selectedCustomerName != null && _selectedCustomerName!.isNotEmpty) ||
        (_selectedCustomerId != null && _selectedCustomerId!.isNotEmpty);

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
                  Row(
                    children: [
                      const Icon(
                        Icons.electric_bolt_rounded,
                        color: Color(0xFF0284C7),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          editing != null
                              ? 'Chỉnh sửa biến tần'
                              : 'Thêm biến tần mới (Bắt buộc S/N)',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  key: const ValueKey('inverter-serial-field'),
                                  controller: _serialCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Số Serial (S/N) *',
                                    hintText: 'Bắt buộc — dùng làm mã QR',
                                    border: OutlineInputBorder(),
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                      ? 'Số Serial (S/N) không được để trống'
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 10),
                              if (editing == null)
                                Expanded(
                                  child: TextFormField(
                                    controller: _qtyCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'SL',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                )
                              else if (editing.status != 'CHECKED_OUT')
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    initialValue:
                                        _statuses.any((s) => s.$1 == _status)
                                        ? _status
                                        : 'AVAILABLE',
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Trạng thái',
                                      border: OutlineInputBorder(),
                                    ),
                                    items: _statuses
                                        .map(
                                          (e) => DropdownMenuItem(
                                            value: e.$1,
                                            child: Text(
                                              e.$2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() => _status = v);
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Tên biến tần (tùy chọn)',
                              hintText: 'Để trống tự đặt theo S/N',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _brandCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Hãng sản xuất (tùy chọn)',
                              hintText: 'Delta, ABB, Fuji...',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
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
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _voltageCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Điện áp',
                                    hintText: '3P 380V',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _locationCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Vị trí kệ kho',
                                    hintText: 'KHO-BT1',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _conditionStatus,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Tình trạng',
                                    border: OutlineInputBorder(),
                                  ),
                                  items: _conditions
                                      .map(
                                        (e) => DropdownMenuItem(
                                          value: e.$1,
                                          child: Text(
                                            e.$2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _conditionStatus = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Liên kết Khách hàng trong hệ thống, Đơn hàng & Ngày nhận
                          Container(
                            padding: const EdgeInsets.all(10),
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Liên kết Khách hàng hệ thống, Đơn hàng & Ngày nhận',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                InkWell(
                                  key: const ValueKey('inverter-customer-picker'),
                                  onTap: _pickCustomer,
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: hasCustomer
                                          ? const Color(0xFFEFF6FF)
                                          : (isDark
                                                ? AppColors.surfaceDark
                                                : Colors.white),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: hasCustomer
                                            ? const Color(0xFF93C5FD)
                                            : (isDark
                                                  ? AppColors.borderDark
                                                  : const Color(0xFFCBD5E1)),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.person_search_outlined,
                                          size: 18,
                                          color: hasCustomer
                                              ? const Color(0xFF2563EB)
                                              : const Color(0xFF64748B),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: hasCustomer
                                              ? Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      _selectedCustomerName ??
                                                          'Khách hàng liên kết',
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: Color(0xFF0F172A),
                                                      ),
                                                    ),
                                                    if (_selectedCustomerPhone !=
                                                            null &&
                                                        _selectedCustomerPhone!
                                                            .isNotEmpty)
                                                      Text(
                                                        _selectedCustomerPhone!,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color: Color(
                                                            0xFF475569,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                )
                                              : const Text(
                                                  'Chọn khách hàng trong hệ thống (để trống nếu không có)',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                ),
                                        ),
                                        if (hasCustomer)
                                          IconButton(
                                            tooltip: 'Bỏ liên kết khách hàng',
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            icon: const Icon(
                                              Icons.close,
                                              size: 18,
                                              color: AppColors.error,
                                            ),
                                            onPressed: () {
                                              setState(() {
                                                _selectedCustomerId = null;
                                                _selectedCustomerName = null;
                                                _selectedCustomerPhone = null;
                                                _customerCleared = true;
                                              });
                                            },
                                          )
                                        else
                                          const Icon(
                                            Icons.chevron_right,
                                            size: 18,
                                            color: Color(0xFF94A3B8),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _orderCodeCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Mã đơn hàng',
                                          hintText: 'SC-2026-...',
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _receivedDateCtrl,
                                        readOnly: true,
                                        onTap: _pickReceivedDate,
                                        decoration: const InputDecoration(
                                          labelText: 'Ngày nhận',
                                          suffixIcon: Icon(
                                            Icons.calendar_today,
                                            size: 16,
                                          ),
                                          border: OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _descCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Mô tả / thông số bổ sung',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _noteCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Ghi chú nội bộ',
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
                              _saving ? null : () => Navigator.pop(context),
                          child: const Text('Hủy'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: _saving ? null : _submit,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.qr_code_2_rounded, size: 18),
                          label: Text(
                            editing != null ? 'Lưu thay đổi' : 'Thêm & Tạo QR',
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
