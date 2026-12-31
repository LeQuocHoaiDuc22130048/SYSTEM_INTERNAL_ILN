import 'package:flutter/material.dart';

class InverterActiveCheckout {
  final String checkoutId;
  final String takenBy;
  final String takenByName;
  final String? takenByEmployeeCode;
  final DateTime? takenAt;
  final String? repairOrderId;
  final String? purpose;
  final String? customerOrProject;
  final String? notes;

  const InverterActiveCheckout({
    required this.checkoutId,
    required this.takenBy,
    required this.takenByName,
    this.takenByEmployeeCode,
    this.takenAt,
    this.repairOrderId,
    this.purpose,
    this.customerOrProject,
    this.notes,
  });

  factory InverterActiveCheckout.fromJson(Map<String, dynamic> json) {
    return InverterActiveCheckout(
      checkoutId: (json['checkoutId'] ?? '').toString(),
      takenBy: (json['takenBy'] ?? '').toString(),
      takenByName: (json['takenByName'] ?? 'Không xác định').toString(),
      takenByEmployeeCode: json['takenByEmployeeCode']?.toString(),
      takenAt: json['takenAt'] != null
          ? DateTime.tryParse(json['takenAt'].toString())
          : null,
      repairOrderId: json['repairOrderId']?.toString(),
      purpose: json['purpose']?.toString(),
      customerOrProject: json['customerOrProject']?.toString(),
      notes: json['notes']?.toString(),
    );
  }
}

class InverterItem {
  final String id;
  final String qrCode;
  final String name;
  final String? brand;
  final String? model;
  final String? powerRating;
  final String? voltageSpec;
  final String? serialNumber;
  final String conditionStatus;
  final String status;
  final String? location;
  final String? currentLocationId;
  final String? currentLocationCode;
  final String? currentLocationName;
  final String? sourceRepairOrderId;
  final String? sourceOrderCode;
  final String? customerId;
  final String? customerName;
  final String? customerPhone;
  final String? receivedDate;
  final String? description;
  final String? note;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final InverterActiveCheckout? activeCheckoutInfo;

  const InverterItem({
    required this.id,
    required this.qrCode,
    required this.name,
    this.brand,
    this.model,
    this.powerRating,
    this.voltageSpec,
    this.serialNumber,
    this.conditionStatus = 'LIKENEW',
    this.status = 'AVAILABLE',
    this.location,
    this.currentLocationId,
    this.currentLocationCode,
    this.currentLocationName,
    this.sourceRepairOrderId,
    this.sourceOrderCode,
    this.customerId,
    this.customerName,
    this.customerPhone,
    this.receivedDate,
    this.description,
    this.note,
    this.createdAt,
    this.updatedAt,
    this.activeCheckoutInfo,
  });

