import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../utils/auth_provider.dart';
import '../widgets/navigation/app_back_button.dart';

class MediaCleanupAdminPage extends StatefulWidget {
  const MediaCleanupAdminPage({super.key});

  @override
  State<MediaCleanupAdminPage> createState() => _MediaCleanupAdminPageState();
}

class _MediaCleanupAdminPageState extends State<MediaCleanupAdminPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  bool _loading = true;
  bool _syncingLegacy = false;
  bool _triggeringCleanup = false;
  bool _recovering = false;
  bool _busyBulkAction = false;
  String? _retryingMediaId;

  Map<String, dynamic>? _stats;
  Map<String, dynamic>? _schedule;
  List<Map<String, dynamic>> _warrantyOrders = [];
  List<Map<String, dynamic>> _jobs = [];
  List<Map<String, dynamic>> _assets = [];

  String _orderFilterType = 'EXPIRED';
  String _assetStatusFilter = 'ACTIVE';
  final Set<String> _selectedOrderIds = {};
  final Set<String> _selectedAssetIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAll();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final api = context.read<AuthProvider>().api;
    try {
      final results = await Future.wait([
        api.get('/api/v1/admin/media-cleanup/stats'),
        api.get('/api/v1/admin/media-cleanup/schedule'),
        api.get('/api/v1/admin/media-cleanup/expired-warranty-orders', queryParameters: {
          'filterType': _orderFilterType,
          'onlyWithMedia': 'true',
          'sortBy': 'warrantyEndDate',
          'page': '0',
          'size': '30',
        }),
        api.get('/api/v1/admin/media-cleanup/jobs', queryParameters: {
          'page': '0',
          'size': '20',
        }),
        api.get('/api/v1/admin/media-cleanup/assets', queryParameters: {
          'status': _assetStatusFilter,
          'sortBy': 'fileSize',
          'page': '0',
          'size': '30',
        }),
      ]);

      if (!mounted) return;
      final statsRes = results[0];
      final scheduleRes = results[1];
      final ordersRes = results[2];
      final jobsRes = results[3];
      final assetsRes = results[4];

      setState(() {
        if (statsRes is Map<String, dynamic>) {
          _stats = statsRes;
        }
        if (scheduleRes is Map<String, dynamic>) {
          _schedule = scheduleRes;
        }
        if (ordersRes is Map<String, dynamic> && ordersRes['content'] is List) {
          _warrantyOrders = List<Map<String, dynamic>>.from(
            (ordersRes['content'] as List).map(
              (item) => Map<String, dynamic>.from(item as Map),
            ),
          );
        }
        if (jobsRes is Map<String, dynamic> && jobsRes['content'] is List) {
          _jobs = List<Map<String, dynamic>>.from(
            (jobsRes['content'] as List).map(
              (item) => Map<String, dynamic>.from(item as Map),
            ),
          );
        }
        if (assetsRes is Map<String, dynamic> && assetsRes['content'] is List) {
          _assets = List<Map<String, dynamic>>.from(
            (assetsRes['content'] as List).map(
              (item) => Map<String, dynamic>.from(item as Map),
            ),
          );
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể tải dữ liệu Media Cleanup: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _syncLegacyMedia() async {
    setState(() => _syncingLegacy = true);
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.post(
        '/api/v1/admin/media-cleanup/sync-legacy',
        timeout: const Duration(seconds: 60),
      );
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        final created = res['createdAssets'] ?? 0;
        final scanned = res['scannedRepairImages'] ?? 0;
        final bytes = _formatBytes((res['totalTrackedBytes'] as num?)?.toInt() ?? 0);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đồng bộ xong: Quét $scanned ảnh đơn, thêm $created media ($bytes).',
            ),
          ),
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi đồng bộ media cũ: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _syncingLegacy = false);
    }
  }

  Future<void> _showScheduleSheet() async {
    bool enabled = _schedule?['enabled'] == true;
    String mode = _schedule?['scheduleMode']?.toString() ?? 'SPECIFIC_DATETIME';
    DateTime? targetDateTime = _schedule?['scheduledRunAt'] != null
        ? DateTime.tryParse(_schedule!['scheduledRunAt'].toString())?.toLocal()
        : DateTime.now().add(const Duration(days: 1));
    int dayOfMonth = (_schedule?['dayOfMonth'] as num?)?.toInt() ?? 1;
    int dayOfWeek = (_schedule?['dayOfWeek'] as num?)?.toInt() ?? 1;
    String timeOfDay = _schedule?['timeOfDay']?.toString() ?? '02:00';
    bool cleanExpiredWarranty = _schedule?['cleanExpiredWarrantyOrders'] == true;
    bool cleanCancelled = _schedule?['cleanCancelledOrders'] == true;

    final ttlUploadCtrl = TextEditingController(
      text: ((_schedule?['unreferencedUploadTtlHours'] as num?)?.toInt() ?? 24).toString(),
    );
    final ttlMsgCtrl = TextEditingController(
      text: ((_schedule?['deletedMessageMediaTtlDays'] as num?)?.toInt() ?? 7).toString(),
    );
    final defaultWarrantyMonthsCtrl = TextEditingController(
      text: ((_schedule?['defaultWarrantyMonths'] as num?)?.toInt() ?? 6).toString(),
    );
    final graceDaysCtrl = TextEditingController(
      text: ((_schedule?['warrantyGraceDays'] as num?)?.toInt() ?? 30).toString(),
    );
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark : Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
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
                            color: Colors.grey.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Icon(
                            LucideIcons.calendar,
                            size: 20,
                            color: Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Hẹn lịch Cleanup & Dọn đơn hết bảo hành',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Kích hoạt hẹn giờ chạy tự động',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Chỉ chạy đúng khi chạm mốc thời gian đã hẹn',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: enabled,
                        onChanged: (val) => setModalState(() => enabled = val),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: mode,
                        decoration: const InputDecoration(
                          labelText: 'Chế độ hẹn giờ',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'SPECIFIC_DATETIME',
                            child: Text('Chạy 1 lần vào Ngày & Giờ xác định', style: TextStyle(fontSize: 13)),
                          ),
                          DropdownMenuItem(
                            value: 'MONTHLY',
                            child: Text('Định kỳ mỗi tháng 1 lần', style: TextStyle(fontSize: 13)),
                          ),
                          DropdownMenuItem(
                            value: 'WEEKLY',
                            child: Text('Định kỳ mỗi tuần 1 lần', style: TextStyle(fontSize: 13)),
                          ),
                          DropdownMenuItem(
                            value: 'DAILY',
                            child: Text('Định kỳ mỗi ngày', style: TextStyle(fontSize: 13)),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) setModalState(() => mode = val);
                        },
                      ),
                      const SizedBox(height: 10),
                      if (mode == 'SPECIFIC_DATETIME')
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickDateTime(context, targetDateTime);
                            if (picked != null) {
                              setModalState(() => targetDateTime = picked);
                            }
                          },
                          icon: const Icon(LucideIcons.clock, size: 16),
                          label: Text(
                            targetDateTime == null
                                ? 'Chọn Ngày & Giờ xác định'
                                : 'Mốc hẹn: ${_formatDate(targetDateTime!.toIso8601String())}',
                          ),
                        ),
                      const Divider(height: 22),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Tự động dọn media đơn hết hạn bảo hành',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Giữ nguyên đơn hàng, chỉ xóa ảnh/video trên MinIO',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        value: cleanExpiredWarranty,
                        onChanged: (val) => setModalState(() => cleanExpiredWarranty = val),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Bao gồm đơn Đã hủy / Trả máy',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        value: cleanCancelled,
                        onChanged: (val) => setModalState(() => cleanCancelled = val),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: defaultWarrantyMonthsCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'BH mặc định (tháng)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: graceDaysCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Ân hạn (ngày)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: ttlUploadCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Upload nháp (giờ)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: ttlMsgCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Tin nhắn xóa (ngày)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: saving
                              ? null
                              : () async {
                                  setModalState(() => saving = true);
                                  try {
                                    final api = this.context.read<AuthProvider>().api;
                                    await api.put(
                                      '/api/v1/admin/media-cleanup/schedule',
                                      body: {
                                        'enabled': enabled,
                                        'scheduleMode': mode,
                                        'scheduledRunAt':
                                            targetDateTime?.toUtc().toIso8601String(),
                                        'dayOfMonth': dayOfMonth,
                                        'dayOfWeek': dayOfWeek,
                                        'timeOfDay': timeOfDay,
                                        'unreferencedUploadTtlHours':
                                            int.tryParse(ttlUploadCtrl.text) ?? 24,
                                        'deletedMessageMediaTtlDays':
                                            int.tryParse(ttlMsgCtrl.text) ?? 7,
                                        'cleanExpiredWarrantyOrders': cleanExpiredWarranty,
                                        'defaultWarrantyMonths':
                                            int.tryParse(defaultWarrantyMonthsCtrl.text) ?? 6,
                                        'warrantyGraceDays':
                                            int.tryParse(graceDaysCtrl.text) ?? 30,
                                        'cleanCancelledOrders': cleanCancelled,
                                      },
                                    );
                                    if (!ctx.mounted) return;
                                    Navigator.of(ctx).pop();
                                    await _loadAll();
                                    if (mounted) {
                                      ScaffoldMessenger.of(this.context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Đã lưu cấu hình lịch & bảo hành.'),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(content: Text('Lỗi lưu lịch hẹn: $e')),
                                      );
                                    }
                                  } finally {
                                    if (ctx.mounted) {
                                      setModalState(() => saving = false);
                                    }
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(LucideIcons.check, size: 16),
                          label: const Text('Lưu cấu hình'),
                        ),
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
  }

  Future<DateTime?> _pickDateTime(BuildContext ctx, DateTime? initial) async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: ctx,
      initialDate: initial ?? now.add(const Duration(days: 1)),
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (pickedDate == null || !ctx.mounted) return null;
    final pickedTime = await showTimePicker(
      context: ctx,
      initialTime: TimeOfDay.fromDateTime(initial ?? now),
    );
    if (pickedTime == null) return null;
    return DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
  }

  Future<void> _deleteSelectedOrdersMedia() async {
    if (_selectedOrderIds.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xóa media của ${_selectedOrderIds.length} đơn hàng?'),
        content: const Text(
          'Ảnh/video của các đơn được chọn sẽ bị xóa vĩnh viễn trên MinIO. Thông tin đơn hàng, báo giá và lịch sử linh kiện vẫn được giữ nguyên.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa media ngay'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyBulkAction = true);
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.post(
        '/api/v1/admin/media-cleanup/expired-warranty-orders/delete-now',
        body: {
          'orderIds': _selectedOrderIds.toList(),
          'allowNonExpired': _orderFilterType != 'EXPIRED',
        },
        timeout: const Duration(seconds: 60),
      );
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        final deleted = res['deletedFiles'] ?? 0;
        final freed = _formatBytes((res['freedBytes'] as num?)?.toInt() ?? 0);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã xóa $deleted tệp ($freed).')),
        );
      }
      _selectedOrderIds.clear();
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi xóa media đơn hàng: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBulkAction = false);
    }
  }

  Future<void> _scheduleSelectedOrders({bool clear = false}) async {
    if (_selectedOrderIds.isEmpty) return;
    DateTime? picked;
    if (!clear) {
      picked = await _pickDateTime(context, DateTime.now().add(const Duration(days: 1)));
      if (picked == null || !mounted) return;
    }
    setState(() => _busyBulkAction = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post(
        '/api/v1/admin/media-cleanup/expired-warranty-orders/schedule',
        body: {
          'orderIds': _selectedOrderIds.toList(),
          'scheduledDeleteAt': clear ? null : picked?.toUtc().toIso8601String(),
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(clear ? 'Đã hủy lịch xóa cho các đơn chọn.' : 'Đã hẹn lịch xóa thành công.'),
        ),
      );
      _selectedOrderIds.clear();
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi cập nhật lịch xóa: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBulkAction = false);
    }
  }

  Future<void> _setOrdersExempt(List<String> ids, bool exempt) async {
    if (ids.isEmpty) return;
    setState(() => _busyBulkAction = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post(
        '/api/v1/admin/media-cleanup/expired-warranty-orders/exempt',
        body: {'orderIds': ids, 'exempt': exempt},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exempt ? 'Đã ghim miễn xóa.' : 'Đã bỏ ghim miễn xóa.')),
      );
      _selectedOrderIds.removeAll(ids);
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi cập nhật ghim miễn xóa: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBulkAction = false);
    }
  }

  Future<void> _deleteSelectedAssets() async {
    if (_selectedAssetIds.isEmpty) return;
    bool forceRelease = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          title: Text('Xóa ${_selectedAssetIds.length} tệp media?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Các tệp được chọn sẽ bị xóa vĩnh viễn khỏi MinIO.'),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: forceRelease,
                onChanged: (v) => setDlgState(() => forceRelease = v == true),
                title: const Text(
                  'Giải phóng tham chiếu nếu đang gắn với đơn/tin nhắn',
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Xóa ngay'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyBulkAction = true);
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.post(
        '/api/v1/admin/media-cleanup/assets/delete-now',
        body: {
          'mediaIds': _selectedAssetIds.toList(),
          'forceReleaseReferences': forceRelease,
        },
        timeout: const Duration(seconds: 60),
      );
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        final deleted = res['deletedCount'] ?? 0;
        final freed = _formatBytes((res['freedBytes'] as num?)?.toInt() ?? 0);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã xóa $deleted tệp ($freed).')),
        );
      }
      _selectedAssetIds.clear();
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi xóa tệp media: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBulkAction = false);
    }
  }

  Future<void> _scheduleSelectedAssets({bool clear = false}) async {
    if (_selectedAssetIds.isEmpty) return;
    DateTime? picked;
    if (!clear) {
      picked = await _pickDateTime(context, DateTime.now().add(const Duration(days: 1)));
      if (picked == null || !mounted) return;
    }
    setState(() => _busyBulkAction = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post(
        '/api/v1/admin/media-cleanup/assets/schedule-delete',
        body: {
          'mediaIds': _selectedAssetIds.toList(),
          'scheduledDeleteAt': clear ? null : picked?.toUtc().toIso8601String(),
          'releaseReferences': true,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(clear ? 'Đã hủy lịch xóa tệp.' : 'Đã hẹn lịch xóa tệp.')),
      );
      _selectedAssetIds.clear();
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi hẹn lịch xóa tệp: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBulkAction = false);
    }
  }

  Future<void> _triggerManualCleanup() async {
    setState(() => _triggeringCleanup = true);
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.post(
        '/api/v1/admin/media-cleanup/trigger',
        timeout: const Duration(seconds: 45),
      );
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        final jobCode = res['jobCode'] ?? '';
        final deleted = res['deletedCount'] ?? 0;
        final failed = res['failedCount'] ?? 0;
        final freed = _formatBytes((res['freedBytes'] as num?)?.toInt() ?? 0);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã chạy $jobCode: Xóa $deleted tệp ($freed), Lỗi $failed'),
          ),
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi chạy Media Cleanup: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _triggeringCleanup = false);
    }
  }

  Future<void> _recoverStuckState() async {
    setState(() => _recovering = true);
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.post('/api/v1/admin/media-cleanup/recover');
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        final jobs = res['recoveredJobs'] ?? 0;
        final assets = res['recoveredMediaAssets'] ?? 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Phục hồi hoàn tất: $jobs job treo, $assets bản ghi CLEANUP_IN_PROGRESS'),
          ),
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi phục hồi trạng thái treo: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _recovering = false);
    }
  }

  Future<void> _retryMediaAsset(String mediaId) async {
    setState(() => _retryingMediaId = mediaId);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post('/api/v1/admin/media-cleanup/assets/$mediaId/retry');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đặt lại trạng thái retry cho bản ghi Media.')),
      );
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể đặt lại retry: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _retryingMediaId = null);
    }
  }

  Future<void> _showJobAuditLogsSheet(Map<String, dynamic> job) async {
    final jobId = job['id']?.toString() ?? '';
    final jobCode = job['jobCode']?.toString() ?? '';
    if (jobId.isEmpty) return;

    final api = context.read<AuthProvider>().api;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          builder: (_, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceDark : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.fileText, size: 20, color: Color(0xFF2563EB)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Audit Log — $jobCode',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: FutureBuilder<dynamic>(
                      future: api.get(
                        '/api/v1/admin/media-cleanup/jobs/$jobId/logs',
                        queryParameters: {'page': '0', 'size': '50'},
                      ),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        final data = snapshot.data;
                        final logs = (data is Map<String, dynamic> && data['content'] is List)
                            ? List<Map<String, dynamic>>.from(
                                (data['content'] as List).map(
                                  (e) => Map<String, dynamic>.from(e as Map),
                                ),
                              )
                            : <Map<String, dynamic>>[];

                        if (logs.isEmpty) {
                          return const Center(
                            child: Text('Không có bản ghi Audit Log trong phiên này.'),
                          );
                        }

                        return ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: logs.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (_, index) {
                            final item = logs[index];
                            final outcome = item['outcome']?.toString() ?? 'SUCCESS';
                            final action = item['action']?.toString() ?? '';
                            final bucket = item['bucketName']?.toString() ?? '';
                            final key = item['objectKey']?.toString() ?? '';
                            final attempt = item['attemptNumber'] ?? 1;
                            final durationMs = item['durationMs'] ?? 0;
                            final errCode = item['errorCode']?.toString();
                            final errMsg = item['errorMessage']?.toString();

                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      _buildBadge(outcome),
                                      Text(
                                        'Lần thử #$attempt • ${durationMs}ms',
                                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '$bucket/$key',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Action: $action',
                                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                                  ),
                                  if (errCode != null || (errMsg != null && errMsg.isNotEmpty)) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      '${errCode ?? ''} ${errMsg ?? ''}'.trim(),
                                      style: const TextStyle(fontSize: 11.5, color: Color(0xFFE11D48)),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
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
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    int idx = 0;
    double value = bytes.toDouble();
    while (value >= 1024 && idx < units.length - 1) {
      value /= 1024;
      idx++;
    }
    return '${value.toStringAsFixed(idx == 0 ? 0 : 2)} ${units[idx]}';
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '—';
    final parsed = DateTime.tryParse(raw.toString())?.toLocal();
    if (parsed == null) return raw.toString();
    final dd = parsed.day.toString().padLeft(2, '0');
    final mm = parsed.month.toString().padLeft(2, '0');
    final hh = parsed.hour.toString().padLeft(2, '0');
    final min = parsed.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${parsed.year} $hh:$min';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCount = (_stats?['activeMediaCount'] as num?)?.toInt() ?? 0;
    final expiredOrderCount = (_stats?['expiredWarrantyOrdersWithMedia'] as num?)?.toInt() ?? 0;
    final reclaimableBytes = (_stats?['reclaimableWarrantyBytes'] as num?)?.toInt() ?? 0;
    final softDeletedCount = (_stats?['softDeletedMediaCount'] as num?)?.toInt() ?? 0;
    final freedBytes = (_stats?['totalFreedBytes'] as num?)?.toInt() ?? 0;
    final scheduleEnabled = _schedule?['enabled'] == true;
    final nextRunText = scheduleEnabled && _schedule?['scheduledRunAt'] != null
        ? 'Hẹn chạy: ${_formatDate(_schedule!['scheduledRunAt'])}'
        : 'Chưa bật lịch tự động';

    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceDark : Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
                  ),
                ),
              ),
              child: Row(
                children: [
                  AppBackButton(
                    isDark: isDark,
                    icon: LucideIcons.chevronLeft,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dọn dẹp Media & Bảo hành',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          nextRunText,
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _syncingLegacy ? null : _syncLegacyMedia,
                    icon: _syncingLegacy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.layers, size: 18),
                    tooltip: 'Đồng bộ media cũ từ MinIO',
                  ),
                  IconButton(
                    onPressed: _showScheduleSheet,
                    icon: const Icon(LucideIcons.calendar, size: 18),
                    tooltip: 'Hẹn giờ & Chính sách bảo hành',
                  ),
                  IconButton(
                    onPressed: _loading ? null : _loadAll,
                    icon: const Icon(LucideIcons.refreshCw, size: 18),
                    tooltip: 'Làm mới',
                  ),
                ],
              ),
            ),

            // KPI Summary & Quick Actions
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          isDark: isDark,
                          title: 'Đơn hết BH',
                          value: '$expiredOrderCount',
                          subtitle: _formatBytes(reclaimableBytes),
                          color: const Color(0xFFD97706),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildStatCard(
                          isDark: isDark,
                          title: 'Media ACTIVE',
                          value: '$activeCount',
                          subtitle: 'Trong PostgreSQL',
                          color: const Color(0xFF2563EB),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildStatCard(
                          isDark: isDark,
                          title: 'Đã thu hồi',
                          value: '$softDeletedCount',
                          subtitle: _formatBytes(freedBytes),
                          color: const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _triggeringCleanup ? null : _triggerManualCleanup,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: _triggeringCleanup
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(LucideIcons.play, size: 14),
                          label: const Text('Chạy Cleanup', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showScheduleSheet,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(LucideIcons.calendar, size: 14),
                          label: const Text('Lịch & BH', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _recovering ? null : _recoverStuckState,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: _recovering
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(LucideIcons.rotateCcw, size: 14),
                          label: const Text('Phục hồi', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Tabs
            Container(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              child: TabBar(
                controller: _tabController,
                labelColor: const Color(0xFF2563EB),
                unselectedLabelColor: const Color(0xFF64748B),
                indicatorColor: const Color(0xFF2563EB),
                labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                tabs: const [
                  Tab(text: 'Đơn hết hạn BH'),
                  Tab(text: 'Chọn tệp Media'),
                  Tab(text: 'Lịch sử Job'),
                ],
              ),
            ),

            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _buildWarrantyOrdersTab(isDark),
                        _buildAssetsList(isDark),
                        _buildJobsList(isDark),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarrantyOrdersTab(bool isDark) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in const [
                  ('EXPIRED', 'Hết hạn BH'),
                  ('EXPIRING_SOON', 'Sắp hết hạn'),
                  ('CANCELLED_RETURNED', 'Hủy / Trả'),
                  ('SCHEDULED', 'Đã hẹn xóa'),
                  ('EXEMPT', 'Miễn xóa'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(item.$2, style: const TextStyle(fontSize: 11.5)),
                      selected: _orderFilterType == item.$1,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _orderFilterType = item.$1;
                            _selectedOrderIds.clear();
                          });
                          _loadAll();
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_selectedOrderIds.isNotEmpty)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Đã chọn ${_selectedOrderIds.length} đơn',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _busyBulkAction ? null : _deleteSelectedOrdersMedia,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE11D48),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  icon: const Icon(LucideIcons.trash2, size: 13),
                  label: const Text('Xóa ngay', style: TextStyle(fontSize: 11.5)),
                ),
                OutlinedButton.icon(
                  onPressed: _busyBulkAction ? null : () => _scheduleSelectedOrders(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  icon: const Icon(LucideIcons.calendar, size: 13),
                  label: const Text('Hẹn xóa', style: TextStyle(fontSize: 11.5)),
                ),
                OutlinedButton(
                  onPressed: _busyBulkAction
                      ? null
                      : () => _setOrdersExempt(_selectedOrderIds.toList(), true),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  child: const Text('Ghim miễn xóa', style: TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
          ),
        Expanded(
          child: _warrantyOrders.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Không có đơn hàng nào khớp bộ lọc.\nNếu các đơn cũ chưa hiện dung lượng, hãy nhấn biểu tượng Đồng bộ ở góc trên.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _warrantyOrders.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final ord = _warrantyOrders[index];
                    final id = ord['orderId']?.toString() ?? '';
                    final code = ord['orderCode']?.toString() ?? '';
                    final device = ord['deviceName']?.toString() ?? '';
                    final customer = ord['customerName']?.toString() ?? '';
                    final endDate = ord['warrantyEndDate']?.toString() ?? '—';
                    final mediaCount = (ord['activeMediaCount'] as num?)?.toInt() ?? 0;
                    final bytes = _formatBytes((ord['totalMediaBytes'] as num?)?.toInt() ?? 0);
                    final exempt = ord['mediaCleanupExempt'] == true;
                    final scheduledAt = ord['mediaScheduledDeleteAt'];
                    final isSelected = _selectedOrderIds.contains(id);

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF2563EB)
                              : (isDark ? AppColors.borderDark : const Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Checkbox(
                            value: isSelected,
                            onChanged: (checked) {
                              setState(() {
                                if (checked == true) {
                                  _selectedOrderIds.add(id);
                                } else {
                                  _selectedOrderIds.remove(id);
                                }
                              });
                            },
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      code,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                                      ),
                                    ),
                                    Text(
                                      '$mediaCount tệp • $bytes',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF2563EB),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '$device • $customer',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Hạn BH: $endDate${scheduledAt != null ? ' • Hẹn xóa: ${_formatDate(scheduledAt)}' : ''}',
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                ),
                                if (exempt) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      _buildBadge('EXEMPT'),
                                      const SizedBox(width: 8),
                                      TextButton(
                                        onPressed: () => _setOrdersExempt([id], false),
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                          minimumSize: Size.zero,
                                        ),
                                        child: const Text('Bỏ ghim', style: TextStyle(fontSize: 11.5)),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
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

  Widget _buildStatCard({
    required bool isDark,
    required String title,
    required String value,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildJobsList(bool isDark) {
    if (_jobs.isEmpty) {
      return const Center(child: Text('Chưa có phiên chạy Cleanup Job nào.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _jobs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, index) {
        final job = _jobs[index];
        final jobCode = job['jobCode']?.toString() ?? '';
        final status = job['status']?.toString() ?? 'COMPLETED';
        final trigger = job['triggerType']?.toString() ?? '';
        final batches = job['totalBatches'] ?? 0;
        final deleted = job['deletedCount'] ?? 0;
        final failed = job['failedCount'] ?? 0;
        final freed = _formatBytes((job['freedBytes'] as num?)?.toInt() ?? 0);

        return InkWell(
          onTap: () => _showJobAuditLogsSheet(job),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        jobCode,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.textPrimaryDark : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    _buildBadge(status),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Trigger: $trigger • $batches batch • Xóa: $deleted • Lỗi: $failed • Giải phóng: $freed',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDate(job['startedAt']),
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                    ),
                    const Text(
                      'Xem Audit Log →',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF2563EB)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAssetsList(bool isDark) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final status in const [
                  'ACTIVE',
                  'FAILED_PERMANENT',
                  'CLEANUP_IN_PROGRESS',
                  'SOFT_DELETED',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(status, style: const TextStyle(fontSize: 11.5)),
                      selected: _assetStatusFilter == status,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _assetStatusFilter = status;
                            _selectedAssetIds.clear();
                          });
                          _loadAll();
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_selectedAssetIds.isNotEmpty)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Đã chọn ${_selectedAssetIds.length} tệp',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1D4ED8)),
                ),
                ElevatedButton.icon(
                  onPressed: _busyBulkAction ? null : _deleteSelectedAssets,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE11D48),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  icon: const Icon(LucideIcons.trash2, size: 13),
                  label: const Text('Xóa ngay', style: TextStyle(fontSize: 11.5)),
                ),
                OutlinedButton.icon(
                  onPressed: _busyBulkAction ? null : () => _scheduleSelectedAssets(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  icon: const Icon(LucideIcons.calendar, size: 13),
                  label: const Text('Hẹn xóa', style: TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
          ),
        Expanded(
          child: _assets.isEmpty
              ? Center(child: Text('Không có bản ghi Media ở trạng thái $_assetStatusFilter'))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _assets.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final asset = _assets[index];
                    final id = asset['id']?.toString() ?? '';
                    final bucket = asset['bucketName']?.toString() ?? '';
                    final key = asset['objectKey']?.toString() ?? '';
                    final status = asset['status']?.toString() ?? '';
                    final retryCount = asset['retryCount'] ?? 0;
                    final maxRetries = asset['maxRetries'] ?? 5;
                    final size = _formatBytes((asset['fileSize'] as num?)?.toInt() ?? 0);
                    final errCode = asset['lastErrorCode']?.toString();
                    final errMsg = asset['lastErrorMessage']?.toString();
                    final isSelected = _selectedAssetIds.contains(id);

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF2563EB)
                              : (isDark ? AppColors.borderDark : const Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (status != 'SOFT_DELETED')
                            Checkbox(
                              value: isSelected,
                              onChanged: (checked) {
                                setState(() {
                                  if (checked == true) {
                                    _selectedAssetIds.add(id);
                                  } else {
                                    _selectedAssetIds.remove(id);
                                  }
                                });
                              },
                            ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '$bucket/$key',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    _buildBadge(status),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Dung lượng: $size • Retry: $retryCount/$maxRetries • Hết hạn: ${_formatDate(asset['expiresAt'])}',
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                ),
                                if (errCode != null && errCode.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    '$errCode: ${errMsg ?? ''}',
                                    style: const TextStyle(fontSize: 11.5, color: Color(0xFFE11D48)),
                                  ),
                                ],
                                if (status == 'FAILED_PERMANENT') ...[
                                  const SizedBox(height: 6),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      onPressed: _retryingMediaId == id ? null : () => _retryMediaAsset(id),
                                      icon: const Icon(LucideIcons.rotateCcw, size: 14),
                                      label: const Text('Đặt lại Retry'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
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

  Widget _buildBadge(String status) {
    Color bg = const Color(0xFFECFDF5);
    Color fg = const Color(0xFF059669);
    if (status == 'FAILED' || status == 'FAILED_PERMANENT') {
      bg = const Color(0xFFFEF2F2);
      fg = const Color(0xFFE11D48);
    } else if (status == 'PARTIAL_FAILURE' ||
        status == 'SKIPPED' ||
        status == 'INTERRUPTED_RECOVERED') {
      bg = const Color(0xFFFFFBEB);
      fg = const Color(0xFFD97706);
    } else if (status == 'EXEMPT') {
      bg = const Color(0xFFEEF2FF);
      fg = const Color(0xFF4F46E5);
    } else if (status == 'SOFT_DELETED') {
      bg = const Color(0xFFF1F5F9);
      fg = const Color(0xFF475569);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
