import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/repair_quotation.dart';
import '../theme/app_colors.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';

final _vndFormatter = NumberFormat('#,###', 'vi_VN');

String _formatVnd(double value) => '${_vndFormatter.format(value.round())} đ';

String _formatCurrencyInput(double value) =>
    value <= 0 ? '0' : _vndFormatter.format(value.round());

double _parseCurrencyInput(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return double.tryParse(digits) ?? 0;
}

Future<void> showQuotationPricingCatalogSheet(
  BuildContext context, {
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => QuotationPricingCatalogSheet(onChanged: onChanged),
  );
}

class QuotationPricingCatalogSheet extends StatefulWidget {
  const QuotationPricingCatalogSheet({super.key, this.onChanged});

  final VoidCallback? onChanged;

  @override
  State<QuotationPricingCatalogSheet> createState() =>
      _QuotationPricingCatalogSheetState();
}

class _QuotationPricingCatalogSheetState
    extends State<QuotationPricingCatalogSheet>
    with SingleTickerProviderStateMixin {
  static const Color _navy = Color(0xFF143266);

  late final TabController _tabController;
  bool _loading = true;
  bool _saving = false;
  String? _togglingId;
  String? _error;

  List<RepairPricingCatalogItemModel> _catalog = [];
  List<RepairWarrantyPackageModel> _warrantyPackages = [];
  String _warrantyPolicy = '';

  String _searchQuery = '';
  String _categoryFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll({bool silent = false}) async {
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
          '/api/v1/repair-pricing/catalog',
          queryParameters: {'includeInactive': 'true'},
        ),
        api.get(
          '/api/v1/repair-pricing/warranty-packages',
          queryParameters: {'includeInactive': 'true'},
        ),
        api.get('/api/v1/repair-pricing/warranty-policy'),
      ]);
      if (!mounted) return;

      final catRaw = results[0];
      final warRaw = results[1];
      final polRaw = results[2];

      final catalogItems = catRaw is List
          ? catRaw
              .whereType<Map<String, dynamic>>()
              .map(RepairPricingCatalogItemModel.fromJson)
              .toList()
          : <RepairPricingCatalogItemModel>[];

      final warrantyItems = warRaw is List
          ? warRaw
              .whereType<Map<String, dynamic>>()
              .map(RepairWarrantyPackageModel.fromJson)
              .toList()
          : <RepairWarrantyPackageModel>[];

      final policyText = polRaw is Map<String, dynamic>
          ? (polRaw['warrantyPolicy']?.toString() ?? '')
          : '';

      setState(() {
        _catalog = catalogItems;
        _warrantyPackages = warrantyItems;
        _warrantyPolicy = policyText;
        _loading = false;
        _error = null;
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
        _error = 'Không thể tải dữ liệu thiết lập báo giá.';
        _loading = false;
      });
    }
  }

  List<RepairPricingCatalogItemModel> get _filteredCatalog {
    final q = _searchQuery.trim().toLowerCase();
    return _catalog.where((item) {
      if (_categoryFilter != 'ALL' && item.category != _categoryFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.name.toLowerCase().contains(q) ||
          item.code.toLowerCase().contains(q) ||
          (item.description ?? '').toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _toggleCatalogActive(RepairPricingCatalogItemModel item) async {
    if (_togglingId != null) return;
    final nextActive = !item.isActive;
    setState(() => _togglingId = item.id);
    try {
      final api = context.read<AuthProvider>().api;
      await api.put(
        '/api/v1/repair-pricing/catalog/${item.id}',
        body: {
          'code': item.code,
          'name': item.name,
          'category': item.category,
          'severity': item.category == 'TECHNICAL_FAULT'
              ? item.severity
              : 'MEDIUM',
          'defaultPrice': item.defaultPrice,
          if (item.description != null && item.description!.trim().isNotEmpty)
            'description': item.description!.trim(),
          'isActive': nextActive,
          'sortOrder': item.sortOrder,
        },
      );
      await _loadAll(silent: true);
      widget.onChanged?.call();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextActive
                  ? 'Đã bật áp dụng "${item.name}".'
                  : 'Đã tạm ẩn "${item.name}".',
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
      if (mounted) setState(() => _togglingId = null);
    }
  }

  Future<void> _deleteCatalogItem(RepairPricingCatalogItemModel item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Xóa hạng mục bảng giá'),
        content: Text('Xóa "${item.name}" khỏi bảng giá chuẩn?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final api = context.read<AuthProvider>().api;
      await api.delete('/api/v1/repair-pricing/catalog/${item.id}');
      await _loadAll(silent: true);
      widget.onChanged?.call();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa hạng mục khỏi bảng giá.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _openCatalogItemForm({
    RepairPricingCatalogItemModel? existing,
  }) async {
    String category = existing?.category ?? 'TECHNICAL_FAULT';
    String severity = existing?.severity ?? 'MEDIUM';
    bool isActive = existing?.isActive ?? true;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: _formatCurrencyInput(existing?.defaultPrice ?? 500000),
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String? formError;
    bool submitting = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final bg = isDark ? AppColors.surfaceDark : Colors.white;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isTechFault = category == 'TECHNICAL_FAULT';
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(22),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              existing == null
                                  ? 'Thêm hạng mục bảng giá'
                                  : 'Chỉnh sửa hạng mục bảng giá',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed:
                                submitting ? null : () => Navigator.pop(ctx),
                            icon: const Icon(LucideIcons.x, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (formError != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Text(
                            formError!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.red.shade800,
                            ),
                          ),
                        ),
                      ],
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration: const InputDecoration(
                          labelText: 'Nhóm lỗi *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'TECHNICAL_FAULT',
                            child: Text('Lỗi kỹ thuật'),
                          ),
                          DropdownMenuItem(
                            value: 'PART',
                            child: Text('Linh kiện thay thế'),
                          ),
                          DropdownMenuItem(
                            value: 'LABOR',
                            child: Text('Công kỹ thuật / Test tải'),
                          ),
                        ],
                        onChanged: submitting
                            ? null
                            : (val) {
                                if (val != null) {
                                  setSheetState(() => category = val);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: nameCtrl,
                        enabled: !submitting,
                        decoration: const InputDecoration(
                          labelText: 'Tên lỗi kỹ thuật / hạng mục *',
                          hintText: 'VD: Hỏng công suất IGBT / Cháy relay AC',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: priceCtrl,
                        enabled: !submitting,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Đơn giá chuẩn (VNĐ) *',
                          suffixText: 'đ',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (val) {
                          final numeric = _parseCurrencyInput(val);
                          final formatted = _formatCurrencyInput(numeric);
                          if (formatted != val) {
                            priceCtrl.value = TextEditingValue(
                              text: formatted,
                              selection: TextSelection.collapsed(
                                offset: formatted.length,
                              ),
                            );
                          }
                        },
                      ),
                      if (isTechFault) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: severity,
                          decoration: const InputDecoration(
                            labelText: 'Mức độ nghiêm trọng',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'LOW',
                              child: Text('Nhẹ (LOW)'),
                            ),
                            DropdownMenuItem(
                              value: 'MEDIUM',
                              child: Text('Trung bình (MEDIUM)'),
                            ),
                            DropdownMenuItem(
                              value: 'HIGH',
                              child: Text('Nặng (HIGH)'),
                            ),
                            DropdownMenuItem(
                              value: 'CRITICAL',
                              child: Text('Nghiêm trọng (CRITICAL)'),
                            ),
                          ],
                          onChanged: submitting
                              ? null
                              : (val) {
                                  if (val != null) {
                                    setSheetState(() => severity = val);
                                  }
                                },
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: descCtrl,
                        enabled: !submitting,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Thông tin lỗi kỹ thuật chẩn đoán được',
                          hintText:
                              'Nhập dấu hiệu hư hỏng, thông số đo kiểm hoặc chi tiết chẩn đoán...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Kích hoạt áp dụng ngay khi lập báo giá',
                          style: TextStyle(fontSize: 13),
                        ),
                        value: isActive,
                        onChanged: submitting
                            ? null
                            : (val) => setSheetState(() => isActive = val),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: submitting
                                  ? null
                                  : () => Navigator.pop(ctx, false),
                              child: const Text('Hủy'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _navy,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: submitting
                                  ? null
                                  : () async {
                                      final trimmedName = nameCtrl.text.trim();
                                      if (trimmedName.isEmpty) {
                                        setSheetState(
                                          () => formError =
                                              'Vui lòng nhập tên lỗi kỹ thuật hoặc hạng mục.',
                                        );
                                        return;
                                      }
                                      setSheetState(() {
                                        submitting = true;
                                        formError = null;
                                      });
                                      try {
                                        final api =
                                            context.read<AuthProvider>().api;
                                        final body = {
                                          if (existing != null)
                                            'code': existing.code,
                                          'name': trimmedName,
                                          'category': category,
                                          'severity': category ==
                                                  'TECHNICAL_FAULT'
                                              ? severity
                                              : 'MEDIUM',
                                          'defaultPrice': _parseCurrencyInput(
                                            priceCtrl.text,
                                          ),
                                          'description': descCtrl.text.trim(),
                                          'isActive': isActive,
                                        };
                                        if (existing != null) {
                                          await api.put(
                                            '/api/v1/repair-pricing/catalog/${existing.id}',
                                            body: body,
                                          );
                                        } else {
                                          await api.post(
                                            '/api/v1/repair-pricing/catalog',
                                            body: body,
                                          );
                                        }
                                        if (ctx.mounted) {
                                          Navigator.pop(ctx, true);
                                        }
                                      } on ApiException catch (e) {
                                        setSheetState(() {
                                          submitting = false;
                                          formError = e.message;
                                        });
                                      } catch (_) {
                                        setSheetState(() {
                                          submitting = false;
                                          formError =
                                              'Không thể lưu hạng mục bảng giá.';
                                        });
                                      }
                                    },
                              icon: const Icon(LucideIcons.save, size: 15),
                              label: Text(
                                submitting
                                    ? 'Đang lưu...'
                                    : (existing != null
                                        ? 'Lưu cập nhật'
                                        : 'Thêm hạng mục'),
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
          },
        );
      },
    );

    if (saved == true && mounted) {
      await _loadAll(silent: true);
      widget.onChanged?.call();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing != null
                  ? 'Đã cập nhật hạng mục bảng giá.'
                  : 'Đã thêm hạng mục vào bảng giá.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _toggleWarrantyActive(RepairWarrantyPackageModel pkg) async {
    if (_togglingId != null) return;
    final nextActive = !pkg.isActive;
    setState(() => _togglingId = pkg.id);
    try {
      final api = context.read<AuthProvider>().api;
      await api.put(
        '/api/v1/repair-pricing/warranty-packages/${pkg.id}',
        body: {
          'code': pkg.code,
          'label': pkg.label,
          'description': pkg.description,
          'policyContent': pkg.policyContent,
          'months': pkg.months,
          'defaultFee': pkg.defaultFee,
          'isDefault': pkg.isDefault,
          'isActive': nextActive,
          'sortOrder': pkg.sortOrder,
        },
      );
      await _loadAll(silent: true);
      widget.onChanged?.call();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _togglingId = null);
    }
  }

  Future<void> _openWarrantyPackageForm({
    RepairWarrantyPackageModel? existing,
  }) async {
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final monthsCtrl = TextEditingController(
      text: (existing?.months ?? 6).toString(),
    );
    final feeCtrl = TextEditingController(
      text: _formatCurrencyInput(existing?.defaultFee ?? 0),
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final policyCtrl = TextEditingController(
      text: existing?.policyContent ?? '',
    );
    bool isDefault = existing?.isDefault ?? false;
    bool isActive = existing?.isActive ?? true;
    bool submitting = false;
    String? formError;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final bg = isDark ? AppColors.surfaceDark : Colors.white;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(22),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              existing == null
                                  ? 'Thêm gói bảo hành'
                                  : 'Chỉnh sửa gói bảo hành',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed:
                                submitting ? null : () => Navigator.pop(ctx),
                            icon: const Icon(LucideIcons.x, size: 18),
                          ),
                        ],
                      ),
                      if (formError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          formError!,
                          style: const TextStyle(
                            color: Color(0xFFDC2626),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: labelCtrl,
                        enabled: !submitting,
                        decoration: const InputDecoration(
                          labelText: 'Tên gói bảo hành *',
                          hintText: 'VD: Bảo hành 1 năm',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: monthsCtrl,
                              enabled: !submitting,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Thời hạn (tháng) *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: feeCtrl,
                              enabled: !submitting,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Phụ phí (VNĐ) *',
                                suffixText: 'đ',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: (val) {
                                final numVal = _parseCurrencyInput(val);
                                final fmt = _formatCurrencyInput(numVal);
                                if (fmt != val) {
                                  feeCtrl.value = TextEditingValue(
                                    text: fmt,
                                    selection: TextSelection.collapsed(
                                      offset: fmt.length,
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descCtrl,
                        enabled: !submitting,
                        decoration: const InputDecoration(
                          labelText: 'Mô tả ngắn',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: policyCtrl,
                        enabled: !submitting,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Chi tiết quyền lợi & điều khoản gói',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Đặt làm gói mặc định',
                          style: TextStyle(fontSize: 13),
                        ),
                        value: isDefault,
                        onChanged: submitting
                            ? null
                            : (v) => setSheetState(() => isDefault = v),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Đang kích hoạt',
                          style: TextStyle(fontSize: 13),
                        ),
                        value: isActive,
                        onChanged: submitting
                            ? null
                            : (v) => setSheetState(() => isActive = v),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: submitting
                                  ? null
                                  : () => Navigator.pop(ctx, false),
                              child: const Text('Hủy'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _navy,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: submitting
                                  ? null
                                  : () async {
                                      final label = labelCtrl.text.trim();
                                      if (label.isEmpty) {
                                        setSheetState(
                                          () => formError =
                                              'Vui lòng nhập tên gói bảo hành.',
                                        );
                                        return;
                                      }
                                      setSheetState(() {
                                        submitting = true;
                                        formError = null;
                                      });
                                      try {
                                        final api =
                                            context.read<AuthProvider>().api;
                                        final body = {
                                          if (existing != null)
                                            'code': existing.code,
                                          'label': label,
                                          'months': int.tryParse(
                                                monthsCtrl.text.trim(),
                                              ) ??
                                              6,
                                          'defaultFee': _parseCurrencyInput(
                                            feeCtrl.text,
                                          ),
                                          'description': descCtrl.text.trim(),
                                          'policyContent':
                                              policyCtrl.text.trim(),
                                          'isDefault': isDefault,
                                          'isActive': isActive,
                                        };
                                        if (existing != null) {
                                          await api.put(
                                            '/api/v1/repair-pricing/warranty-packages/${existing.id}',
                                            body: body,
                                          );
                                        } else {
                                          await api.post(
                                            '/api/v1/repair-pricing/warranty-packages',
                                            body: body,
                                          );
                                        }
                                        if (ctx.mounted) {
                                          Navigator.pop(ctx, true);
                                        }
                                      } on ApiException catch (e) {
                                        setSheetState(() {
                                          submitting = false;
                                          formError = e.message;
                                        });
                                      } catch (_) {
                                        setSheetState(() {
                                          submitting = false;
                                          formError =
                                              'Không thể lưu gói bảo hành.';
                                        });
                                      }
                                    },
                              icon: const Icon(LucideIcons.save, size: 15),
                              label: Text(submitting ? 'Đang lưu...' : 'Lưu'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      await _loadAll(silent: true);
      widget.onChanged?.call();
    }
  }

  Future<void> _editGeneralPolicy() async {
    final ctrl = TextEditingController(text: _warrantyPolicy);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Chính sách bảo hành chung'),
        content: TextField(
          controller: ctrl,
          maxLines: 7,
          decoration: const InputDecoration(
            hintText: 'Nhập điều khoản bảo hành chung của xưởng...',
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
            child: const Text('Lưu chính sách'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.put(
        '/api/v1/repair-pricing/warranty-policy',
        body: {'warrantyPolicy': ctrl.text.trim()},
      );
      await _loadAll(silent: true);
      widget.onChanged?.call();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu chính sách bảo hành chung.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? AppColors.backgroundDark : const Color(0xFFF8FAFC);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A);
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF64748B);

    return Container(
      key: const ValueKey('quotation_pricing_catalog_sheet'),
      height: MediaQuery.sizeOf(context).height * 0.9,
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E3A5F)
                        : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    LucideIcons.settings,
                    size: 18,
                    color: isDark ? const Color(0xFF60A5FA) : _navy,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Thiết lập bảng giá & bảo hành',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      Text(
                        'Nhóm lỗi, hạng mục, đơn giá chuẩn & gói bảo hành',
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, size: 19),
                ),
              ],
            ),
          ),
          TabBar(
            controller: _tabController,
            labelColor: isDark ? const Color(0xFF60A5FA) : _navy,
            unselectedLabelColor: textSecondary,
            indicatorColor: isDark ? const Color(0xFF60A5FA) : _navy,
            tabs: [
              Tab(text: 'Bảng giá (${_catalog.length})'),
              Tab(text: 'Bảo hành (${_warrantyPackages.length})'),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: _loadAll,
                                child: const Text('Thử lại'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildCatalogTab(
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                          _buildWarrantyTab(
                            isDark: isDark,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogTab({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final items = _filteredCatalog;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'Tìm tên lỗi, thông tin chẩn đoán...',
                        prefixIcon: const Icon(LucideIcons.search, size: 16),
                        filled: true,
                        fillColor: cardBg,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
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
                      style: TextStyle(fontSize: 13, color: textPrimary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    key: const ValueKey('add_pricing_catalog_btn'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => _openCatalogItemForm(),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text(
                      'Thêm',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const [
                      ('ALL', 'Tất cả nhóm'),
                      ('TECHNICAL_FAULT', 'Lỗi kỹ thuật'),
                      ('PART', 'Linh kiện thay thế'),
                      ('LABOR', 'Công kỹ thuật'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            entry.$2,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          selected: _categoryFilter == entry.$1,
                          onSelected: (_) =>
                              setState(() => _categoryFilter = entry.$1),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    'Không có hạng mục nào phù hợp.',
                    style: TextStyle(color: textSecondary, fontSize: 13),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  itemCount: items.length,
                  itemBuilder: (_, idx) {
                    final item = items[idx];
                    final isTech = item.category == 'TECHNICAL_FAULT';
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: item.isActive
                                            ? textPrimary
                                            : textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        _pill(
                                          item.categoryLabel,
                                          isDark
                                              ? const Color(0xFF1E3A5F)
                                              : const Color(0xFFEFF6FF),
                                          isDark
                                              ? const Color(0xFF93C5FD)
                                              : const Color(0xFF1D4ED8),
                                        ),
                                        if (isTech)
                                          _severityPill(item.severity, isDark),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _formatVnd(item.defaultPrice),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? const Color(0xFF60A5FA)
                                      : _navy,
                                ),
                              ),
                            ],
                          ),
                          if (item.description != null &&
                              item.description!.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              item.description!,
                              style: TextStyle(
                                fontSize: 12.2,
                                color: textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Switch.adaptive(
                                value: item.isActive,
                                onChanged: _togglingId == item.id
                                    ? null
                                    : (_) => _toggleCatalogActive(item),
                              ),
                              Text(
                                item.isActive ? 'Đang bật' : 'Tạm ẩn',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: textSecondary,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Chỉnh sửa',
                                onPressed: () =>
                                    _openCatalogItemForm(existing: item),
                                icon: const Icon(LucideIcons.pencil, size: 16),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Xóa',
                                onPressed: () => _deleteCatalogItem(item),
                                icon: const Icon(
                                  LucideIcons.trash2,
                                  size: 16,
                                  color: Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildWarrantyTab({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Gói bảo hành trên báo giá',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _navy,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => _openWarrantyPackageForm(),
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text('Thêm gói', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final pkg in _warrantyPackages)
          Container(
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
                        pkg.label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      pkg.defaultFee > 0
                          ? '+${_formatVnd(pkg.defaultFee)}'
                          : 'Miễn phí',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: isDark ? const Color(0xFF60A5FA) : _navy,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${pkg.months} tháng${pkg.isDefault ? ' • Mặc định' : ''}',
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
                if (pkg.description != null &&
                    pkg.description!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    pkg.description!,
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                ],
                Row(
                  children: [
                    Switch.adaptive(
                      value: pkg.isActive,
                      onChanged: _togglingId == pkg.id
                          ? null
                          : (_) => _toggleWarrantyActive(pkg),
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _openWarrantyPackageForm(existing: pkg),
                      icon: const Icon(LucideIcons.pencil, size: 16),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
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
                  Expanded(
                    child: Text(
                      'Chính sách bảo hành chung của xưởng',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _saving ? null : _editGeneralPolicy,
                    icon: const Icon(LucideIcons.pencil, size: 14),
                    label: const Text('Sửa'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _warrantyPolicy.trim().isNotEmpty
                    ? _warrantyPolicy
                    : 'Chưa thiết lập chính sách bảo hành chung.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget _severityPill(String severity, bool isDark) {
    switch (severity.toUpperCase()) {
      case 'LOW':
        return _pill(
          'Mức độ: Nhẹ',
          isDark ? const Color(0xFF052E16) : const Color(0xFFF0FDF4),
          isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
        );
      case 'HIGH':
        return _pill(
          'Mức độ: Nặng',
          isDark ? const Color(0xFF451A03) : const Color(0xFFFFFBEB),
          isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
        );
      case 'CRITICAL':
        return _pill(
          'Mức độ: Nghiêm trọng',
          isDark ? const Color(0xFF450A0A) : const Color(0xFFFEF2F2),
          isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
        );
      default:
        return _pill(
          'Mức độ: Trung bình',
          isDark ? const Color(0xFF172554) : const Color(0xFFEFF6FF),
          isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
        );
    }
  }
}