  factory InverterItem.fromJson(Map<String, dynamic> json) {
    final activeRaw = json['activeCheckoutInfo'];
    return InverterItem(
      id: (json['id'] ?? '').toString(),
      qrCode: (json['qrCode'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      brand: json['brand']?.toString(),
      model: json['model']?.toString(),
      powerRating: json['powerRating']?.toString(),
      voltageSpec: json['voltageSpec']?.toString(),
      serialNumber: json['serialNumber']?.toString(),
      conditionStatus: (json['conditionStatus'] ?? 'LIKENEW').toString(),
      status: (json['status'] ?? 'AVAILABLE').toString(),
      location: json['location']?.toString(),
      currentLocationId: json['currentLocationId']?.toString(),
      currentLocationCode: json['currentLocationCode']?.toString(),
      currentLocationName: json['currentLocationName']?.toString(),
      sourceRepairOrderId: json['sourceRepairOrderId']?.toString(),
      sourceOrderCode: json['sourceOrderCode']?.toString(),
      customerId: json['customerId']?.toString(),
      customerName: json['customerName']?.toString(),
      customerPhone: json['customerPhone']?.toString(),
      receivedDate: json['receivedDate']?.toString(),
      description: json['description']?.toString(),
      note: json['note']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
      activeCheckoutInfo: activeRaw is Map<String, dynamic>
          ? InverterActiveCheckout.fromJson(activeRaw)
          : null,
    );
  }

  String get displayLocation =>
      (currentLocationCode?.isNotEmpty == true
          ? currentLocationCode
          : location) ??
      'Chưa xếp kệ';

  String get specSummary {
    final parts = [
      if (brand != null && brand!.isNotEmpty) brand!,
      if (powerRating != null && powerRating!.isNotEmpty) powerRating!,
      if (voltageSpec != null && voltageSpec!.isNotEmpty) voltageSpec!,
    ];
    return parts.isEmpty ? 'Biến tần công nghiệp' : parts.join(' · ');
  }

  static String statusLabel(String status) {
    switch (status) {
      case 'AVAILABLE':
        return 'Sẵn sàng';
      case 'CHECKED_OUT':
        return 'Đang xuất / mượn';
      case 'MAINTENANCE':
        return 'Bảo trì';
      case 'SOLD':
        return 'Đã bán';
      case 'SCRAPPED':
        return 'Thanh lý';
      default:
        return status;
    }
  }

  static Color statusColor(String status) {
    switch (status) {
      case 'AVAILABLE':
        return const Color(0xFF16A34A);
      case 'CHECKED_OUT':
        return const Color(0xFFEA580C);
      case 'MAINTENANCE':
        return const Color(0xFFD97706);
      case 'SOLD':
        return const Color(0xFF4F46E5);
      default:
        return const Color(0xFF64748B);
    }
  }

  static String conditionLabel(String condition) {
    switch (condition) {
      case 'NEW':
        return 'Mới 100%';
      case 'LIKENEW':
        return 'Likenew';
      case 'REPAIRED':
        return 'Đã sửa chữa';
      case 'USED':
        return 'Đã qua sử dụng';
      case 'FAULTY':
        return 'Đang lỗi';
      case 'SCRAP':
        return 'Xác máy';
      default:
        return condition;
    }
  }
}

class InverterHistoryItem {
  final String id;
  final String inverterItemId;
  final String inverterName;
  final String qrCode;
  final String takenBy;
  final String takenByName;
  final String? takenByEmployeeCode;
  final DateTime? takenAt;
  final DateTime? returnedAt;
  final String? repairOrderId;
  final String? purpose;
  final String? customerOrProject;
  final String? notes;
  final String checkoutStatus;

  const InverterHistoryItem({
    required this.id,
    required this.inverterItemId,
    required this.inverterName,
    required this.qrCode,
    required this.takenBy,
    required this.takenByName,
    this.takenByEmployeeCode,
    this.takenAt,
    this.returnedAt,
    this.repairOrderId,
    this.purpose,
    this.customerOrProject,
    this.notes,
    this.checkoutStatus = 'OPEN',
  });

  factory InverterHistoryItem.fromJson(Map<String, dynamic> json) {
    return InverterHistoryItem(
      id: (json['id'] ?? '').toString(),
      inverterItemId: (json['inverterId'] ?? json['inverterItemId'] ?? '').toString(),
      inverterName: (json['inverterName'] ?? '').toString(),
      qrCode: (json['qrCode'] ?? '').toString(),
      takenBy: (json['takenBy'] ?? '').toString(),
      takenByName: (json['takenByName'] ?? 'Không xác định').toString(),
      takenByEmployeeCode: json['takenByEmployeeCode']?.toString(),
      takenAt: json['takenAt'] != null
          ? DateTime.tryParse(json['takenAt'].toString())
          : null,
      returnedAt: json['returnedAt'] != null
          ? DateTime.tryParse(json['returnedAt'].toString())
          : null,
      repairOrderId: json['repairOrderId']?.toString(),
      purpose: json['purpose']?.toString(),
      customerOrProject: json['customerOrProject']?.toString(),
      notes: json['notes']?.toString(),
      checkoutStatus: (json['checkoutStatus'] ?? 'OPEN').toString(),
    );
  }
}
