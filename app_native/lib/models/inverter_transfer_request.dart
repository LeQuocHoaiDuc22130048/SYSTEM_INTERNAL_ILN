class InverterTransferRequest {
  final String id;
  final String repairOrderId;
  final String orderCode;
  final String? customerId;
  final String? customerName;
  final String? customerPhone;
  final String? receivedDate;
  final String inverterName;
  final String? brand;
  final String? model;
  final String? powerRating;
  final String? voltageSpec;
  final String? serialNumber;
  final String conditionStatus;
  final String? targetLocation;
  final String? targetLocationId;
  final String? reason;
  final String? note;
  final String status; // PENDING, APPROVED, REJECTED
  final String requestedBy;
  final String requestedByName;
  final String? requestedByEmployeeCode;
  final DateTime? requestedAt;
  final String? reviewedBy;
  final String? reviewedByName;
  final DateTime? reviewedAt;
  final String? reviewNote;
  final String? createdInverterId;
  final String? createdInverterQrCode;

  const InverterTransferRequest({
    required this.id,
    required this.repairOrderId,
    required this.orderCode,
    this.customerId,
    this.customerName,
    this.customerPhone,
    this.receivedDate,
    required this.inverterName,
    this.brand,
    this.model,
    this.powerRating,
    this.voltageSpec,
    this.serialNumber,
    this.conditionStatus = 'REPAIRED',
    this.targetLocation,
    this.targetLocationId,
    this.reason,
    this.note,
    this.status = 'PENDING',
    required this.requestedBy,
    required this.requestedByName,
    this.requestedByEmployeeCode,
    this.requestedAt,
    this.reviewedBy,
    this.reviewedByName,
    this.reviewedAt,
    this.reviewNote,
    this.createdInverterId,
    this.createdInverterQrCode,
  });

  bool get isPending => status == 'PENDING';
  bool get isApproved => status == 'APPROVED';
  bool get isRejected => status == 'REJECTED';

  factory InverterTransferRequest.fromJson(Map<String, dynamic> json) {
    return InverterTransferRequest(
      id: (json['id'] ?? '').toString(),
      repairOrderId: (json['repairOrderId'] ?? '').toString(),
      orderCode: (json['orderCode'] ?? '').toString(),
      customerId: json['customerId']?.toString(),
      customerName: json['customerName']?.toString(),
      customerPhone: json['customerPhone']?.toString(),
      receivedDate: json['receivedDate']?.toString(),
      inverterName: (json['inverterName'] ?? '').toString(),
      brand: json['brand']?.toString(),
      model: json['model']?.toString(),
      powerRating: json['powerRating']?.toString(),
      voltageSpec: json['voltageSpec']?.toString(),
      serialNumber: json['serialNumber']?.toString(),
      conditionStatus: (json['conditionStatus'] ?? 'REPAIRED').toString(),
      targetLocation: json['targetLocation']?.toString(),
      targetLocationId: json['targetLocationId']?.toString(),
      reason: json['reason']?.toString(),
      note: json['note']?.toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      requestedBy: (json['requestedBy'] ?? '').toString(),
      requestedByName: (json['requestedByName'] ?? 'Nhân viên').toString(),
      requestedByEmployeeCode: json['requestedByEmployeeCode']?.toString(),
      requestedAt: json['requestedAt'] != null
          ? DateTime.tryParse(json['requestedAt'].toString())
          : null,
      reviewedBy: json['reviewedBy']?.toString(),
      reviewedByName: json['reviewedByName']?.toString(),
      reviewedAt: json['reviewedAt'] != null
          ? DateTime.tryParse(json['reviewedAt'].toString())
          : null,
      reviewNote: json['reviewNote']?.toString(),
      createdInverterId: json['createdInverterId']?.toString(),
      createdInverterQrCode: json['createdInverterQrCode']?.toString(),
    );
  }
}
