import 'package:flutter/foundation.dart';

import '../models/attendance.dart';
import '../models/board.dart';
import '../models/repair_device.dart';
import '../models/repair_order.dart';
import '../models/repair_workflow_step.dart';
import '../models/board_history_item.dart';
import '../models/user.dart';
import '../models/part_checkout.dart';
import '../models/part.dart';
import '../models/inverter.dart';
import '../models/inverter_transfer_request.dart';
import '../models/store_location.dart';
import '../models/app_banner.dart';
import '../models/customer.dart';
import 'api_client.dart';

class BackendDataProvider extends ChangeNotifier {
  final ApiClient api;
  int fieldWorkRevision = 0;

  BackendDataProvider({required this.api});

  List<User> employees = [];
  List<RepairOrder> repairOrders = [];
  List<RepairWorkflowStep> repairWorkflowSteps = List<RepairWorkflowStep>.from(
    RepairWorkflowStep.defaults,
  );
  int repairOrdersTotal = 0;
  bool hasMoreRepairOrders = false;
  bool isLoadingMoreRepairOrders = false;
  String? repairOrdersPageError;
  int _repairOrdersPage = 0;
  int _repairOrdersPageSize = 200;
  int _repairOrdersGeneration = 0;
  List<Board> boards = [];
  List<InverterItem> inverters = [];
  List<InverterTransferRequest> inverterTransferRequests = [];
  List<User> repairAssignees = [];
  List<Part> parts = [];
  List<StoreLocation> locations = [];
  List<AttendanceRecord> attendanceRecords = [];
  List<AppBanner> banners = [];
  EmployeeHistoryData? myAttendanceHistory;
  MyTodayAttendance? myTodayAttendance;
  bool isLoadingMyAttendance = false;
  MonthlyAttendanceData? monthlyAttendance;
  bool isLoadingMonthlyAttendance = false;
  String? monthlyAttendanceError;
  bool isLoadingBanners = false;

  bool isLoading = false;
  String? error;

  int get pendingInverterTransfersCount =>
      inverterTransferRequests.where((r) => r.isPending).length;

  void clear() {
    employees = [];
    repairAssignees = [];
    repairOrders = [];
    _repairOrdersGeneration++;
    _repairOrdersPageSize = 200;
    repairOrdersTotal = 0;
    hasMoreRepairOrders = false;
    isLoadingMoreRepairOrders = false;
    repairOrdersPageError = null;
    boards = [];
    inverters = [];
    inverterTransferRequests = [];
    parts = [];
    locations = [];
    attendanceRecords = [];
    banners = [];
    myAttendanceHistory = null;
    myTodayAttendance = null;
    isLoadingMyAttendance = false;
    monthlyAttendance = null;
    isLoadingMonthlyAttendance = false;
    monthlyAttendanceError = null;
    isLoadingBanners = false;
    isLoading = false;
    error = null;
    notifyListeners();
  }

  Future<void> loadAll({bool isManagerOrAbove = false}) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final futures = <Future>[
        loadRepairOrders(notify: false),
        loadBoards(notify: false),
        loadParts(notify: false),
        loadLocations(notify: false),
        loadBanners(notify: false),
      ];

      if (isManagerOrAbove) {
        futures.addAll([
          loadEmployees(notify: false),
          loadAttendance(notify: false),
        ]);
      } else {
        futures.add(loadMyAttendance(notify: false));
      }

      await Future.wait(futures);
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Không thể tải dữ liệu từ backend.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadEmployees({bool notify = true}) async {
    final data = await api.get(
      '/api/v1/employees',
      queryParameters: {'size': 200},
    );
    employees = _content(data).map(User.fromJson).toList();
    if (notify) notifyListeners();
  }

  Future<void> loadRepairAssignees() async {
    final data = await api.get('/api/v1/employees/repair-assignees');
    repairAssignees = _content(data).map(User.fromJson).toList();
    notifyListeners();
  }

  Future<void> loadRepairOrders({
    bool notify = true,
    int? pageSize,
  }) async {
    final requestedPageSize = pageSize ?? _repairOrdersPageSize;
    final generation = ++_repairOrdersGeneration;
    isLoadingMoreRepairOrders = false;
    repairOrdersPageError = null;
    isLoading = true;
    error = null;
    if (notify) notifyListeners();

    try {
      final data = await api.get(
        '/api/v1/repair-orders',
        queryParameters: {'page': 0, 'size': requestedPageSize},
      );
      if (generation != _repairOrdersGeneration) return;
      repairOrders = _content(data).map(RepairOrder.fromJson).toList();
      _repairOrdersPage = 0;
      _repairOrdersPageSize = requestedPageSize;
      _updateRepairOrdersPage(data);
      error = null;
    } on ApiException catch (e) {
      if (generation != _repairOrdersGeneration) return;
      error = e.message;
    } catch (_) {
      if (generation != _repairOrdersGeneration) return;
      error = 'Không thể tải dữ liệu từ backend.';
    } finally {
      if (generation == _repairOrdersGeneration) {
        isLoading = false;
        if (notify) notifyListeners();
      }
    }
  }

  void _updateRepairOrdersPage(dynamic data) {
    repairOrdersTotal = data is Map && data['totalElements'] is num
        ? (data['totalElements'] as num).toInt()
        : repairOrders.length;
    hasMoreRepairOrders = data is Map && data['last'] is bool
        ? data['last'] == false
        : repairOrders.length < repairOrdersTotal;
  }

