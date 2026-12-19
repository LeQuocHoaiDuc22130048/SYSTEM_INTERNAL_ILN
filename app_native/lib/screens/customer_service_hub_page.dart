import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../models/app_permission.dart';
import '../theme/app_colors.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';
import '../utils/media_auth_headers.dart';
import '../widgets/customer_feedback_sheet.dart';

class CustomerServiceHubPage extends StatefulWidget {
  final int initialTabIndex;

  const CustomerServiceHubPage({super.key, this.initialTabIndex = 0});

  @override
  State<CustomerServiceHubPage> createState() => _CustomerServiceHubPageState();
}

class _CustomerServiceHubPageState extends State<CustomerServiceHubPage>
    with SingleTickerProviderStateMixin {
  static const Color _navy = Color(0xFF143266);

  late TabController _tabController;
  bool _loading = true;
  bool _acting = false;
  String _statusFilter = 'ALL';
  String _searchKeyword = '';
  final TextEditingController _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _requests = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    if (context.read<AuthProvider>().can(AppPermission.viewCustomers)) {
      _loadRequests();
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRequests() async {
    if (!context.read<AuthProvider>().can(AppPermission.viewCustomers)) {
      if (!mounted) return;
      setState(() {
        _requests = [];
        _loading = false;
        _error = 'Bạn chưa được cấp quyền xem yêu cầu và đánh giá khách hàng.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get(
        '/api/v1/customers/repair-requests',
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
        _error = 'Không thể tải danh sách yêu cầu sửa chữa.';
        _loading = false;
      });
    }
  }

  Future<void> _reviewRequest(
    Map<String, dynamic> req, {
    required bool approved,
  }) async {
    if (_acting) return;
    final id = req['id']?.toString() ?? '';
    final code = req['requestCode']?.toString() ?? '';
    String? rejectReason;
    String? reviewNote;

    if (!approved) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: Text('Từ chối yêu cầu $code'),
          content: TextField(
            controller: ctrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Lý do từ chối *',
              hintText: 'Nhập lý do gửi tới khách hàng...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dlgCtx, true),
              child: const Text('Xác nhận từ chối'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      rejectReason = ctrl.text.trim();
      if (rejectReason.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng nhập lý do từ chối.')),
        );
        return;
      }
    } else {
      final noteCtrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          title: Text('Duyệt & tạo đơn sửa chữa'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Chấp nhận yêu cầu $code (${req['deviceName']}) sẽ tự động tạo đơn sửa chữa mới và thông báo cho khách hàng.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú tiếp nhận (tùy chọn)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx, false),
              child: const Text('Đóng'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dlgCtx, true),
              child: const Text('Duyệt & Tạo đơn'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      reviewNote = noteCtrl.text.trim();
    }

    setState(() => _acting = true);
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.post(
        '/api/v1/customers/repair-requests/$id/review',
        body: {
          'approved': approved,
          if (rejectReason != null && rejectReason.isNotEmpty)
            'rejectionReason': rejectReason,
          if (reviewNote != null && reviewNote.isNotEmpty)
            'reviewNote': reviewNote,
        },
      );
      await _loadRequests();
      if (mounted) {
        final orderCode = res is Map<String, dynamic>
            ? res['linkedOrderCode']?.toString()
            : null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approved
                  ? 'Đã duyệt $code và tạo đơn ${orderCode ?? ''}.'
                  : 'Đã từ chối yêu cầu $code.',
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
      if (mounted) setState(() => _acting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.can(AppPermission.viewCustomers)) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF0F172A),
          elevation: 0.5,
          title: const Text(
            'Yêu cầu & Đánh giá KH',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Bạn chưa được cấp quyền xem yêu cầu và đánh giá khách hàng.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final pendingCount =
        _requests.where((r) => r['status'] == 'PENDING').length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0.5,
        title: const Text(
          'Yêu cầu & Đánh giá KH',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: _loadRequests,
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            tooltip: 'Tải lại',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: _navy,
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: _navy,
          tabs: [
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.wrench, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    pendingCount > 0
                        ? 'Yêu cầu sửa ($pendingCount)'
                        : 'Yêu cầu sửa',
                  ),
                ],
              ),
            ),
            const Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.messageSquare, size: 15),
                  SizedBox(width: 6),
                  Text('Đánh giá KH'),
                ],
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildRepairRequestsTab(),
          const CustomerFeedbackSheet(),
        ],
      ),
    );
  }

  Widget _buildRepairRequestsTab() {
    final auth = context.watch<AuthProvider>();
    final canReview = auth.can(AppPermission.updateCustomers);

    final filtered = _requests.where((r) {
      if (_statusFilter == 'URGENT') {
        if (r['urgent'] != true || r['status'] != 'PENDING') return false;
      } else if (_statusFilter != 'ALL' && r['status'] != _statusFilter) {
        return false;
      }
      if (_searchKeyword.isEmpty) return true;
      final kw = _searchKeyword.toLowerCase();
      final hay = [
        r['requestCode'],
        r['customerName'],
        r['customerPhone'],
        r['deviceName'],
        r['serialNumber'],
        r['issueDescription'],
      ].map((e) => e?.toString() ?? '').join(' ').toLowerCase();
      return hay.contains(kw);
    }).toList();

    return Column(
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
                  hintText: 'Tìm mã RQ, tên thiết bị, khách hàng...',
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
                      ('PENDING', 'Chờ duyệt'),
                      ('URGENT', 'Khẩn cấp'),
                      ('APPROVED', 'Đã duyệt'),
                      ('REJECTED', 'Từ chối'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(item.$2,
                              style: const TextStyle(fontSize: 12)),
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
                            'Chưa có yêu cầu sửa chữa nào.',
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
                                _buildRequestCard(filtered[idx], canReview),
                          ),
                        ),
        ),
      ],
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> req, bool canReview) {
    final api = context.read<AuthProvider>().api;
    final status = req['status']?.toString() ?? 'PENDING';
    final statusLabel = req['statusLabel']?.toString() ?? status;
    final urgent = req['urgent'] == true;
    final images = (req['images'] as List?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];

    final statusColor = switch (status) {
      'APPROVED' => const Color(0xFF15803D),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
            req['deviceName']?.toString() ?? '',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${req['customerName'] ?? ''}${req['customerPhone'] != null ? ' • ${req['customerPhone']}' : ''}${req['serialNumber'] != null ? ' • S/N: ${req['serialNumber']}' : ''}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 8),
          Text(
            req['issueDescription']?.toString() ?? '',
            style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
          ),
          if (images.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 62,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final url = api.resolveUrl(images[i]);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      url,
                      headers: mediaAuthHeaders(context, url),
                      width: 62,
                      height: 62,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 62,
                        height: 62,
                        color: const Color(0xFFF1F5F9),
                        child: const Icon(LucideIcons.image, size: 18),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (status == 'APPROVED' && req['linkedOrderCode'] != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Text(
                'Đã tạo đơn sửa chữa: ${req['linkedOrderCode']}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF166534),
                ),
              ),
            ),
          ],
          if (status == 'REJECTED' && req['rejectionReason'] != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                'Lý do từ chối: ${req['rejectionReason']}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF991B1B),
                ),
              ),
            ),
          ],
          if (status == 'PENDING' && canReview) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _acting
                        ? null
                        : () => _reviewRequest(req, approved: true),
                    icon: const Icon(LucideIcons.check, size: 14),
                    label: const Text('Duyệt & Tạo đơn'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFE11D48),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: _acting
                      ? null
                      : () => _reviewRequest(req, approved: false),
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
