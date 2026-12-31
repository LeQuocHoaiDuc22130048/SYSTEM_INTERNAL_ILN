enum AttendanceStatus { onTime, late, absent, fieldWork }

class AttendanceRecord {
  final String id;
  final String employeeId;
  final String employeeName;
  final DateTime date;
  final String? checkIn;
  final String? checkOut;
  final AttendanceStatus status;

  AttendanceRecord({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.date,
    this.checkIn,
    this.checkOut,
    required this.status,
  });

  String get statusLabel {
    switch (status) {
      case AttendanceStatus.onTime:
        return 'Đúng giờ';
      case AttendanceStatus.late:
        return 'Muộn';
      case AttendanceStatus.absent:
        return 'Vắng';
      case AttendanceStatus.fieldWork:
        return 'Đi công trình';
    }
  }

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    final employeeName = json['employeeName']?.toString() ?? '';
    final checkTime = _dateFromJson(json['checkTime']);
    final type = json['type']?.toString();
    return AttendanceRecord(
      id: json['id']?.toString() ?? '',
      employeeId:
          json['employeeCode']?.toString() ??
          json['employeeId']?.toString() ??
          '',
      employeeName: employeeName.isEmpty ? 'Nhân viên' : employeeName,
      date: checkTime ?? DateTime.now(),
      checkIn: type == 'OUT' ? null : _timeLabel(checkTime),
      checkOut: type == 'OUT' ? _timeLabel(checkTime) : null,
      status: _statusFromJson(json),
    );
  }

  factory AttendanceRecord.fromDailyJson(Map<String, dynamic> json) {
    final records = json['records'];
    Map<String, dynamic>? firstRecord;
    if (records is List && records.isNotEmpty && records.first is Map) {
      firstRecord = Map<String, dynamic>.from(records.first as Map);
    }
    final checkIn = _dateFromJson(json['checkIn']);
    final checkOut = _dateFromJson(json['checkOut']);
    final date = _dateFromJson(json['date']) ?? checkIn ?? DateTime.now();
    return AttendanceRecord(
      id: firstRecord?['id']?.toString() ?? date.toIso8601String(),
      employeeId:
          firstRecord?['employeeCode']?.toString() ??
          firstRecord?['employeeId']?.toString() ??
          '',
      employeeName: firstRecord?['employeeName']?.toString() ?? 'Nhân viên',
      date: date,
      checkIn: _timeLabel(checkIn),
      checkOut: _timeLabel(checkOut),
      status: json['isLate'] == true
          ? AttendanceStatus.late
          : AttendanceStatus.onTime,
    );
  }

  static AttendanceStatus _statusFromJson(Map<String, dynamic> json) {
    if (json['isValid'] == false) return AttendanceStatus.absent;
    return AttendanceStatus.onTime;
  }

  static DateTime? _dateFromJson(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  static String? _timeLabel(DateTime? value) {
    if (value == null) return null;
    final local = value.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}

class AttendanceSummary {
  final double workDays;
  final int lateCount;
  final int absentDays;
  final double totalHours;
  final double overtimeHours;

  const AttendanceSummary({
    this.workDays = 0.0,
    this.lateCount = 0,
    this.absentDays = 0,
    this.totalHours = 0.0,
    this.overtimeHours = 0.0,
  });

  factory AttendanceSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AttendanceSummary();
    return AttendanceSummary(
      workDays: (json['workDays'] as num?)?.toDouble() ?? 0.0,
      lateCount: (json['lateCount'] as num?)?.toInt() ?? 0,
      absentDays: (json['absentDays'] as num?)?.toInt() ?? 0,
      totalHours: (json['totalHours'] as num?)?.toDouble() ?? 0.0,
      overtimeHours: (json['overtimeHours'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AttendanceHistoryEvent {
  final String id;
  final String time;
  final String type; // IN, OUT
  final String method; // FACE, MANUAL
  final double confidence;
  final String note;

  const AttendanceHistoryEvent({
    required this.id,
    required this.time,
    required this.type,
    required this.method,
    required this.confidence,
    required this.note,
  });

  factory AttendanceHistoryEvent.fromJson(Map<String, dynamic> json) {
    return AttendanceHistoryEvent(
      id: json['id']?.toString() ?? '',
      time: json['time']?.toString() ?? json['logTime']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      method: json['method']?.toString() ?? json['source']?.toString() ?? '',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 1.0,
      note: json['note']?.toString() ?? '',
    );
  }
}

class DailyHistoryLog {
  final int day;
  final String date;
  final String dow;
  final String status;
  final String? checkIn;
  final String? checkOut;
  final double totalHours;
  final double overtimeHours;
  final String note;
  final List<AttendanceHistoryEvent> events;
  final double workDays;
  final String? holidayName;
  final String? shiftStart;
  final String? shiftEnd;

  const DailyHistoryLog({
    required this.day,
    required this.date,
    required this.dow,
    required this.status,
    this.checkIn,
    this.checkOut,
    this.totalHours = 0.0,
    this.overtimeHours = 0.0,
    this.note = '',
    this.events = const [],
    this.workDays = 0.0,
    this.holidayName,
    this.shiftStart,
    this.shiftEnd,
  });

  factory DailyHistoryLog.fromJson(Map<String, dynamic> json) {
    final rawEvents = json['events'];
    final eventsList = <AttendanceHistoryEvent>[];
    if (rawEvents is List) {
      for (final e in rawEvents) {
        if (e is Map<String, dynamic>) {
          eventsList.add(AttendanceHistoryEvent.fromJson(e));
        } else if (e is Map) {
          eventsList.add(
            AttendanceHistoryEvent.fromJson(Map<String, dynamic>.from(e)),
          );
        }
      }
    }

    final rawDate = json['date']?.toString() ?? '';
    final parsedDate = DateTime.tryParse(rawDate);
    final dayVal = (json['day'] as num?)?.toInt() ?? parsedDate?.day ?? 0;

    String? inStr = json['checkIn']?.toString();
    String? outStr = json['checkOut']?.toString();
    if (inStr == null || inStr.isEmpty) {
      final inEvents = eventsList.where(
        (e) => e.type == 'IN' || e.type == 'CHECK_IN',
      );
      if (inEvents.isNotEmpty) {
        inStr = inEvents.first.time;
      }
    }
    if (outStr == null || outStr.isEmpty) {
      final outEvents = eventsList.where(
        (e) => e.type == 'OUT' || e.type == 'CHECK_OUT',
      );
      if (outEvents.isNotEmpty) {
        outStr = outEvents.last.time;
      }
    }

    final totalH = (json['totalHours'] as num?)?.toDouble() ?? 0.0;
    final otH = (json['overtimeHours'] as num?)?.toDouble() ?? 0.0;

    final rawStatus = json['status']?.toString() ?? 'PRESENT';

    return DailyHistoryLog(
      day: dayVal,
      date: rawDate,
      dow: json['dow']?.toString() ?? json['dayOfWeek']?.toString() ?? '',
      status: rawStatus == 'LEAVE' ? 'ABSENT' : rawStatus,
      checkIn: inStr,
      checkOut: outStr,
      totalHours: totalH,
      overtimeHours: otH,
      note: json['note']?.toString() ?? '',
      events: eventsList,
      workDays: (json['workDays'] as num?)?.toDouble() ?? 0.0,
      holidayName: json['holidayName']?.toString(),
      shiftStart: json['shiftStart']?.toString(),
      shiftEnd: json['shiftEnd']?.toString(),
    );
  }

  bool get hasCheckIn => checkIn != null && checkIn!.isNotEmpty;
  bool get hasCheckOut => checkOut != null && checkOut!.isNotEmpty;

  String get statusLabel {
    switch (status) {
      case 'OVERTIME':
        return 'Tăng ca';
      case 'HALF_DAY_MORNING':
        return 'Nửa ngày sáng';
      case 'HALF_DAY_AFTERNOON':
        return 'Nửa ngày chiều';
      case 'LATE':
        return 'Vào muộn';
      case 'EARLY_LEAVE':
        return 'Về sớm';
      case 'PRESENT':
        return 'Đủ công';
      case 'WORKING':
        return 'Đang làm';
      case 'FIELD_WORK':
        return 'Đi công trình';
      case 'LEAVE':
        return 'Nghỉ phép';
      case 'ABSENT':
        return 'Vắng mặt';
      case 'HOLIDAY':
        return 'Nghỉ lễ / CN';
      case 'FUTURE':
        return 'Chưa tới';
      default:
        return status;
    }
  }
}

class EmployeeHistoryData {
  final String employeeId;
  final String employeeName;
  final String department;
  final String? shiftName;
  final String? shiftStart;
  final String? shiftEnd;
  final AttendanceSummary summary;
  final List<DailyHistoryLog> days;
  final WorkScheduleConfig? scheduleConfig;

  const EmployeeHistoryData({
    required this.employeeId,
    required this.employeeName,
    required this.department,
    this.shiftName,
    this.shiftStart,
    this.shiftEnd,
    required this.summary,
    required this.days,
    this.scheduleConfig,
  });

  factory EmployeeHistoryData.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'];
    final daysList = <DailyHistoryLog>[];
    if (rawDays is List) {
      for (final d in rawDays) {
        if (d is Map<String, dynamic>) {
          daysList.add(DailyHistoryLog.fromJson(d));
        } else if (d is Map) {
          daysList.add(DailyHistoryLog.fromJson(Map<String, dynamic>.from(d)));
        }
      }
    }
    final empRaw = json['employee'];
    final emp = empRaw is Map<String, dynamic>
        ? empRaw
        : (empRaw is Map ? Map<String, dynamic>.from(empRaw) : null);
    final summaryRaw = json['summary'];
    final summaryMap = summaryRaw is Map<String, dynamic>
        ? summaryRaw
        : (summaryRaw is Map ? Map<String, dynamic>.from(summaryRaw) : null);
    final configRaw = json['scheduleConfig'];
    final configMap = configRaw is Map<String, dynamic>
        ? configRaw
        : (configRaw is Map ? Map<String, dynamic>.from(configRaw) : null);

    return EmployeeHistoryData(
      employeeId:
          emp?['id']?.toString() ?? json['employeeId']?.toString() ?? '',
      employeeName:
          emp?['name']?.toString() ?? json['employeeName']?.toString() ?? '',
      department:
          emp?['dept']?.toString() ?? json['department']?.toString() ?? '',
      shiftName: emp?['shiftName']?.toString(),
      shiftStart: emp?['shiftStart']?.toString(),
      shiftEnd: emp?['shiftEnd']?.toString(),
      summary: AttendanceSummary.fromJson(summaryMap),
      days: daysList,
      scheduleConfig: configMap != null
          ? WorkScheduleConfig.fromJson(configMap)
          : null,
    );
  }
}

class WorkScheduleConfig {
  final String morningStart;
  final String morningEnd;
  final String afternoonStart;
  final String afternoonEnd;
  final int lateGraceMinutes;
  final String overtimeStart;
  final String overtimeMinCheckout;
  final double overtimeWorkDayCredit;
  final double sundayWorkDayCredit;
  final double standardWorkDays;
  final String shiftSummary;

  const WorkScheduleConfig({
    this.morningStart = '08:30',
    this.morningEnd = '12:00',
    this.afternoonStart = '13:30',
    this.afternoonEnd = '17:30',
    this.lateGraceMinutes = 5,
    this.overtimeStart = '18:00',
    this.overtimeMinCheckout = '21:00',
    this.overtimeWorkDayCredit = 1.5,
    this.sundayWorkDayCredit = 1.5,
    this.standardWorkDays = 26.0,
    this.shiftSummary = 'Ca hành chính (08:30 - 12:00, 13:30 - 17:30)',
  });

  factory WorkScheduleConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const WorkScheduleConfig();
    return WorkScheduleConfig(
      morningStart: json['morningStart']?.toString() ?? '08:30',
      morningEnd: json['morningEnd']?.toString() ?? '12:00',
      afternoonStart: json['afternoonStart']?.toString() ?? '13:30',
      afternoonEnd: json['afternoonEnd']?.toString() ?? '17:30',
      lateGraceMinutes: (json['lateGraceMinutes'] as num?)?.toInt() ?? 5,
      overtimeStart: json['overtimeStart']?.toString() ?? '18:00',
      overtimeMinCheckout: json['overtimeMinCheckout']?.toString() ?? '21:00',
      overtimeWorkDayCredit:
          (json['overtimeWorkDayCredit'] as num?)?.toDouble() ?? 1.5,
      sundayWorkDayCredit:
          (json['sundayWorkDayCredit'] as num?)?.toDouble() ?? 1.5,
      standardWorkDays:
          (json['standardWorkDays'] as num?)?.toDouble() ?? 26.0,
      shiftSummary:
          json['shiftSummary']?.toString() ??
          'Ca hành chính (08:30 - 12:00, 13:30 - 17:30)',
    );
  }
}

class WorkHoliday {
  final String id;
  final String holidayDate;
  final String name;
  final double workDayCredit;
  final double workedWorkDayCredit;
  final String note;

  const WorkHoliday({
    required this.id,
    required this.holidayDate,
    required this.name,
    this.workDayCredit = 1.0,
    this.workedWorkDayCredit = 2.0,
    this.note = '',
  });

  factory WorkHoliday.fromJson(Map<String, dynamic> json) {
    return WorkHoliday(
      id: json['id']?.toString() ?? '',
      holidayDate: json['holidayDate']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Ngày lễ',
      workDayCredit: (json['workDayCredit'] as num?)?.toDouble() ?? 1.0,
      workedWorkDayCredit:
          (json['workedWorkDayCredit'] as num?)?.toDouble() ?? 2.0,
      note: json['note']?.toString() ?? '',
    );
  }
}

class EmployeeMonthlyStats {
  final String id;
  final String name;
  final String employeeCode;
  final String department;
  final double workDays;
  final int lateCount;
  final int absentDays;
  final double totalHours;
  final double overtimeHours;
  final int leaveDays;
  final String dailyPattern;
  final Map<int, double> dailyWorkDays;
  final Map<int, String> updateNotes;
  final String notes;
  final Map<int, String> dailyTimes;

  const EmployeeMonthlyStats({
    required this.id,
    required this.name,
    required this.employeeCode,
    required this.department,
    this.workDays = 0.0,
    this.lateCount = 0,
    this.absentDays = 0,
    this.totalHours = 0.0,
    this.overtimeHours = 0.0,
    this.leaveDays = 0,
    this.dailyPattern = '',
    this.dailyWorkDays = const {},
    this.updateNotes = const {},
    this.notes = '',
    this.dailyTimes = const {},
  });

  factory EmployeeMonthlyStats.fromJson(Map<String, dynamic> json) {
    final dailyWorkDaysMap = <int, double>{};
    final rawWorkDays = json['dailyWorkDays'];
    if (rawWorkDays is Map) {
      for (final entry in rawWorkDays.entries) {
        final day = int.tryParse(entry.key.toString());
        final val = (entry.value as num?)?.toDouble();
        if (day != null && val != null) {
          dailyWorkDaysMap[day] = val;
        }
      }
    }

    final updateNotesMap = <int, String>{};
    final rawUpdateNotes = json['updateNotes'];
    if (rawUpdateNotes is Map) {
      for (final entry in rawUpdateNotes.entries) {
        final day = int.tryParse(entry.key.toString());
        final val = entry.value?.toString();
        if (day != null && val != null && val.isNotEmpty) {
          updateNotesMap[day] = val;
        }
      }
    }

    final dailyTimesMap = <int, String>{};
    final rawDailyTimes = json['dailyTimes'];
    if (rawDailyTimes is Map) {
      for (final entry in rawDailyTimes.entries) {
        final day = int.tryParse(entry.key.toString());
        final val = entry.value?.toString();
        if (day != null && val != null && val.isNotEmpty) {
          dailyTimesMap[day] = val;
        }
      }
    }

    return EmployeeMonthlyStats(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Nhân viên',
      employeeCode: json['employeeCode']?.toString() ?? '',
      department:
          json['dept']?.toString() ?? json['department']?.toString() ?? '',
      workDays: (json['workDays'] as num?)?.toDouble() ?? 0.0,
      lateCount: (json['lateCount'] as num?)?.toInt() ?? 0,
      absentDays: (json['absentDays'] as num?)?.toInt() ?? 0,
      totalHours: (json['totalHours'] as num?)?.toDouble() ?? 0.0,
      overtimeHours: (json['overtimeHours'] as num?)?.toDouble() ?? 0.0,
      leaveDays:
          (json['leavedays'] as num?)?.toInt() ??
          (json['leaveDays'] as num?)?.toInt() ??
          0,
      dailyPattern: json['dailyPattern']?.toString() ?? '',
      dailyWorkDays: dailyWorkDaysMap,
      updateNotes: updateNotesMap,
      notes: json['notes']?.toString() ?? '',
      dailyTimes: dailyTimesMap,
    );
  }

  String statusCharForDay(int day) {
    if (day < 1 || day > dailyPattern.length) return 'a';
    return dailyPattern[day - 1];
  }
}

class MonthlyAttendanceData {
  final int year;
  final int month;
  final List<EmployeeMonthlyStats> employees;
  final WorkScheduleConfig scheduleConfig;
  final Map<int, WorkHoliday> holidays;

  const MonthlyAttendanceData({
    required this.year,
    required this.month,
    required this.employees,
    this.scheduleConfig = const WorkScheduleConfig(),
    this.holidays = const {},
  });

  double get standardWorkDays =>
      scheduleConfig.standardWorkDays > 0
      ? scheduleConfig.standardWorkDays
      : 26.0;

  double get averageWorkDays {
    if (employees.isEmpty) return 0.0;
    final total = employees.fold<double>(0.0, (sum, e) => sum + e.workDays);
    return total / employees.length;
  }

  int get totalLateCount =>
      employees.fold<int>(0, (sum, e) => sum + e.lateCount);

  int get totalAbsentDays =>
      employees.fold<int>(0, (sum, e) => sum + e.absentDays);

  double get totalOvertimeHours =>
      employees.fold<double>(0.0, (sum, e) => sum + e.overtimeHours);

  factory MonthlyAttendanceData.fromJson(
    Map<String, dynamic> json, {
    required int year,
    required int month,
  }) {
    final rawEmployees = json['employees'];
    final employeeList = <EmployeeMonthlyStats>[];
    if (rawEmployees is List) {
      for (final item in rawEmployees) {
        if (item is Map<String, dynamic>) {
          employeeList.add(EmployeeMonthlyStats.fromJson(item));
        } else if (item is Map) {
          employeeList.add(
            EmployeeMonthlyStats.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final configRaw = json['scheduleConfig'];
    final configMap = configRaw is Map<String, dynamic>
        ? configRaw
        : (configRaw is Map ? Map<String, dynamic>.from(configRaw) : null);

    final holidayMap = <int, WorkHoliday>{};
    final rawHolidays = json['holidays'];
    if (rawHolidays is Map) {
      for (final entry in rawHolidays.entries) {
        final day = int.tryParse(entry.key.toString());
        final value = entry.value;
        if (day != null && value is Map) {
          holidayMap[day] = WorkHoliday.fromJson(
            Map<String, dynamic>.from(value),
          );
        }
      }
    }

    return MonthlyAttendanceData(
      year: year,
      month: month,
      employees: employeeList,
      scheduleConfig: WorkScheduleConfig.fromJson(configMap),
      holidays: holidayMap,
    );
  }
}

class MyTodayAttendance {
  final DateTime? date;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final int totalMinutes;
  final bool isLate;
  final bool isEarlyLeave;
  final String? shiftStart;
  final String? shiftEnd;
  final bool fieldWork;
  final int fieldWorkCredit;

  const MyTodayAttendance({
    this.date,
    this.checkIn,
    this.checkOut,
    this.totalMinutes = 0,
    this.isLate = false,
    this.isEarlyLeave = false,
    this.shiftStart,
    this.shiftEnd,
    this.fieldWork = false,
    this.fieldWorkCredit = 0,
  });

  factory MyTodayAttendance.fromJson(Map<String, dynamic> json) {
    return MyTodayAttendance(
      date: DateTime.tryParse(json['date']?.toString() ?? ''),
      checkIn: DateTime.tryParse(json['checkIn']?.toString() ?? ''),
      checkOut: DateTime.tryParse(json['checkOut']?.toString() ?? ''),
      totalMinutes: (json['totalMinutes'] as num?)?.toInt() ?? 0,
      isLate: json['isLate'] == true,
      isEarlyLeave: json['isEarlyLeave'] == true,
      shiftStart: json['shiftStart']?.toString(),
      shiftEnd: json['shiftEnd']?.toString(),
      fieldWork: json['fieldWork'] == true,
      fieldWorkCredit: (json['fieldWorkCredit'] as num?)?.toInt() ?? 0,
    );
  }

  String? get checkInTimeStr {
    if (checkIn == null) return null;
    final local = checkIn!.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  String? get checkOutTimeStr {
    if (checkOut == null) return null;
    final local = checkOut!.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}

class FieldWorkDay {
  final String id;
  final String employeeId;
  final DateTime workDate;
  final String note;
  final String status;
  final int version;
  final String? employeeName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const FieldWorkDay({
    required this.id,
    required this.employeeId,
    required this.workDate,
    required this.note,
    this.status = 'APPROVED',
    this.version = 0,
    this.employeeName,
    this.createdAt,
    this.updatedAt,
  });

  factory FieldWorkDay.fromJson(Map<String, dynamic> json) {
    return FieldWorkDay(
      id: json['id']?.toString() ?? '',
      employeeId: json['employeeId']?.toString() ?? '',
      workDate:
          DateTime.tryParse(json['workDate']?.toString() ?? '') ??
          DateTime.now(),
      note: json['note']?.toString() ?? '',
      status: json['status']?.toString() ?? 'APPROVED',
      version: (json['version'] as num?)?.toInt() ?? 0,
      employeeName: json['employeeName']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}
