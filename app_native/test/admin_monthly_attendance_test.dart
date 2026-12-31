import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/models/app_permission.dart';
import 'package:system_inverter_likenew/models/attendance.dart';
import 'package:system_inverter_likenew/models/user.dart';
import 'package:system_inverter_likenew/navigation/main_tabs.dart';
import 'package:system_inverter_likenew/navigation/navigation_config.dart';
import 'package:system_inverter_likenew/screens/admin_monthly_attendance_page.dart';
import 'package:system_inverter_likenew/screens/employee_monthly_detail_page.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/backend_data_provider.dart';

class _TestAuth extends AuthProvider {
  _TestAuth(this._user, ApiClient api) : super(apiClient: api);

  final User _user;

  @override
  User? get currentUser => _user;

  @override
  UserRole get role => _user.role;

  @override
  bool get isAuthenticated => true;

  @override
  bool can(AppPermission permission) => _user.can(permission);
}

User _makeUser(UserRole role, {Set<AppPermission>? permissions}) => User(
  id: 'user-${role.name}',
  username: role.name,
  name: 'Test ${role.label}',
  email: '${role.name}@example.com',
  employeeId: 'NV001',
  role: role,
  status: UserStatus.active,
  permissions: permissions,
);

Map<String, dynamic> _sampleMonthlyPayload() => {
  'data': {
    'employees': [
      {
        'id': 'emp-1',
        'name': 'Nguyễn Văn An',
        'employeeCode': 'NV-001',
        'dept': 'Kỹ thuật',
        'workDays': 24.5,
        'lateCount': 2,
        'absentDays': 1,
        'totalHours': 192.5,
        'overtimeHours': 6.0,
        'leavedays': 0,
        'dailyPattern': 'plapopppppppphppppppphppppppph',
        'dailyWorkDays': {'1': 1.0, '2': 1.0, '5': 1.5},
        'updateNotes': {'2': '[08:45 - 17:30] Đi muộn 15 phút'},
        'notes': 'Ngày 02: [08:45 - 17:30] Đi muộn 15 phút',
        'dailyTimes': {'1': 'Vào: 08:20 | Ra: 17:35', '2': 'Vào: 08:45 | Ra: 17:30'},
      },
      {
        'id': 'emp-2',
        'name': 'Trần Thị Bình',
        'employeeCode': 'NV-002',
        'dept': 'Kế toán',
        'workDays': 26.0,
        'lateCount': 0,
        'absentDays': 0,
        'totalHours': 208.0,
        'overtimeHours': 0.0,
        'leavedays': 0,
        'dailyPattern': 'ppppppppppppphppppppphppppppph',
        'dailyWorkDays': {'1': 1.0},
        'updateNotes': {},
        'notes': '',
        'dailyTimes': {'1': 'Vào: 08:15 | Ra: 17:30'},
      },
    ],
    'scheduleConfig': {
      'morningStart': '08:30',
      'morningEnd': '12:00',
      'afternoonStart': '13:30',
      'afternoonEnd': '17:30',
      'lateGraceMinutes': 5,
      'overtimeStart': '18:00',
      'overtimeMinCheckout': '21:00',
      'overtimeWorkDayCredit': 1.5,
      'sundayWorkDayCredit': 1.5,
      'standardWorkDays': 26.0,
      'shiftSummary': 'Ca hành chính (08:30 - 12:00, 13:30 - 17:30)',
    },
    'holidays': {
      '30': {
        'id': 'hol-1',
        'holidayDate': '2026-04-30',
        'name': 'Giải phóng miền Nam',
        'workDayCredit': 1.0,
        'workedWorkDayCredit': 2.0,
        'note': '',
      },
    },
  },
};