  Future<void> loadMoreRepairOrders() async {
    if (isLoading || isLoadingMoreRepairOrders || !hasMoreRepairOrders) return;
    final generation = _repairOrdersGeneration;
    isLoadingMoreRepairOrders = true;
    repairOrdersPageError = null;
    notifyListeners();
    try {
      final data = await api.get(
        '/api/v1/repair-orders',
        queryParameters: {
          'page': _repairOrdersPage + 1,
          'size': _repairOrdersPageSize,
        },
      );
      if (generation != _repairOrdersGeneration) return;
      final incoming = _content(data).map(RepairOrder.fromJson).toList();
      final ids = repairOrders.map((order) => order.id).toSet();
      repairOrders = [
        ...repairOrders,
        ...incoming.where((order) => ids.add(order.id)),
      ];
      _repairOrdersPage++;
      _updateRepairOrdersPage(data);
      if (incoming.isEmpty) hasMoreRepairOrders = false;
    } on ApiException catch (e) {
      if (generation != _repairOrdersGeneration) return;
      repairOrdersPageError = e.message;
    } catch (_) {
      if (generation != _repairOrdersGeneration) return;
      repairOrdersPageError = 'Không thể tải thêm đơn hàng.';
    } finally {
      if (generation == _repairOrdersGeneration) {
        isLoadingMoreRepairOrders = false;
        notifyListeners();
      }
    }
  }

  Future<RepairOrder> createRepairOrder({
    String? customerName,
    String? customerPhone,
    String? customerId,
    required List<RepairDevice> devices,
  }) async {
    final Map<String, dynamic> body = {
      'devices': devices.map((d) => d.toRequestJson()).toList(),
    };
    if (customerId != null && customerId.isNotEmpty) {
      body['customerId'] = customerId;
    } else {
      body['customerName'] = customerName ?? '';
      if (customerPhone != null && customerPhone.isNotEmpty) {
        body['customerPhone'] = customerPhone;
      }
    }
    final data = await api.post(
      '/api/v1/repair-orders',
      body: body,
    );
    return RepairOrder.fromJson(data as Map<String, dynamic>);
  }

  Future<void> updateRepairOrder(
    String orderId, {
    required String customerName,
    String? customerPhone,
    required List<RepairDevice> devices,
    String? note,
    bool reload = true,
  }) async {
    await api.put(
      '/api/v1/repair-orders/$orderId',
      body: {
        'customerName': customerName,
        if (customerPhone != null && customerPhone.isNotEmpty)
          'customerPhone': customerPhone,
        'devices': devices.map((d) => d.toRequestJson()).toList(),
        'note': note,
      },
    );
    if (reload) await loadRepairOrders();
  }

  Future<void> uploadRepairMedia(
    String orderId, {
    required Uint8List bytes,
    required String filename,
    required bool isVideo,
  }) async {
    await api.postMultipart(
      '/api/v1/repair-orders/$orderId/media',
      fields: {'type': isVideo ? 'VIDEO' : 'IMAGE'},
      filename: filename,
      bytes: bytes,
      timeout: isVideo ? const Duration(minutes: 5) : const Duration(seconds: 60),
    );
  }

  Future<void> deleteRepairMedia(
    String orderId, {
    required String mediaId,
    bool reload = true,
  }) async {
    await api.delete('/api/v1/repair-orders/media/$mediaId');
    if (reload) await loadRepairOrders();
  }

  Future<void> assignRepairOrder(
    String orderId, {
    required List<String> technicianIds,
    String? note,
    bool reload = true,
  }) async {
    await api.put(
      '/api/v1/repair-orders/$orderId/assign',
      body: {
        'technicianIds': technicianIds,
        if (technicianIds.isNotEmpty) 'technicianId': technicianIds.first,
        'note': note,
      },
    );
    if (reload) await loadRepairOrders();
  }

  Future<List<RepairWorkflowStep>> loadRepairWorkflowSteps({
    bool includeInactive = false,
    bool notify = true,
  }) async {
    try {
      final data = await api.get(
        '/api/v1/repair-workflow/steps',
        queryParameters: {'includeInactive': includeInactive},
      );
      if (data is List && data.isNotEmpty) {
        repairWorkflowSteps = data
            .whereType<Map<String, dynamic>>()
            .map(RepairWorkflowStep.fromJson)
            .toList();
        if (notify) notifyListeners();
      }
    } catch (_) {
      // Keep default or previously cached steps on transient error
    }
    return repairWorkflowSteps;
  }

  Future<String> uploadRepairStatusMedia(
    String orderId, {
    required Uint8List bytes,
    required String filename,
    String? caption,
    bool isVideo = false,
  }) async {
    final data = await api.postMultipart(
      '/api/v1/repair-orders/$orderId/status-media',
      fields: {
        'type': isVideo ? 'VIDEO' : 'IMAGE',
        if (caption != null && caption.trim().isNotEmpty)
          'caption': caption.trim(),
      },
      filename: filename,
      bytes: bytes,
      timeout: isVideo ? const Duration(minutes: 5) : const Duration(seconds: 60),
    );
    if (data is Map<String, dynamic> && data['id'] != null) {
      return data['id'].toString();
    }
    throw StateError('Không nhận được mã tệp sau khi tải lên');
  }

