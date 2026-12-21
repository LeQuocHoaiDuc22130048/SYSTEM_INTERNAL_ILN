import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../screens/scanner_page.dart';
import '../../theme/app_colors.dart';
import '../../utils/backend_data_provider.dart';
import '../image_preview_dialog.dart';
import '../navigation/app_back_button.dart';
import '../repair_orders/order_inverter_qr_widgets.dart';

class PublicInverterDetailPage extends StatefulWidget {
  final String initialSerial;

  const PublicInverterDetailPage({super.key, required this.initialSerial});

  @override
  State<PublicInverterDetailPage> createState() =>
      _PublicInverterDetailPageState();
}

class _PublicInverterDetailPageState extends State<PublicInverterDetailPage> {
  late final TextEditingController _snController;
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initialSn = extractSerialFromQr(widget.initialSerial);
    _snController = TextEditingController(text: initialSn);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _lookup(initialSn);
    });
  }

  @override
  void dispose() {
    _snController.dispose();
    super.dispose();
  }

  Future<void> _lookup(String raw) async {
    final sn = extractSerialFromQr(raw);
    if (sn.isEmpty) {
      setState(() {
        _loading = false;
        _data = null;
        _error = 'Vui lòng nhập hoặc quét số S/N của biến tần';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = context.read<BackendDataProvider>().api;
      final res = await api.get(
        '/api/v1/portal/inverter/${Uri.encodeComponent(sn)}',
      );
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        setState(() {
          _data = res;
          _snController.text = res['serialNumber']?.toString() ?? sn;
          _loading = false;
        });
      } else {
        setState(() {
          _data = null;
          _error = 'Không tìm thấy thông tin biến tần với số S/N: $sn';
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _data = null;
        _error = e
            .toString()
            .replaceAll('ApiException: ', '')
            .replaceAll('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _scanAnother() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScannerPage()),
    );
    if (scanned != null && scanned.trim().isNotEmpty && mounted) {
      final sn = extractSerialFromQr(scanned);
      _snController.text = sn;
      await _lookup(sn);
    }
  }

  String _formatDate(dynamic raw, {bool withTime = false}) {
    if (raw == null) return '—';
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return raw.toString();
    final local = parsed.toLocal();
    return withTime
        ? DateFormat('dd/MM/yyyy HH:mm').format(local)
        : DateFormat('dd/MM/yyyy').format(local);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final latest = _data?['latestOrder'] as Map<String, dynamic>?;
    final updates = (latest?['updates'] as List?) ?? const [];
    final media = (latest?['media'] as List?) ?? const [];
    final history = (_data?['repairHistory'] as List?) ?? const [];
    final workflowSteps = ((latest?['workflowSteps'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((s) => s['stepType']?.toString() != 'TERMINAL')
        .toList();

    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          isDark: isDark,
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Thông Tin Biến Tần',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Quét mã QR khác',
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: _scanAnother,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _snController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: _lookup,
                      decoration: InputDecoration(
                        hintText: 'Nhập số Serial (S/N)...',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _loading
                        ? null
                        : () => _lookup(_snController.text),
                    child: const Text('Tra cứu'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null || _data == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 48,
                              color: AppColors.error,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _error ?? 'Không tìm thấy thông tin biến tần',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: _scanAnother,
                              icon: const Icon(Icons.qr_code_scanner),
                              label: const Text('Quét lại mã QR'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Hero Header
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF1E1B4B), Color(0xFF3730A3)],
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'S/N: ${_data!['serialNumber'] ?? ''}',
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _data!['deviceName']?.toString() ?? 'Biến tần',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                if (_data!['deviceType'] != null &&
                                    _data!['deviceType']
                                        .toString()
                                        .isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Model / Loại: ${_data!['deviceType']}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFFC7D2FE),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (latest != null)
                                      _badge(
                                        latest['workflowStepName']
                                                ?.toString() ??
                                            latest['friendlyStatus']
                                                ?.toString() ??
                                            latest['statusLabel']?.toString() ??
                                            '',
                                        AppColors.success,
                                      ),
                                    _badge(
                                      _data!['underWarranty'] == true
                                          ? 'Bảo hành${_data!['warrantyExpiry'] != null ? ' đến ${_formatDate(_data!['warrantyExpiry'])}' : ''}'
                                          : 'Ngoài bảo hành',
                                      _data!['underWarranty'] == true
                                          ? const Color(0xFF0EA5E9)
                                          : const Color(0xFF64748B),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Detailed Specs Card
                          _sectionCard(
                            isDark: isDark,
                            title: 'Thông tin chi tiết biến tần',
                            child: Column(
                              children: [
                                _infoRow(
                                  'Số Serial (S/N)',
                                  _data!['serialNumber']?.toString() ?? '—',
                                  isDark,
                                  mono: true,
                                ),
                                _infoRow(
                                  'Tên biến tần',
                                  _data!['deviceName']?.toString() ?? '—',
                                  isDark,
                                ),
                                _infoRow(
                                  'Model / Loại',
                                  _data!['deviceType']?.toString() ??
                                      'Chưa cập nhật',
                                  isDark,
                                ),
                                _infoRow(
                                  'Mã đơn gần nhất',
                                  latest?['orderCode']?.toString() ?? '—',
                                  isDark,
                                  mono: true,
                                ),
                                _infoRow(
                                  'Khách hàng',
                                  _data!['customerName']?.toString() ?? '—',
                                  isDark,
                                ),
                                _infoRow(
                                  'Ngày tiếp nhận',
                                  _formatDate(
                                    latest?['receivedAt'] ??
                                        latest?['receivedDate'],
                                    withTime: true,
                                  ),
                                  isDark,
                                ),
                                if (latest?['assignedTechnicianName'] != null)
                                  _infoRow(
                                    'Kỹ thuật viên',
                                    latest!['assignedTechnicianName']
                                        .toString(),
                                    isDark,
                                  ),
                                _infoRow(
                                  'Số lần tiếp nhận',
                                  '${_data!['totalRepairCount'] ?? history.length} lần',
                                  isDark,
                                ),
                                if (_data!['description'] != null &&
                                    _data!['description']
                                        .toString()
                                        .trim()
                                        .isNotEmpty) ...[
                                  const Divider(height: 18),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'Mô tả lỗi / Yêu cầu kỹ thuật:',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: isDark
                                            ? AppColors.textSecondaryDark
                                            : AppColors.textSecondaryLight,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      _data!['description'].toString(),
                                      style: const TextStyle(fontSize: 13.5),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          if (workflowSteps.isNotEmpty && latest != null) ...[
                            const SizedBox(height: 14),
                            _sectionCard(
                              isDark: isDark,
                              title: 'Tiến độ xử lý',
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: workflowSteps.asMap().entries.map((e) {
                                  final step = e.value;
                                  final isCurrent =
                                      step['id']?.toString() ==
                                          latest['workflowStepId']
                                              ?.toString() ||
                                      step['mappedStatus']?.toString() ==
                                          latest['status']?.toString();
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? const Color(0xFF4F46E5)
                                          : isDark
                                          ? const Color(0xFF1E293B)
                                          : const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${e.key + 1}. ${step['name'] ?? ''}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: isCurrent
                                            ? Colors.white
                                            : isDark
                                            ? AppColors.textSecondaryDark
                                            : AppColors.textSecondaryLight,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],

                          if (media.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            _sectionCard(
                              isDark: isDark,
                              title: 'Hình ảnh kiểm tra (${media.length})',
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: media
                                    .whereType<Map<String, dynamic>>()
                                    .map((m) {
                                      final url =
                                          (m['fileUrl'] ?? m['mediaUrl'] ?? '')
                                              .toString();
                                      if (url.isEmpty) {
                                        return const SizedBox.shrink();
                                      }
                                      return GestureDetector(
                                        onTap: () {
                                          showDialog(
                                            context: context,
                                            builder: (_) => ImagePreviewDialog(
                                              imageUrl: url,
                                              caption: m['caption']?.toString(),
                                            ),
                                          );
                                        },
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          child: Image.network(
                                            url,
                                            width: 96,
                                            height: 96,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                Container(
                                                  width: 96,
                                                  height: 96,
                                                  color: const Color(0xFFE2E8F0),
                                                  child: const Icon(
                                                    Icons.broken_image_outlined,
                                                  ),
                                                ),
                                          ),
                                        ),
                                      );
                                    })
                                    .toList(),
                              ),
                            ),
                          ],

                          if (updates.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            _sectionCard(
                              isDark: isDark,
                              title: 'Nhật ký cập nhật (${updates.length})',
                              child: Column(
                                children: updates
                                    .whereType<Map<String, dynamic>>()
                                    .map((u) {
                                      final body =
                                          (u['message'] ?? u['content'] ?? '')
                                              .toString();
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 10,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    u['title']?.toString() ??
                                                        'Cập nhật',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 13.5,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  _formatDate(
                                                    u['publishedAt'],
                                                    withTime: true,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (body.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                body,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    })
                                    .toList(),
                              ),
                            ),
                          ],

                          if (history.length > 1) ...[
                            const SizedBox(height: 14),
                            _sectionCard(
                              isDark: isDark,
                              title:
                                  'Lịch sử sửa chữa máy này (${history.length} lần)',
                              child: Column(
                                children: history
                                    .whereType<Map<String, dynamic>>()
                                    .map(
                                      (h) => ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(
                                          '${h['orderCode']} • ${h['deviceName'] ?? ''}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                        subtitle: Text(
                                          'Tiếp nhận: ${_formatDate(h['receivedAt'] ?? h['receivedDate'])}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        trailing: Text(
                                          h['workflowStepName']?.toString() ??
                                              h['friendlyStatus']?.toString() ??
                                              '',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF4338CA),
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _sectionCard({
    required bool isDark,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isDark
                  ? AppColors.textPrimaryDark
                  : AppColors.textPrimaryLight,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(
    String label,
    String value,
    bool isDark, {
    bool mono = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                fontFamily: mono ? 'monospace' : null,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimaryLight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
