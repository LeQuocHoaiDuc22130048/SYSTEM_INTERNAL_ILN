import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../models/repair_order.dart';
import '../../theme/app_colors.dart';
import '../../utils/backend_data_provider.dart';
import '../modal_top_bar.dart';

String resolveOrderSerialNumber(RepairOrder order) {
  if (order.devices.isNotEmpty) {
    final devSn = order.devices.first.serialNumber?.trim();
    if (devSn != null && devSn.isNotEmpty) return devSn;
  }
  final orderSn = order.serialNumber?.trim();
  if (orderSn != null && orderSn.isNotEmpty) return orderSn;
  return order.orderNumber;
}

String buildInverterQrUrl(String baseUrl, String serialNumber) {
  final cleanBase = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  return '$cleanBase/#inverter/${Uri.encodeComponent(serialNumber.trim())}';
}

String extractSerialFromQr(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final hashMatch = RegExp(
    r'#/?inverter/([^/?#\s]+)',
    caseSensitive: false,
  ).firstMatch(trimmed);
  if (hashMatch != null && hashMatch.group(1) != null) {
    try {
      return Uri.decodeComponent(hashMatch.group(1)!).trim();
    } catch (_) {
      return hashMatch.group(1)!.trim();
    }
  }
  final queryMatch = RegExp(
    r'[?&]sn=([^&#\s]+)',
    caseSensitive: false,
  ).firstMatch(trimmed);
  if (queryMatch != null && queryMatch.group(1) != null) {
    try {
      return Uri.decodeComponent(queryMatch.group(1)!).trim();
    } catch (_) {
      return queryMatch.group(1)!.trim();
    }
  }
  return trimmed.replaceFirst(RegExp(r'^S/N\s*:\s*', caseSensitive: false), '').trim();
}

class OrderInverterQrCard extends StatelessWidget {
  final RepairOrder order;

  const OrderInverterQrCard({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sn = resolveOrderSerialNumber(order);
    final baseUrl = context.read<BackendDataProvider>().api.activeBaseUrl;
    final qrPayload = buildInverterQrUrl(baseUrl, sn);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF4F46E5).withValues(alpha: isDark ? 0.14 : 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF4F46E5).withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () => showOrderInverterQrSheet(context, order),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: QrImageView(
                data: qrPayload,
                version: QrVersions.auto,
                size: 86,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MÃ QR BIẾN TẦN (S/N)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF4338CA),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sn,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Khách hàng quét QR này để xem toàn bộ thông tin biến tần.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => showOrderInverterQrSheet(context, order),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.qr_code_2, size: 15),
                      label: const Text(
                        'Phóng to QR',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: sn));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Đã sao chép số S/N: $sn')),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.copy, size: 14),
                      label: const Text(
                        'Copy S/N',
                        style: TextStyle(fontSize: 12),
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
}

Future<void> showOrderInverterQrSheet(
  BuildContext context,
  RepairOrder order,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => OrderInverterQrSheet(order: order),
  );
}

class OrderInverterQrSheet extends StatelessWidget {
  final RepairOrder order;

  const OrderInverterQrSheet({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sn = resolveOrderSerialNumber(order);
    final baseUrl = context.read<BackendDataProvider>().api.activeBaseUrl;
    final qrPayload = buildInverterQrUrl(baseUrl, sn);
    final deviceName = order.devices.isNotEmpty
        ? order.devices.first.deviceName
        : order.deviceName;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return Material(
      color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ModalTopBar(),
                const SizedBox(height: 8),
                Text(
                  'Mã QR Biến Tần (Theo Số S/N)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: QrImageView(
                      data: qrPayload,
                      version: QrVersions.auto,
                      size: 210,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'S/N: $sn',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF4338CA),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  deviceName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Mã đơn: ${order.orderNumber} • KH: ${order.customerName}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Khách hàng quét mã QR này sẽ xem được toàn bộ thông tin biến tần, trạng thái bảo hành và lịch sử sửa chữa.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: sn));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Đã sao chép số S/N: $sn')),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Copy S/N'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: qrPayload));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã sao chép đường dẫn QR'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.link, size: 16),
                        label: const Text('Copy Link'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Đóng'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
