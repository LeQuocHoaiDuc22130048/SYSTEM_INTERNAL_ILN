import 'package:flutter/material.dart';

import '../models/attendance.dart';
import '../models/board.dart';
import '../models/repair_order.dart';
import '../theme/app_colors.dart';

class StatusBadge extends StatelessWidget {
  final dynamic status;
  final String? size;
  final String? labelOverride;
  final String? hexColor;

  const StatusBadge({
    super.key,
    required this.status,
    this.size = 'md',
    this.labelOverride,
    this.hexColor,
  });

  Color? _parseHex(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final cleaned = raw.trim().replaceFirst('#', '');
    if (cleaned.length != 6) return null;
    final value = int.tryParse('FF$cleaned', radix: 16);
    return value != null ? Color(value) : null;
  }

  Map<String, dynamic> _getStatusConfig() {
    final parsedColor = _parseHex(hexColor);
    if (parsedColor != null && labelOverride != null && labelOverride!.trim().isNotEmpty) {
      return {
        'label': labelOverride!.trim(),
        'bgColor': parsedColor.withValues(alpha: 0.14),
        'textColor': parsedColor,
      };
    }
    if (status is RepairOrderStatus) {
      switch (status as RepairOrderStatus) {
        case RepairOrderStatus.pending:
          return {
            'label': labelOverride?.trim().isNotEmpty == true ? labelOverride!.trim() : 'Chưa kiểm tra',
            'bgColor': const Color(0xFFF1F5F9),
            'textColor': const Color(0xFF64748B),
          };
        case RepairOrderStatus.waitingForCheck:
          return {
            'label': labelOverride?.trim().isNotEmpty == true ? labelOverride!.trim() : 'Chờ kiểm tra',
            'bgColor': const Color(0xFFFFEDD5),
            'textColor': const Color(0xFFD97706),
          };
        case RepairOrderStatus.checking:
          return {
            'label': labelOverride?.trim().isNotEmpty == true ? labelOverride!.trim() : 'Đang kiểm tra',
            'bgColor': const Color(0xFFE0F2FE),
            'textColor': const Color(0xFF0284C7),
          };
        case RepairOrderStatus.checked:
          return {
            'label': labelOverride?.trim().isNotEmpty == true ? labelOverride!.trim() : 'Đã kiểm tra',
            'bgColor': const Color(0xFFF3E8FF),
            'textColor': const Color(0xFF7E22CE),
          };
        case RepairOrderStatus.inProgress:
          return {
            'label': labelOverride?.trim().isNotEmpty == true ? labelOverride!.trim() : 'Đang sửa',
            'bgColor': const Color(0xFFFEF3C7),
            'textColor': const Color(0xFFD97706),
          };
        case RepairOrderStatus.completed:
          return {
            'label': labelOverride?.trim().isNotEmpty == true ? labelOverride!.trim() : 'Hoàn thành',
            'bgColor': AppColors.successLight,
            'textColor': AppColors.success,
          };
        case RepairOrderStatus.delivered:
          return {
            'label': labelOverride?.trim().isNotEmpty == true ? labelOverride!.trim() : 'Có thể hoàn thành',
            'bgColor': const Color(0xFFCCFBF1),
            'textColor': const Color(0xFF0F766E),
          };
        case RepairOrderStatus.cancelled:
          return {
            'label': labelOverride?.trim().isNotEmpty == true ? labelOverride!.trim() : 'Đã hủy',
            'bgColor': AppColors.errorLight,
            'textColor': AppColors.error,
          };
        case RepairOrderStatus.returned:
          return {
            'label': labelOverride?.trim().isNotEmpty == true ? labelOverride!.trim() : 'Đã trả hàng',
            'bgColor': const Color(0xFFFCE7F3),
            'textColor': const Color(0xFFBE185D),
          };
      }
    } else if (status is BoardStatus) {
      switch (status as BoardStatus) {
        case BoardStatus.available:
          return {
            'label': 'Sẵn sàng',
            'bgColor': AppColors.successLight,
            'textColor': AppColors.success,
          };
        case BoardStatus.checkedOut:
          return {
            'label': 'Đang dùng',
            'bgColor': AppColors.infoLight,
            'textColor': AppColors.info,
          };
        case BoardStatus.inRepair:
          return {
            'label': 'Đang sửa',
            'bgColor': AppColors.infoLight,
            'textColor': AppColors.info,
          };
        case BoardStatus.damaged:
          return {
            'label': 'Hỏng',
            'bgColor': AppColors.errorLight,
            'textColor': AppColors.error,
          };
        case BoardStatus.lost:
          return {
            'label': 'Thất lạc',
            'bgColor': AppColors.errorLight,
            'textColor': AppColors.error,
          };
        case BoardStatus.archived:
          return {
            'label': 'Lưu trữ',
            'bgColor': const Color(0xFFF1F5F9),
            'textColor': const Color(0xFF64748B),
          };
        case BoardStatus.maintenance:
          return {
            'label': 'Bảo trì',
            'bgColor': AppColors.warningLight,
            'textColor': AppColors.warning,
          };
      }
    } else if (status is AttendanceStatus) {
      switch (status as AttendanceStatus) {
        case AttendanceStatus.onTime:
          return {
            'label': 'Đúng giờ',
            'bgColor': AppColors.successLight,
            'textColor': AppColors.success,
          };
        case AttendanceStatus.late:
          return {
            'label': 'Muộn',
            'bgColor': AppColors.warningLight,
            'textColor': AppColors.warning,
          };
        case AttendanceStatus.absent:
          return {
            'label': 'Vắng',
            'bgColor': AppColors.errorLight,
            'textColor': AppColors.error,
          };
        case AttendanceStatus.fieldWork:
          return {
            'label': 'Đi công trình',
            'bgColor': const Color(0xFFFFFBEB),
            'textColor': const Color(0xFFD97706),
          };
      }
    }

    return {
      'label': 'Không rõ',
      'bgColor': Colors.grey[200],
      'textColor': Colors.grey[700],
    };
  }

  @override
  Widget build(BuildContext context) {
    final config = _getStatusConfig();
    final isSmall = size == 'sm';

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? 8 : 12,
        vertical: isSmall ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: config['bgColor'],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        config['label'],
        style: TextStyle(
          color: config['textColor'],
          fontSize: isSmall ? 11 : 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
