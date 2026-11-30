import 'package:flutter/material.dart';

class RepairWorkflowStep {
  final String id;
  final String stepKey;
  final String name;
  final String? description;
  final String stepType; // MAIN | TERMINAL
  final String mappedStatus;
  final int displayOrder;
  final String color;
  final String icon;
  final bool active;
  final bool isSystem;
  final int orderCount;

  const RepairWorkflowStep({
    required this.id,
    required this.stepKey,
    required this.name,
    this.description,
    required this.stepType,
    required this.mappedStatus,
    required this.displayOrder,
    required this.color,
    required this.icon,
    this.active = true,
    this.isSystem = false,
    this.orderCount = 0,
  });

  bool get isTerminal => stepType.toUpperCase() == 'TERMINAL';

  Color get colorValue {
    final cleaned = color.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      final parsed = int.tryParse('FF$cleaned', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return isTerminal ? const Color(0xFFEF4444) : const Color(0xFF3B82F6);
  }

  factory RepairWorkflowStep.fromJson(Map<String, dynamic> json) {
    return RepairWorkflowStep(
      id: json['id']?.toString() ?? '',
      stepKey: json['stepKey']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      stepType: json['stepType']?.toString().toUpperCase() ?? 'MAIN',
      mappedStatus: json['mappedStatus']?.toString().toUpperCase() ?? 'PENDING',
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 1,
      color: json['color']?.toString() ?? '#3B82F6',
      icon: json['icon']?.toString() ?? 'wrench',
      active: json['active'] != false,
      isSystem: json['isSystem'] == true,
      orderCount: (json['orderCount'] as num?)?.toInt() ?? 0,
    );
  }

  static const List<RepairWorkflowStep> defaults = [
    RepairWorkflowStep(
      id: 'a1000000-0000-4000-8000-000000000001',
      stepKey: 'PENDING',
      name: 'Chưa kiểm tra',
      description: 'Thiết bị mới tiếp nhận, đang chờ kỹ thuật viên kiểm tra ban đầu',
      stepType: 'MAIN',
      mappedStatus: 'PENDING',
      displayOrder: 1,
      color: '#F59E0B',
      icon: 'inbox',
      active: true,
      isSystem: true,
    ),
    RepairWorkflowStep(
      id: 'a1000000-0000-4000-8000-000000000002',
      stepKey: 'CHECKING',
      name: 'Đang kiểm tra',
      description: 'Kỹ thuật viên đang đo kiểm, xác định nguyên nhân hư hỏng',
      stepType: 'MAIN',
      mappedStatus: 'CHECKING',
      displayOrder: 2,
      color: '#3B82F6',
      icon: 'search',
      active: true,
      isSystem: true,
    ),
    RepairWorkflowStep(
      id: 'a1000000-0000-4000-8000-000000000003',
      stepKey: 'IN_PROGRESS',
      name: 'Đang sửa',
      description: 'Đang thay thế linh kiện và khắc phục lỗi kỹ thuật',
      stepType: 'MAIN',
      mappedStatus: 'IN_PROGRESS',
      displayOrder: 3,
      color: '#8B5CF6',
      icon: 'wrench',
      active: true,
      isSystem: true,
    ),
    RepairWorkflowStep(
      id: 'a1000000-0000-4000-8000-000000000004',
      stepKey: 'COMPLETED',
      name: 'Hoàn thành',
      description: 'Đã hoàn thành sửa chữa và kiểm thử vận hành thiết bị',
      stepType: 'MAIN',
      mappedStatus: 'COMPLETED',
      displayOrder: 4,
      color: '#10B981',
      icon: 'check-circle',
      active: true,
      isSystem: true,
    ),
    RepairWorkflowStep(
      id: 'a1000000-0000-4000-8000-000000000005',
      stepKey: 'READY_TO_COMPLETE',
      name: 'Có thể hoàn thành',
      description: 'Thiết bị sẵn sàng hoàn tất và bàn giao cho khách hàng',
      stepType: 'MAIN',
      mappedStatus: 'DELIVERED',
      displayOrder: 5,
      color: '#0D9488',
      icon: 'package-check',
      active: true,
      isSystem: true,
    ),
    RepairWorkflowStep(
      id: 'a1000000-0000-4000-8000-000000000101',
      stepKey: 'CANCELLED',
      name: 'Đã hủy',
      description: 'Đơn sửa chữa đã hủy xử lý',
      stepType: 'TERMINAL',
      mappedStatus: 'CANCELLED',
      displayOrder: 100,
      color: '#EF4444',
      icon: 'x-circle',
      active: true,
      isSystem: true,
    ),
    RepairWorkflowStep(
      id: 'a1000000-0000-4000-8000-000000000102',
      stepKey: 'RETURNED',
      name: 'Đã trả hàng',
      description: 'Đã hoàn trả thiết bị cho khách hàng',
      stepType: 'TERMINAL',
      mappedStatus: 'RETURNED',
      displayOrder: 101,
      color: '#EC4899',
      icon: 'rotate-ccw',
      active: true,
      isSystem: true,
    ),
  ];
}