  Future<void> updateRepairOrderStatus(
    String orderId, {
    required String status,
    String? workflowStepId,
    String? note,
    List<String>? mediaIds,
    bool reload = true,
  }) async {
    await api.patch(
      '/api/v1/repair-orders/$orderId/status',
      body: {
        'status': status,
        if (workflowStepId != null && workflowStepId.isNotEmpty)
          'workflowStepId': workflowStepId,
        'note': note,
        if (mediaIds != null && mediaIds.isNotEmpty) 'mediaIds': mediaIds,
      },
    );
    if (reload) await loadRepairOrders();
  }

  Future<void> loadBoards({bool notify = true}) async {
    final data = await api.get(
      '/api/v1/boards',
      queryParameters: {'size': 200},
    );
    boards = _content(data).map(Board.fromJson).toList();
    if (notify) notifyListeners();
  }

  Future<void> loadAttendance({bool notify = true}) async {
    final data = await api.get('/api/v1/attendance/report');
    if (data is List) {
      attendanceRecords = data
          .whereType<Map<String, dynamic>>()
          .map(AttendanceRecord.fromDailyJson)
          .toList();
    } else {
      attendanceRecords = _content(
        data,
      ).map(AttendanceRecord.fromJson).toList();
    }
    if (notify) notifyListeners();
  }

  Future<MonthlyAttendanceData?> loadMonthlyAttendance({
    required int year,
    required int month,
    bool notify = true,
  }) async {
    isLoadingMonthlyAttendance = true;
    monthlyAttendanceError = null;
    if (notify) notifyListeners();

    try {
      final data = await api.get(
        '/api/attendance/monthly',
        queryParameters: {'year': year, 'month': month},
      );
      if (data is Map<String, dynamic>) {
        monthlyAttendance = MonthlyAttendanceData.fromJson(
          data,
          year: year,
          month: month,
        );
      } else if (data is Map) {
        monthlyAttendance = MonthlyAttendanceData.fromJson(
          Map<String, dynamic>.from(data),
          year: year,
          month: month,
        );
      } else {
        monthlyAttendance = MonthlyAttendanceData(
          year: year,
          month: month,
          employees: const [],
        );
      }
      return monthlyAttendance;
    } on ApiException catch (e) {
      monthlyAttendanceError = e.message;
      rethrow;
    } catch (_) {
      monthlyAttendanceError = 'Không thể tải bảng chấm công tháng $month/$year.';
      rethrow;
    } finally {
      isLoadingMonthlyAttendance = false;
      if (notify) notifyListeners();
    }
  }

  Future<EmployeeHistoryData> fetchEmployeeMonthlyLogs(
    String employeeId, {
    required int year,
    required int month,
  }) async {
    final data = await api.get(
      '/api/attendance/$employeeId/logs',
      queryParameters: {'year': year, 'month': month},
    );
    if (data is Map<String, dynamic>) {
      return EmployeeHistoryData.fromJson(data);
    }
    if (data is Map) {
      return EmployeeHistoryData.fromJson(Map<String, dynamic>.from(data));
    }
    throw ApiException(500, 'Dữ liệu lịch sử chấm công không hợp lệ.');
  }

  Future<void> saveManualAttendanceRecord({
    required String employeeId,
    required String type,
    required String checkTimeIso,
    required String note,
  }) async {
    await api.post(
      '/api/v1/attendance/manual',
      body: {
        'employeeId': employeeId,
        'type': type,
        'checkTime': checkTimeIso,
        'note': note,
      },
    );
  }

  Future<void> updateAttendanceRecord({
    required String recordId,
    required String checkTimeIso,
    required String note,
    bool isValid = true,
  }) async {
    await api.put(
      '/api/v1/attendance/records/$recordId',
      body: {
        'checkTime': checkTimeIso,
        'isValid': isValid,
        'note': note,
      },
    );
  }

  Future<void> deleteAttendanceRecord(String recordId) async {
    await api.delete('/api/v1/attendance/records/$recordId');
  }

  Future<void> loadMyTodayAttendance({bool notify = true}) async {
    final data = await api.get('/api/v1/attendance/me/today');
    if (data is! Map<String, dynamic>) {
      throw StateError('Invalid attendance response');
    }
    myTodayAttendance = MyTodayAttendance.fromJson(data);
    if (notify) notifyListeners();
  }

  Future<void> loadMyAttendance({
    String? employeeId,
    int? year,
    int? month,
    bool notify = true,
  }) async {
    isLoadingMyAttendance = true;
    if (notify) notifyListeners();

    final now = DateTime.now();
    final targetYear = year ?? now.year;
    final targetMonth = month ?? now.month;

    try {
      // 1. Tải trạng thái hôm nay của tài khoản cá nhân
      try {
        final todayData = await api.get('/api/v1/attendance/me/today');
        if (todayData is Map<String, dynamic>) {
          myTodayAttendance = MyTodayAttendance.fromJson(todayData);
        }
      } catch (e) {
        debugPrint('loadMyAttendance today error: $e');
      }

      // 2. Tải lịch sử các ngày chấm công trong tháng
      try {
        dynamic logsData;
        try {
          logsData = await api.get(
            '/api/attendance/me/logs',
            queryParameters: {'year': targetYear, 'month': targetMonth},
          );
        } catch (_) {
          if (employeeId != null && employeeId.isNotEmpty) {
            logsData = await api.get(
              '/api/attendance/$employeeId/logs',
              queryParameters: {'year': targetYear, 'month': targetMonth},
            );
          }
        }

        if (logsData is Map<String, dynamic>) {
          myAttendanceHistory = EmployeeHistoryData.fromJson(logsData);
        }
      } catch (e) {
        debugPrint('loadMyAttendance logs error: $e');
      }
    } finally {
      isLoadingMyAttendance = false;
      if (notify) notifyListeners();
    }
  }