Map<String, dynamic> _sampleEmployeeLogsPayload() => {
  'data': {
    'employee': {
      'id': 'emp-1',
      'name': 'Nguyễn Văn An',
      'dept': 'Kỹ thuật',
      'shiftName': 'Ca hành chính (08:30 - 12:00, 13:30 - 17:30)',
      'shiftStart': '08:30',
      'shiftEnd': '17:30',
    },
    'summary': {
      'workDays': 24.5,
      'totalHours': 192.5,
      'lateCount': 2,
      'absentDays': 1,
      'overtimeHours': 6.0,
    },
    'scheduleConfig': {
      'morningStart': '08:30',
      'afternoonEnd': '17:30',
      'standardWorkDays': 26.0,
      'shiftSummary': 'Ca hành chính (08:30 - 12:00, 13:30 - 17:30)',
    },
    'days': [
      {
        'day': 1,
        'date': '2026-04-01',
        'dayOfWeek': 'T4',
        'status': 'PRESENT',
        'checkIn': '08:20',
        'checkOut': '17:35',
        'totalHours': 8.0,
        'overtimeHours': 0.0,
        'note': '',
        'workDays': 1.0,
        'holidayName': null,
        'shiftStart': '08:30',
        'shiftEnd': '17:30',
        'events': [
          {
            'id': 'rec-in-1',
            'logTime': '08:20',
            'type': 'IN',
            'source': 'FACE',
            'confidence': 0.98,
            'note': '',
          },
          {
            'id': 'rec-out-1',
            'logTime': '17:35',
            'type': 'OUT',
            'source': 'FACE',
            'confidence': 0.97,
            'note': '',
          },
        ],
      },
      {
        'day': 2,
        'date': '2026-04-02',
        'dayOfWeek': 'T5',
        'status': 'LATE',
        'checkIn': '08:48',
        'checkOut': '17:30',
        'totalHours': 7.5,
        'overtimeHours': 0.0,
        'note': 'Kẹt xe',
        'workDays': 1.0,
        'holidayName': null,
        'shiftStart': '08:30',
        'shiftEnd': '17:30',
        'events': [
          {
            'id': 'rec-in-2',
            'logTime': '08:48',
            'type': 'IN',
            'source': 'MANUAL',
            'confidence': 1.0,
            'note': 'Cập nhật thủ công',
          },
        ],
      },
    ],
  },
};

