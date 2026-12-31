import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/app_permission.dart';
import '../theme/app_colors.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';

class ServiceRequestsAdminPage extends StatefulWidget {
  const ServiceRequestsAdminPage({super.key});

  @override
  State<ServiceRequestsAdminPage> createState() =>
      _ServiceRequestsAdminPageState();
}

class _ServiceRequestsAdminPageState extends State<ServiceRequestsAdminPage> {
  static const Color _navy = Color(0xFF143266);

  bool _loading = true;
  bool _acting = false;
  String _statusFilter = 'ALL';
  String _searchKeyword = '';
  final TextEditingController _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _requests = [];
  String? _error;

  bool _canView(AuthProvider auth) =>
      auth.can(AppPermission.viewServiceCatalog) ||
      auth.can(AppPermission.reviewCustomerRequests);

  bool _canManage(AuthProvider auth) =>
      auth.can(AppPermission.updateServiceCatalog) ||
      auth.can(AppPermission.reviewCustomerRequests);

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    if (_canView(auth)) {
      _loadRequests();
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRequests() async {
    final auth = context.read<AuthProvider>();
    if (!_canView(auth)) {
      if (!mounted) return;
      setState(() {
        _requests = [];
        _loading = false;
        _error = 'Bạn chưa được cấp quyền xem yêu cầu dịch vụ.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = auth.api;
      final res = await api.get(
        '/api/v1/service-requests',
        queryParameters: {'size': '100'},
      );
      if (!mounted) return;
      final content = res is Map<String, dynamic> ? res['content'] : null;
      final list = content is List
          ? content.whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _requests = list;
        _loading = false;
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
        _error = 'Không thể tải danh sách yêu cầu dịch vụ.';
        _loading = false;
      });
    }
  }

  Future<void> _updateStatus(
    Map<String, dynamic> req,
    String targetStatus,
  ) async {
    if (_acting) return;
    final id = req['id']?.toString() ?? '';
    final code = req['requestCode']?.toString() ?? '';
    final isReject = targetStatus == 'REJECTED';

    final noteCtrl = TextEditingController(
      text: isReject ? '' : (req['adminNote']?.toString() ?? ''),
    );
    final scheduleCtrl = TextEditingController(
      text: req['preferredSchedule']?.toString() ?? '',
    );

    final title = switch (targetStatus) {
      'CONFIRMED' => 'Xác nhận lịch $code',
      'IN_PROGRESS' => 'Bắt đầu triển khai $code',
      'COMPLETED' => 'Hoàn thành $code',
      'REJECTED' => 'Từ chối yêu cầu $code',
      _ => 'Cập nhật $code',
    };

    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dịch vụ: ${req['serviceTitle'] ?? ''}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            if (!isReject) ...[
              TextField(
                controller: scheduleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Lịch hẹn xác nhận (tùy chọn)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: noteCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: isReject
                    ? 'Lý do từ chối *'
                    : 'Ghi chú xử lý (tùy chọn)',
                hintText: isReject
                    ? 'Nhập lý do gửi tới khách hàng...'
                    : 'Ghi chú lịch hẹn / phân công...',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isReject
                  ? const Color(0xFFE11D48)
                  : targetStatus == 'COMPLETED'
                      ? const Color(0xFF15803D)
                      : _navy,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: Text(isReject ? 'Xác nhận từ chối' : 'Lưu cập nhật'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) return;
    final noteText = noteCtrl.text.trim();
    final scheduleText = scheduleCtrl.text.trim();
    if (isReject && noteText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập lý do từ chối.')),
      );
      return;
    }

    setState(() => _acting = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.patch(
        '/api/v1/service-requests/$id/status',
        body: {
          'status': targetStatus,
          if (isReject) 'rejectionReason': noteText,
          if (!isReject && noteText.isNotEmpty) 'adminNote': noteText,
          if (!isReject && scheduleText.isNotEmpty)
            'preferredSchedule': scheduleText,
        },
      );
      await _loadRequests();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã cập nhật trạng thái yêu cầu dịch vụ $code.'),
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
      if (mounted) setState(() => _acting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!_canView(auth)) {
      return const Scaffold(
        backgroundColor: Color(0xFFF8FAFC),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Bạn chưa được cấp quyền xem trang quản lý yêu cầu dịch vụ.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final canManage = _canManage(auth);
    final filtered = _requests.where((r) {
      if (_statusFilter != 'ALL' && r['status'] != _statusFilter) return false;
      if (_searchKeyword.isEmpty) return true;
      final kw = _searchKeyword.toLowerCase();
      final hay = [
        r['requestCode'],
        r['serviceTitle'],
        r['customerName'],
        r['customerPhone'],
        r['equipmentScope'],
        r['serviceAddress'],
        r['preferredSchedule'],
        r['notes'],
      ].map((e) => e?.toString() ?? '').join(' ').toLowerCase();
      return hay.contains(kw);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0.5,
        title: const Text(
          'Yêu cầu dịch vụ',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: _loadRequests,
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            tooltip: 'Tải lại',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchKeyword = v.trim()),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LucideIcons.search, size: 16),
                    hintText: 'Tìm mã DV, gói dịch vụ, khách hàng, địa chỉ...',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final item in const [
                        ('ALL', 'Tất cả'),
                        ('PENDING', 'Chờ tiếp nhận'),
                        ('CONFIRMED', 'Đã xác nhận'),
                        ('IN_PROGRESS', 'Đang triển khai'),
                        ('COMPLETED', 'Hoàn thành'),
                        ('REJECTED', 'Từ chối'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              item.$2,
                              style: const TextStyle(fontSize: 12),
                            ),
                            selected: _statusFilter == item.$1,
                            onSelected: (_) =>
                                setState(() => _statusFilter = item.$1),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            _error!,
                            style: const TextStyle(color: Color(0xFFBE123C)),
                          ),
                        ),
                      )
                    : filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'Chưa có yêu cầu dịch vụ nào.',
                              style: TextStyle(color: Color(0xFF64748B)),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadRequests,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(14),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (_, idx) =>
                                  _buildCard(filtered[idx], canManage),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(Map<String, dynamic> req, bool canManage) {
    final status = req['status']?.toString() ?? 'PENDING';
    final statusLabel = req['statusLabel']?.toString() ?? status;
    final urgent = req['urgent'] == true;
    final preferredSchedule = req['preferredSchedule']?.toString() ?? '';
    final equipmentScope = req['equipmentScope']?.toString() ?? '';
    final serviceAddress = req['serviceAddress']?.toString() ?? '';
    final assignedToName = req['assignedToName']?.toString() ?? '';
    final adminNote = req['adminNote']?.toString() ?? '';
    final rejectionReason = req['rejectionReason']?.toString() ?? '';

    final statusColor = switch (status) {
      'CONFIRMED' => const Color(0xFF1D4ED8),
      'IN_PROGRESS' => const Color(0xFF4338CA),
      'COMPLETED' => const Color(0xFF15803D),
      'REJECTED' => const Color(0xFFBE123C),
      'CANCELLED' => const Color(0xFF64748B),
      _ => const Color(0xFFB45309),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: urgent && status == 'PENDING'
              ? const Color(0xFFFCA5A5)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2F8),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  req['requestCode']?.toString() ?? '',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
              ),
              if (urgent) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'KHẨN',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            req['serviceTitle']?.toString() ?? '',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${req['customerName'] ?? ''}${req['customerPhone'] != null ? ' • ${req['customerPhone']}' : ''}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
          ),
          if (preferredSchedule.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  LucideIcons.calendar,
                  size: 13,
                  color: AppColors.brandBlue,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Lịch hẹn: $preferredSchedule',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (equipmentScope.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Quy mô / Thiết bị: $equipmentScope',
              style: const TextStyle(fontSize: 12, color: Color(0xFF334155)),
            ),
          ],
          if (serviceAddress.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  LucideIcons.mapPin,
                  size: 13,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    serviceAddress,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text(
            req['notes']?.toString() ?? '',
            style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
          ),
          if (assignedToName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Phụ trách: $assignedToName',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1D4ED8),
              ),
            ),
          ],
          if (adminNote.isNotEmpty && status != 'REJECTED') ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Text(
                'Ghi chú xử lý: $adminNote',
                style: const TextStyle(fontSize: 12, color: Color(0xFF1E3A8A)),
              ),
            ),
          ],
          if (status == 'REJECTED' && rejectionReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                'Lý do từ chối: $rejectionReason',
                style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
              ),
            ),
          ],
          if (canManage &&
              (status == 'PENDING' ||
                  status == 'CONFIRMED' ||
                  status == 'IN_PROGRESS')) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (status == 'PENDING')
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brandBlue,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _acting
                        ? null
                        : () => _updateStatus(req, 'CONFIRMED'),
                    icon: const Icon(LucideIcons.calendarCheck, size: 14),
                    label: const Text('Xác nhận lịch'),
                  ),
                if (status == 'PENDING' || status == 'CONFIRMED')
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _navy,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _acting
                        ? null
                        : () => _updateStatus(req, 'IN_PROGRESS'),
                    icon: const Icon(LucideIcons.play, size: 14),
                    label: const Text('Triển khai'),
                  ),
                if (status == 'CONFIRMED' || status == 'IN_PROGRESS')
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _acting
                        ? null
                        : () => _updateStatus(req, 'COMPLETED'),
                    icon: const Icon(LucideIcons.check, size: 14),
                    label: const Text('Hoàn thành'),
                  ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFE11D48),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed:
                      _acting ? null : () => _updateStatus(req, 'REJECTED'),
                  child: const Text('Từ chối'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