  Future<FieldWorkDay> saveFieldWork(DateTime date, String note) async {
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final res = await api.put(
      '/api/attendance/me/field-work/$dateStr',
      body: {'note': note.trim()},
    );
    final data =
        res is Map<String, dynamic> && res['data'] is Map<String, dynamic>
        ? res['data'] as Map<String, dynamic>
        : (res is Map<String, dynamic> ? res : <String, dynamic>{});
    final saved = FieldWorkDay.fromJson(data);
    fieldWorkRevision++;
    await loadMyTodayAttendance(notify: false);
    await loadMyAttendance(year: date.year, month: date.month, notify: true);
    return saved;
  }

  Future<void> removeFieldWork(DateTime date) async {
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    await api.delete('/api/attendance/me/field-work/$dateStr');
    fieldWorkRevision++;
    await loadMyTodayAttendance(notify: false);
    await loadMyAttendance(year: date.year, month: date.month, notify: true);
  }

  Future<List<FieldWorkDay>> getFieldWorkDays({
    DateTime? from,
    DateTime? to,
  }) async {
    final params = <String, dynamic>{};
    if (from != null) {
      params['from'] =
          '${from.year.toString().padLeft(4, '0')}-${from.month.toString().padLeft(2, '0')}-${from.day.toString().padLeft(2, '0')}';
    }
    if (to != null) {
      params['to'] =
          '${to.year.toString().padLeft(4, '0')}-${to.month.toString().padLeft(2, '0')}-${to.day.toString().padLeft(2, '0')}';
    }
    final res = await api.get(
      '/api/attendance/me/field-work',
      queryParameters: params,
    );
    final list = res is Map<String, dynamic> && res['data'] is List
        ? res['data'] as List
        : (res is List ? res : []);
    return list
        .map((e) => FieldWorkDay.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<FieldWorkDay>> getPendingFieldWork() async {
    final res = await api.get('/api/attendance/field-work/pending');
    final list = res is Map<String, dynamic>
        ? res['data'] as List
        : res as List;
    return list
        .map((e) => FieldWorkDay.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> reviewFieldWork(String id, bool approve, int version) async {
    await api.put(
      '/api/attendance/field-work/$id/review',
      body: {'approve': approve, 'version': version},
    );
    fieldWorkRevision++;
    notifyListeners();
  }

  Future<User> createSystemAccount({
    required String username,
    required String password,
    required String fullName,
    required UserRole role,
    String? department,
    String? phone,
    String? address,
    String? employeeCode,
  }) async {
    final trimmedDepartment = department?.trim();
    final trimmedPhone = phone?.trim();
    final trimmedAddress = address?.trim();
    final trimmedEmployeeCode = employeeCode?.trim();

    final data = await api.post(
      '/api/v1/auth/users',
      body: {
        'username': username.trim(),
        'password': password,
        'fullName': fullName.trim(),
        'role': role.backendCode,
        if (trimmedDepartment != null && trimmedDepartment.isNotEmpty)
          'department': trimmedDepartment,
        if (trimmedPhone != null && trimmedPhone.isNotEmpty)
          'phone': trimmedPhone,
        if (trimmedAddress != null && trimmedAddress.isNotEmpty)
          'address': trimmedAddress,
        if (trimmedEmployeeCode != null && trimmedEmployeeCode.isNotEmpty)
          'employeeCode': trimmedEmployeeCode,
      },
    );
    final created = User.fromJson(
      data is Map<String, dynamic> ? data : const <String, dynamic>{},
    );
    await loadEmployees();
    return created;
  }

  Future<void> updateEmployee(String id, Map<String, dynamic> data) async {
    await api.patch('/api/v1/employees/$id', body: data);
    await loadEmployees();
  }

  Future<void> enrollFace(
    String id, {
    required String faceImageBase64,
    required String imageContentType,
    List<Map<String, String>>? samples,
  }) async {
    await api.post(
      '/api/v1/employees/$id/face',
      body: {
        'faceImageBase64': faceImageBase64,
        'imageContentType': imageContentType,
        if (samples != null && samples.isNotEmpty) 'samples': samples,
      },
      timeout: const Duration(seconds: 60),
    );
    await loadEmployees();
  }

  Future<void> deleteFace(String id) async {
    await api.delete('/api/v1/employees/$id/face');
    await loadEmployees();
  }

  Future<void> deleteBoard(Board board) async {
    await api.delete('/api/v1/boards/${board.id}');
    await loadBoards();
  }

  Future<void> deleteRepairOrder(String orderId) async {
    await api.delete('/api/v1/repair-orders/$orderId');
    await loadRepairOrders();
  }

  Future<RepairOrder> linkRepairOrderCustomer(
    String orderId, {
    required String customerId,
    required String reason,
    bool reload = true,
  }) async {
    final data = await api.put(
      '/api/v1/repair-orders/$orderId/customer',
      body: {
        'customerId': customerId,
        'reason': reason.trim(),
      },
    );
    if (reload) await loadRepairOrders();
    return RepairOrder.fromJson(data as Map<String, dynamic>);
  }

  Future<CustomerPage> searchCustomers({
    String? search,
    String? keyword,
    bool? active,
    CustomerType? type,
    int page = 0,
    int size = 20,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'size': size.clamp(1, 50),
    };
    final q = (search ?? keyword)?.trim();
    if (q != null && q.isNotEmpty) {
      query['keyword'] = q;
    }
    if (active != null) {
      query['active'] = active;
    }
    if (type != null) {
      query['type'] = type.backendValue;
    }

    final data = await api.get('/api/v1/customers', queryParameters: query);
    if (data is Map<String, dynamic>) {
      return CustomerPage.fromJson(data);
    }
    return const CustomerPage(
      content: [],
      number: 0,
      size: 20,
      totalElements: 0,
      totalPages: 0,
      last: true,
    );
  }

  Future<Customer> getCustomer(String id) async {
    final data = await api.get('/api/v1/customers/$id');
    return Customer.fromJson(data as Map<String, dynamic>);
  }

  Future<Customer> createCustomer({
    required String name,
    required CustomerType type,
    String? phone,
    String? email,
    String? address,
    String? taxCode,
    String? notes,
  }) async {
    final body = {
      'customerName': name.trim(),
      'type': type.backendValue,
      'phone': (phone != null && phone.trim().isNotEmpty) ? phone.trim() : null,
      'email': (email != null && email.trim().isNotEmpty) ? email.trim() : null,
      'address': (address != null && address.trim().isNotEmpty) ? address.trim() : null,
      'taxCode': (taxCode != null && taxCode.trim().isNotEmpty) ? taxCode.trim() : null,
      'notes': (notes != null && notes.trim().isNotEmpty) ? notes.trim() : null,
    };
    final data = await api.post('/api/v1/customers', body: body);
    return Customer.fromJson(data as Map<String, dynamic>);
  }

  Future<Customer> updateCustomer(
    String id, {
    required String name,
    required CustomerType type,
    String? phone,
    String? email,
    String? address,
    String? taxCode,
    String? notes,
  }) async {
    final body = {
      'customerName': name.trim(),
      'type': type.backendValue,
      'phone': (phone != null && phone.trim().isNotEmpty) ? phone.trim() : null,
      'email': (email != null && email.trim().isNotEmpty) ? email.trim() : null,
      'address': (address != null && address.trim().isNotEmpty) ? address.trim() : null,
      'taxCode': (taxCode != null && taxCode.trim().isNotEmpty) ? taxCode.trim() : null,
      'notes': (notes != null && notes.trim().isNotEmpty) ? notes.trim() : null,
    };
    final data = await api.put('/api/v1/customers/$id', body: body);
    return Customer.fromJson(data as Map<String, dynamic>);
  }

  Future<Customer> updateCustomerStatus(String id, bool active) async {
    final data = await api.patch('/api/v1/customers/$id/status', body: {'active': active});
    return Customer.fromJson(data as Map<String, dynamic>);
  }

  Future<List<RepairOrder>> getRepairOrdersByCustomer(
    String customerId, {
    int page = 0,
    int size = 20,
  }) async {
    final data = await api.get(
      '/api/v1/repair-orders',
      queryParameters: {
        'customerId': customerId,
        'page': page,
        'size': size.clamp(1, 50),
      },
    );
    return _content(data).map(RepairOrder.fromJson).toList();
  }

  Future<void> checkoutBoard(
    String boardId, {
    String? repairOrderId,
    String? note,
    int? quantity,
    String? repairBrand,
    bool reload = true,
  }) async {
    await api.post(
      '/api/v1/boards/$boardId/checkout',
      body: {
        'repairOrderId': repairOrderId,
        'note': note,
        'quantity': ?quantity,
        if (repairBrand != null && repairBrand.isNotEmpty)
          'repairBrand': repairBrand,
      },
    );
    if (reload) await loadBoards();
  }

  Future<void> returnBoard(
    String boardId, {
    String? checkoutId,
    String? notes,
    String returnType = 'FULL',
    int? returnQuantity,
    String? reason,
    bool reload = true,
  }) async {
    final body = <String, dynamic>{'returnType': returnType};
    if (checkoutId != null && checkoutId.isNotEmpty) {
      body['checkoutId'] = checkoutId;
    }
    if (notes != null && notes.isNotEmpty) body['notes'] = notes;
    if (reason != null && reason.isNotEmpty) body['reason'] = reason;
    if (returnType == 'PARTIAL' && returnQuantity != null) {
      body['returnQuantity'] = returnQuantity;
    }
    await api.patch('/api/v1/boards/$boardId/return', body: body);
    if (reload) await loadBoards();
  }

  Future<List<BoardHistoryItem>> getBoardHistory(String boardId) async {
    final data = await api.get('/api/v1/boards/$boardId/history');
    return _content(data).map(BoardHistoryItem.fromJson).toList();
  }

  // ── Kho Biến Tần & Yêu cầu chuyển kho ─────────────────────────

  Future<void> loadInverters({bool notify = true}) async {
    try {
      final data = await api.get(
        '/api/v1/inverters',
        queryParameters: {'size': 200},
      );
      inverters = _content(data).map(InverterItem.fromJson).toList();
    } catch (e, stack) {
      debugPrint('Error loading inverters: $e\n$stack');
    }
    if (notify) notifyListeners();
  }

  Future<List<InverterItem>> createInverters({
    required String serialNumber,
    String? name,
    String? brand,
    String? model,
    String? powerRating,
    String? voltageSpec,
    String conditionStatus = 'LIKENEW',
    String? location,
    String? sourceOrderCode,
    String? customerId,
    String? customerName,
    String? customerPhone,
    String? receivedDate,
    String? description,
    String? note,
    int quantity = 1,
    bool reload = true,
  }) async {
    final data = await api.post(
      '/api/v1/inverters',
      body: {
        'serialNumber': serialNumber.trim(),
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (brand != null && brand.trim().isNotEmpty) 'brand': brand.trim(),
        if (model != null && model.trim().isNotEmpty) 'model': model.trim(),
        if (powerRating != null && powerRating.trim().isNotEmpty)
          'powerRating': powerRating.trim(),
        if (voltageSpec != null && voltageSpec.trim().isNotEmpty)
          'voltageSpec': voltageSpec.trim(),
        'conditionStatus': conditionStatus,
        if (location != null && location.trim().isNotEmpty)
          'location': location.trim(),
        if (sourceOrderCode != null && sourceOrderCode.trim().isNotEmpty)
          'sourceOrderCode': sourceOrderCode.trim(),
        if (customerId != null && customerId.trim().isNotEmpty)
          'customerId': customerId.trim(),
        if (customerName != null && customerName.trim().isNotEmpty)
          'customerName': customerName.trim(),
        if (customerPhone != null && customerPhone.trim().isNotEmpty)
          'customerPhone': customerPhone.trim(),
        if (receivedDate != null && receivedDate.trim().isNotEmpty)
          'receivedDate': receivedDate.trim(),
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        'quantity': quantity,
      },
    );
    final rawItems = data is Map<String, dynamic> && data['items'] is List
        ? (data['items'] as List).whereType<Map<String, dynamic>>().toList()
        : const <Map<String, dynamic>>[];
    final created = rawItems.map(InverterItem.fromJson).toList();
    if (reload) {
      await Future.wait([loadInverters(), loadLocations()]);
    }
    return created;
  }

  Future<InverterItem> updateInverter(
    String id, {
    required String serialNumber,
    String? name,
    String? brand,
    String? model,
    String? powerRating,
    String? voltageSpec,
    String? conditionStatus,
    String? status,
    String? location,
    String? sourceOrderCode,
    String? customerId,
    bool clearCustomer = false,
    String? customerName,
    String? customerPhone,
    String? receivedDate,
    String? description,
    String? note,
    bool reload = true,
  }) async {
    final data = await api.put(
      '/api/v1/inverters/$id',
      body: {
        'serialNumber': serialNumber.trim(),
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        'brand': brand?.trim() ?? '',
        'model': model?.trim() ?? '',
        'powerRating': powerRating?.trim() ?? '',
        'voltageSpec': voltageSpec?.trim() ?? '',
        'conditionStatus': ?conditionStatus,
        'status': ?status,
        'location': location?.trim() ?? '',
        'sourceOrderCode': sourceOrderCode?.trim() ?? '',
        if (clearCustomer)
          'clearCustomer': true
        else if (customerId != null && customerId.trim().isNotEmpty)
          'customerId': customerId.trim(),
        if (!clearCustomer && customerName != null)
          'customerName': customerName.trim(),
        if (!clearCustomer && customerPhone != null)
          'customerPhone': customerPhone.trim(),
        if (receivedDate != null && receivedDate.trim().isNotEmpty)
          'receivedDate': receivedDate.trim(),
        'description': description?.trim() ?? '',
        'note': note?.trim() ?? '',
      },
    );
    final updated = InverterItem.fromJson(
      data is Map<String, dynamic> ? data : <String, dynamic>{},
    );
    if (reload) {
      await Future.wait([loadInverters(), loadLocations()]);
    }
    return updated;
  }

  Future<void> deleteInverter(String id) async {
    await api.delete('/api/v1/inverters/$id');
    await loadInverters();
  }

  Future<InverterItem?> scanInverterQr(String codeOrQr) async {
    try {
      final data = await api.get(
        '/api/v1/inverters/scan/${Uri.encodeComponent(codeOrQr.trim())}',
      );
      if (data is Map<String, dynamic> && data['id'] != null) {
        return InverterItem.fromJson(data);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> checkoutInverter(
    String id, {
    String? purpose,
    String? customerOrProject,
    String? note,
    String? repairOrderId,
    bool reload = true,
  }) async {
    await api.post(
      '/api/v1/inverters/$id/checkout',
      body: {
        if (purpose != null && purpose.trim().isNotEmpty)
          'purpose': purpose.trim(),
        if (customerOrProject != null && customerOrProject.trim().isNotEmpty)
          'customerOrProject': customerOrProject.trim(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        if (repairOrderId != null && repairOrderId.isNotEmpty)
          'repairOrderId': repairOrderId,
      },
    );
    if (reload) await loadInverters();
  }

  Future<void> returnInverter(
    String id, {
    String? conditionStatus,
    String? location,
    String? notes,
    bool reload = true,
  }) async {
    await api.patch(
      '/api/v1/inverters/$id/return',
      body: {
        'conditionStatus': ?conditionStatus,
        if (location != null && location.trim().isNotEmpty)
          'location': location.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    if (reload) await loadInverters();
  }

  Future<List<InverterHistoryItem>> getInverterHistory(String id) async {
    final data = await api.get('/api/v1/inverters/$id/history');
    return _content(data).map(InverterHistoryItem.fromJson).toList();
  }

  Future<void> loadInverterTransferRequests({
    String? status,
    bool notify = true,
  }) async {
    try {
      final data = await api.get(
        '/api/v1/inverters/transfer-requests',
        queryParameters: {
          'size': 100,
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );
      inverterTransferRequests = _content(
        data,
      ).map(InverterTransferRequest.fromJson).toList();
    } catch (e, stack) {
      debugPrint('Error loading inverter transfer requests: $e\n$stack');
    }
    if (notify) notifyListeners();
  }

  Future<InverterTransferRequest?> getLatestTransferRequestByOrder(
    String repairOrderId,
  ) async {
    try {
      final data = await api.get(
        '/api/v1/inverters/transfer-requests/by-order/$repairOrderId',
      );
      if (data is Map<String, dynamic> && data['id'] != null) {
        return InverterTransferRequest.fromJson(data);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<InverterTransferRequest> createInverterTransferRequest({
    required String repairOrderId,
    required String inverterName,
    String? brand,
    String? model,
    String? powerRating,
    String? voltageSpec,
    String? serialNumber,
    String conditionStatus = 'REPAIRED',
    String? targetLocation,
    String? reason,
    String? note,
  }) async {
    final data = await api.post(
      '/api/v1/inverters/transfer-requests',
      body: {
        'repairOrderId': repairOrderId,
        'inverterName': inverterName.trim(),
        if (brand != null && brand.trim().isNotEmpty) 'brand': brand.trim(),
        if (model != null && model.trim().isNotEmpty) 'model': model.trim(),
        if (powerRating != null && powerRating.trim().isNotEmpty)
          'powerRating': powerRating.trim(),
        if (voltageSpec != null && voltageSpec.trim().isNotEmpty)
          'voltageSpec': voltageSpec.trim(),
        if (serialNumber != null && serialNumber.trim().isNotEmpty)
          'serialNumber': serialNumber.trim(),
        'conditionStatus': conditionStatus,
        if (targetLocation != null && targetLocation.trim().isNotEmpty)
          'targetLocation': targetLocation.trim(),
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    final created = InverterTransferRequest.fromJson(
      data is Map<String, dynamic> ? data : <String, dynamic>{},
    );
    await loadInverterTransferRequests();
    return created;
  }

  Future<InverterTransferRequest> approveInverterTransferRequest(
    String requestId, {
    String? targetLocation,
    String? conditionStatus,
    String? reviewNote,
  }) async {
    final data = await api.post(
      '/api/v1/inverters/transfer-requests/$requestId/approve',
      body: {
        if (targetLocation != null && targetLocation.trim().isNotEmpty)
          'targetLocation': targetLocation.trim(),
        'conditionStatus': ?conditionStatus,
        if (reviewNote != null && reviewNote.trim().isNotEmpty)
          'reviewNote': reviewNote.trim(),
      },
    );
    final updated = InverterTransferRequest.fromJson(
      data is Map<String, dynamic> ? data : <String, dynamic>{},
    );
    await Future.wait([
      loadInverterTransferRequests(),
      loadInverters(),
      loadLocations(),
    ]);
    return updated;
  }

  Future<InverterTransferRequest> rejectInverterTransferRequest(
    String requestId, {
    String? reviewNote,
  }) async {
    final data = await api.post(
      '/api/v1/inverters/transfer-requests/$requestId/reject',
      body: {
        if (reviewNote != null && reviewNote.trim().isNotEmpty)
          'reviewNote': reviewNote.trim(),
      },
    );
    final updated = InverterTransferRequest.fromJson(
      data is Map<String, dynamic> ? data : <String, dynamic>{},
    );
    await loadInverterTransferRequests();
    return updated;
  }

  Future<void> loadParts({bool notify = true}) async {
    try {
      final data = await api.get(
        '/api/v1/parts',
        queryParameters: {'size': 200},
      );
      parts = _content(data).map(Part.fromJson).toList();
    } catch (e, stack) {
      debugPrint('Error loading parts: $e\n$stack');
    }
    if (notify) notifyListeners();
  }

  Future<void> deletePart(Part part) async {
    await api.delete('/api/v1/parts/${part.id}');
    await loadParts();
  }

  Future<void> adjustPartStock(
    String partId, {
    required String locationCode,
    required double amount,
    String? note,
    bool reload = true,
  }) async {
    await api.post(
      '/api/v1/parts/$partId/adjust-stock',
      body: {
        'storeLocationCode': locationCode,
        'amount': amount,
        if (note != null && note.isNotEmpty) 'note': note,
      },
    );
    if (reload) {
      await Future.wait([loadParts(), loadLocations()]);
    }
  }

  Future<Map<String, dynamic>> scanLocationQr(String codeOrQr) async {
    final res = await api.get(
      '/api/v1/parts/locations/scan/${Uri.encodeComponent(codeOrQr.trim())}',
    );
    if (res is Map<String, dynamic>) {
      return res;
    }
    return <String, dynamic>{};
  }

  Future<void> checkoutPart(
    String partId, {
    required String storeLocationId,
    required String partLotId,
    required double quantity,
    String? purpose,
    String? notes,
    String? repairOrderId,
    String? repairBrand,
    bool reload = true,
  }) async {
    final body = <String, dynamic>{
      'storeLocationId': storeLocationId,
      'partLotId': partLotId,
      'quantity': quantity,
      if (purpose != null && purpose.isNotEmpty) 'purpose': purpose,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
      if (repairOrderId != null && repairOrderId.isNotEmpty)
        'repairOrderId': repairOrderId,
      if (repairBrand != null && repairBrand.isNotEmpty)
        'repairBrand': repairBrand,
    };
    await api.post('/api/v1/parts/$partId/checkout', body: body);
    if (reload) await loadParts();
  }

  Future<List<PartCheckout>> getOpenPartCheckouts(String partId) async {
    final checkouts = <PartCheckout>[];
    var page = 0;
    int totalPages;
    do {
      final data = await api.get(
        '/api/v1/parts/checkouts/history',
        queryParameters: {
          'partId': partId,
          'status': 'OPEN',
          'size': 200,
          'page': page,
        },
      );
      checkouts.addAll(_content(data).map(PartCheckout.fromJson));
      totalPages = data is Map<String, dynamic>
          ? (data['totalPages'] as num?)?.toInt() ?? 1
          : 1;
      page++;
    } while (page < totalPages);
    return checkouts
        .where((checkout) => checkout.remainingQuantity > 0)
        .toList();
  }

  Future<void> returnPart(
    String checkoutId, {
    required double quantity,
    required String conditionStatus,
    String? notes,
  }) async {
    await api.post(
      '/api/v1/parts/checkouts/$checkoutId/return',
      body: {
        'returnedQuantity': quantity,
        'conditionStatus': conditionStatus,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
    await Future.wait([loadParts(), loadLocations()]);
  }

  Future<void> loadLocations({bool notify = true}) async {
    try {
      final data = await api.get('/api/v1/parts/locations');
      if (data is List) {
        locations = data
            .map((e) => StoreLocation.fromJson(e as Map<String, dynamic>))
            .toList();
      } else {
        locations = _content(data).map(StoreLocation.fromJson).toList();
      }
      if (notify) notifyListeners();
    } catch (e) {
      debugPrint('Error loading store locations: $e');
    }
  }

  Future<StoreLocation> createStoreLocation({
    required String code,
    required String name,
    String? description,
    String? qrCode,
    bool reload = true,
  }) async {
    final body = <String, dynamic>{
      'code': code.trim(),
      'name': name.trim(),
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      if (qrCode != null && qrCode.trim().isNotEmpty) 'qrCode': qrCode.trim(),
    };
    final res = await api.post('/api/v1/parts/locations', body: body);
    final created = StoreLocation.fromJson(
      res is Map<String, dynamic> ? res : <String, dynamic>{},
    );
    if (reload) await loadLocations();
    return created;
  }

  Future<StoreLocation> updateStoreLocation({
    required String id,
    required String code,
    required String name,
    String? description,
    String? qrCode,
    bool reload = true,
  }) async {
    final body = <String, dynamic>{
      'code': code.trim(),
      'name': name.trim(),
      if (description != null) 'description': description.trim(),
      if (qrCode != null) 'qrCode': qrCode.trim(),
    };
    final res = await api.patch('/api/v1/parts/locations/$id', body: body);
    final updated = StoreLocation.fromJson(
      res is Map<String, dynamic> ? res : <String, dynamic>{},
    );
    if (reload) await loadLocations();
    return updated;
  }

  Future<void> deleteStoreLocation(String id, {bool reload = true}) async {
    await api.delete('/api/v1/parts/locations/$id');
    if (reload) await loadLocations();
  }

  Future<void> loadBanners({bool notify = true}) async {
    try {
      isLoadingBanners = true;
      final data = await api.get('/api/v1/banners');
      final list = _content(data);
      final loaded = list
          .map((item) {
            try {
              return AppBanner.fromJson(item);
            } catch (_) {
              return null;
            }
          })
          .whereType<AppBanner>()
          .where((b) => b.isActive)
          .toList();
      if (loaded.isNotEmpty) {
        banners = loaded;
      } else {
        banners = [AppBanner.defaultBanner];
      }
    } catch (_) {
      if (banners.isEmpty) {
        banners = [AppBanner.defaultBanner];
      }
    } finally {
      isLoadingBanners = false;
      if (notify) notifyListeners();
    }
  }

  List<Map<String, dynamic>> _content(dynamic data) {
    if (data is Map<String, dynamic>) {
      final content = data['content'];
      if (content is List) {
        return content.whereType<Map<String, dynamic>>().toList();
      }
    }
    if (data is List) return data.whereType<Map<String, dynamic>>().toList();
    return const [];
  }
}