void main() {
  group('Monthly attendance models and navigation access', () {
    test('MonthlyAttendanceData parses employees, config, holidays and stats', () {
      final raw = _sampleMonthlyPayload()['data'] as Map<String, dynamic>;
      final parsed = MonthlyAttendanceData.fromJson(raw, year: 2026, month: 4);

      expect(parsed.year, 2026);
      expect(parsed.month, 4);
      expect(parsed.employees.length, 2);
      expect(parsed.standardWorkDays, 26.0);
      expect(parsed.averageWorkDays, closeTo(25.25, 0.001));
      expect(parsed.totalLateCount, 2);
      expect(parsed.totalAbsentDays, 1);
      expect(parsed.holidays[30]?.name, 'Giải phóng miền Nam');

      final first = parsed.employees.first;
      expect(first.employeeCode, 'NV-001');
      expect(first.department, 'Kỹ thuật');
      expect(first.dailyWorkDays[5], 1.5);
      expect(first.dailyTimes[1], 'Vào: 08:20 | Ra: 17:35');
      expect(first.statusCharForDay(2), 'l');
    });

    test('canAccessMainTab restricts monthlyAttendance to viewAttendanceReports', () {
      final api = ApiClient(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      final adminAuth = _TestAuth(_makeUser(UserRole.admin), api);
      final managerAuth = _TestAuth(_makeUser(UserRole.manager), api);
      final employeeAuth = _TestAuth(_makeUser(UserRole.employee), api);

      expect(canAccessMainTab(adminAuth, MainTabs.monthlyAttendance), isTrue);
      expect(canAccessMainTab(managerAuth, MainTabs.monthlyAttendance), isTrue);
      expect(
        canAccessMainTab(employeeAuth, MainTabs.monthlyAttendance),
        isFalse,
      );
    });
  });

  group('BackendDataProvider monthly attendance methods', () {
    test('loadMonthlyAttendance and fetchEmployeeMonthlyLogs call expected APIs', () async {
      final requests = <String>[];
      final api = ApiClient(
        client: MockClient((request) async {
          requests.add('${request.method} ${request.url.path}?${request.url.query}');
          if (request.url.path == '/api/attendance/monthly') {
            return http.Response(
              jsonEncode(_sampleMonthlyPayload()),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/api/attendance/emp-1/logs') {
            return http.Response(
              jsonEncode(_sampleEmployeeLogsPayload()),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final backend = BackendDataProvider(api: api);
      final monthly = await backend.loadMonthlyAttendance(year: 2026, month: 4);
      expect(monthly?.employees.length, 2);
      expect(backend.monthlyAttendance?.employees.first.name, 'Nguyễn Văn An');

      final logs = await backend.fetchEmployeeMonthlyLogs(
        'emp-1',
        year: 2026,
        month: 4,
      );
      expect(logs.employeeName, 'Nguyễn Văn An');
      expect(logs.days.length, 2);
      expect(logs.days.first.workDays, 1.0);
      expect(logs.days.first.shiftStart, '08:30');

      expect(requests, contains('GET /api/attendance/monthly?year=2026&month=4'));
      expect(requests, contains('GET /api/attendance/emp-1/logs?year=2026&month=4'));
    });
  });

  group('AdminMonthlyAttendancePage & EmployeeMonthlyDetailPage widgets', () {
    testWidgets('blocks non-permitted employee from viewing monthly attendance', (
      tester,
    ) async {
      final api = ApiClient(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      final auth = _TestAuth(_makeUser(UserRole.employee), api);
      final backend = BackendDataProvider(api: api);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: const MaterialApp(home: AdminMonthlyAttendancePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Bạn chưa được cấp quyền xem bảng chấm công nhân viên theo tháng.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'Admin views monthly attendance, filters, switches months, opens detail and edits a day',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final requestedMonths = <String>[];
        var updateCalled = false;
        var manualCreateCalled = false;

        final api = ApiClient(
          client: MockClient((request) async {
            if (request.method == 'GET' &&
                request.url.path == '/api/attendance/monthly') {
              requestedMonths.add(
                '${request.url.queryParameters['month']}/${request.url.queryParameters['year']}',
              );
              return http.Response(
                jsonEncode(_sampleMonthlyPayload()),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            if (request.method == 'GET' &&
                request.url.path == '/api/attendance/emp-1/logs') {
              return http.Response(
                jsonEncode(_sampleEmployeeLogsPayload()),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            if (request.method == 'PUT' &&
                request.url.path == '/api/v1/attendance/records/rec-in-2') {
              updateCalled = true;
              return http.Response(
                jsonEncode({'data': {}}),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            if (request.method == 'POST' &&
                request.url.path == '/api/v1/attendance/manual') {
              manualCreateCalled = true;
              return http.Response(
                jsonEncode({'data': {}}),
                201,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            return http.Response('{}', 404);
          }),
        );

        final auth = _TestAuth(_makeUser(UserRole.admin), api);
        final backend = BackendDataProvider(api: api);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider.value(value: backend),
            ],
            child: const MaterialApp(home: AdminMonthlyAttendancePage()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bảng công theo tháng'), findsOneWidget);
        expect(find.text('Nguyễn Văn An'), findsOneWidget);
        expect(find.text('Trần Thị Bình'), findsOneWidget);
        expect(requestedMonths.length, 1);

        // Filter by late employees
        await tester.tap(find.byKey(const ValueKey('monthly-filter-late')));
        await tester.pumpAndSettle();
        expect(find.text('Nguyễn Văn An'), findsOneWidget);
        expect(find.text('Trần Thị Bình'), findsNothing);

        // Switch back to all
        await tester.tap(find.byKey(const ValueKey('monthly-filter-all')));
        await tester.pumpAndSettle();
        expect(find.text('Trần Thị Bình'), findsOneWidget);

        // Switch to previous month
        await tester.tap(find.byKey(const ValueKey('monthly-prev-month')));
        await tester.pumpAndSettle();
        expect(requestedMonths.length, 2);

        // Open employee detail screen
        await tester.tap(find.byKey(const ValueKey('monthly-emp-card-emp-1')));
        await tester.pumpAndSettle();

        expect(find.byType(EmployeeMonthlyDetailPage), findsOneWidget);
        expect(find.text('Lịch tháng'), findsOneWidget);
        expect(find.text('Danh sách ngày'), findsOneWidget);

        // Switch to list mode and open day 2 detail
        await tester.tap(find.byKey(const ValueKey('detail-mode-list')));
        await tester.pumpAndSettle();
        expect(find.text('Kẹt xe'), findsOneWidget);

        await tester.tap(find.text('Kẹt xe'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('detail-edit-day-button')),
          findsOneWidget,
        );

        // Open edit sheet and submit
        await tester.tap(find.byKey(const ValueKey('detail-edit-day-button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('edit-attendance-note-field')),
          'Điều chỉnh theo xác nhận quản lý',
        );
        await tester.tap(
          find.byKey(const ValueKey('edit-attendance-save-button')),
        );
        await tester.pumpAndSettle();

        expect(updateCalled, isTrue);
        expect(manualCreateCalled, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders cleanly without overflow on narrow 360x640 screen with dark theme and textScaler 1.15',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final api = ApiClient(
          client: MockClient((request) async {
            if (request.url.path == '/api/attendance/monthly') {
              return http.Response(
                jsonEncode(_sampleMonthlyPayload()),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            return http.Response('{}', 200);
          }),
        );
        final auth = _TestAuth(_makeUser(UserRole.admin), api);
        final backend = BackendDataProvider(api: api);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider.value(value: backend),
            ],
            child: MaterialApp(
              theme: ThemeData.dark(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 640),
                  textScaler: TextScaler.linear(1.15),
                ),
                child: const AdminMonthlyAttendancePage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bảng công theo tháng'), findsOneWidget);
        expect(find.text('Nguyễn Văn An'), findsOneWidget);
      },
    );
  });
}
