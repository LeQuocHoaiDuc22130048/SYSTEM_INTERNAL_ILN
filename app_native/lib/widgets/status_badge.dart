import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/attendance.dart';
import '../models/board.dart';
import '../models/repair_order.dart';
import '../theme/app_colors.dart';

class StatusBadge extends StatelessWidget {
  final dynamic status;
  final String? size;
  final String? labelOverride;
  final String? hexColor;
  final bool? showIcon;
  final bool? pill;

  const StatusBadge({
    super.key,
    required this.status,
    this.size = 'md',
    this.labelOverride,
    this.hexColor,
    this.showIcon,
    this.pill,
  });

  Color? _parseHex(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final cleaned = raw.trim().replaceFirst('#', '');
    if (cleaned.length != 6) return null;
    final value = int.tryParse('FF$cleaned', radix: 16);
    return value != null ? Color(value) : null;
  }

  IconData? _iconForRepairStatus(RepairOrderStatus repairStatus) {
    switch (repairStatus) {
      case RepairOrderStatus.pending:
      case RepairOrderStatus.waitingForCheck:
        return Icons.access_time_filled_rounded;
      case RepairOrderStatus.checking:
        return LucideIcons.search;
      case RepairOrderStatus.checked:
        return Icons.check_circle_rounded;
      case RepairOrderStatus.inProgress:
        return Icons.build_rounded;
      case RepairOrderStatus.completed:
        return Icons.check_rounded;
      case RepairOrderStatus.delivered:
        return LucideIcons.packageCheck;
      case RepairOrderStatus.cancelled:
        return LucideIcons.circleX;
      case RepairOrderStatus.returned:
        return LucideIcons.rotateCcw;
    }
  }

  Map<String, dynamic> _getStatusConfig() {
    final parsedColor = _parseHex(hexColor);
    if (parsedColor != null &&
        labelOverride != null &&
        labelOverride!.trim().isNotEmpty) {
      return {
        'label': labelOverride!.trim(),
        'bgColor': parsedColor.withValues(alpha: 0.14),
        'textColor': parsedColor,
        'icon': status is RepairOrderStatus
            ? _iconForRepairStatus(status as RepairOrderStatus)
            : null,
      };
    }
    if (status is RepairOrderStatus) {
      final repairStatus = status as RepairOrderStatus;
      final icon = _iconForRepairStatus(repairStatus);
      switch (repairStatus) {
        case RepairOrderStatus.pending:
          return {
            'label': labelOverride?.trim().isNotEmpty == true
                ? labelOverride!.trim()
                : 'Chưa kiểm tra',
            'bgColor': const Color(0xFFFEF3C7),
            'textColor': const Color(0xFF92400E),
            'icon': icon,
          };
        case RepairOrderStatus.waitingForCheck:
          return {
            'label': labelOverride?.trim().isNotEmpty == true
                ? labelOverride!.trim()
                : 'Chờ kiểm tra',
            'bgColor': const Color(0xFFFEF3C7),
            'textColor': const Color(0xFF92400E),
            'icon': icon,
          };
        case RepairOrderStatus.checking:
          return {
            'label': labelOverride?.trim().isNotEmpty == true
                ? labelOverride!.trim()
                : 'Đang kiểm tra',
            'bgColor': const Color(0xFFE0F2FE),
            'textColor': const Color(0xFF0369A1),
            'icon': icon,
          };
        case RepairOrderStatus.checked:
          return {
            'label': labelOverride?.trim().isNotEmpty == true
                ? labelOverride!.trim()
                : 'Đã kiểm tra',
            'bgColor': const Color(0xFFEFF6FF),
            'textColor': const Color(0xFF1D4ED8),
            'icon': icon,
          };
        case RepairOrderStatus.inProgress:
          return {
            'label': labelOverride?.trim().isNotEmpty == true
                ? labelOverride!.trim()
                : 'Đang sửa',
            'bgColor': const Color(0xFFDBEAFE),
            'textColor': const Color(0xFF1E40AF),
            'icon': icon,
          };
        case RepairOrderStatus.completed:
          return {
            'label': labelOverride?.trim().isNotEmpty == true
                ? labelOverride!.trim()
                : 'Hoàn thành',
            'bgColor': const Color(0xFFDCFCE7),
            'textColor': const Color(0xFF166534),
            'icon': icon,
          };
        case RepairOrderStatus.delivered:
          return {
            'label': labelOverride?.trim().isNotEmpty == true
                ? labelOverride!.trim()
                : 'Có thể hoàn thành',
            'bgColor': const Color(0xFFCCFBF1),
            'textColor': const Color(0xFF0F766E),
            'icon': icon,
          };
        case RepairOrderStatus.cancelled:
          return {
            'label': labelOverride?.trim().isNotEmpty == true
                ? labelOverride!.trim()
                : 'Đã hủy',
            'bgColor': const Color(0xFFFEE2E2),
            'textColor': const Color(0xFF991B1B),
            'icon': icon,
          };
        case RepairOrderStatus.returned:
          return {
            'label': labelOverride?.trim().isNotEmpty == true
                ? labelOverride!.trim()
                : 'Đã trả hàng',
            'bgColor': const Color(0xFFFCE7F3),
            'textColor': const Color(0xFFBE185D),
            'icon': icon,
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
    final isRepairStatus = status is RepairOrderStatus;
    final usePill = pill ?? isRepairStatus;
    final iconData = (showIcon ?? isRepairStatus)
        ? config['icon'] as IconData?
        : null;
    final fgColor = config['textColor'] as Color?;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? (usePill ? 9 : 8) : 12,
        vertical: isSmall ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: config['bgColor'] as Color?,
        borderRadius: BorderRadius.circular(usePill ? 999 : 8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconData != null) ...[
            Icon(iconData, size: isSmall ? 12.5 : 14, color: fgColor),
            const SizedBox(width: 4),
          ],
          Text(
            config['label'] as String,
            style: TextStyle(
              color: fgColor,
              fontSize: isSmall ? 11 : 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
