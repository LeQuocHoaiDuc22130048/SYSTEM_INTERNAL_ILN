import 'dart:convert';
import 'package:system_inverter_likenew/models/app_permission.dart';
import 'package:system_inverter_likenew/models/user.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/screens/employee_management_page.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';
import 'package:system_inverter_likenew/utils/backend_data_provider.dart';

class EmployeeViewAuth extends AuthProvider {
  final UserRole testRole;
  EmployeeViewAuth({
    required ApiClient apiClient,
    this.testRole = UserRole.manager,
  }) : super(apiClient: apiClient);

  @override
  UserRole get role => testRole;

  @override
  bool can(AppPermission permission) =>
      permission == AppPermission.viewEmployees;
}

void main() {
  testWidgets(
    'EmployeeManagementPage renders without overflow on phone dimensions',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = ApiClient(
        client: MockClient((request) async {
          if (request.url.path.contains('/employees')) {
            return http.Response(
              '''
            [
              {
                "id": "1",
                "username": "duc",
                "fullName": "Nguyễn Văn Hoàng Nam",
                "role": "TECHNICIAN",
                "status": "ACTIVE",
                "department": "Kỹ thuật sửa chữa biến tần"
              },
              {
                "id": "2",
                "username": "tech_user",
                "fullName": "Trần Thị Thu Thảo",
                "role": "EMPLOYEE",
                "status": "ACTIVE",
                "department": "Kế toán tài chính & nhân sự"
              }
            ]
            ''',
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final auth = EmployeeViewAuth(apiClient: api);
      final backend = BackendDataProvider(api: api);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: const MaterialApp(home: EmployeeManagementPage()),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify no exception was thrown
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'EmployeeManagementPage renders without overflow on 360x640 with textScaler',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = ApiClient(
        client: MockClient((request) async {
          return http.Response(
            '''
          [
            {
              "id": "1",
              "username": "duc",
              "fullName": "Nguyễn Văn Hoàng Nam",
              "role": "TECHNICIAN",
              "status": "ACTIVE",
              "department": "Kỹ thuật sửa chữa biến tần"
            },
            {
              "id": "2",
              "username": "tech_user",
              "fullName": "Trần Thị Thu Thảo",
              "role": "EMPLOYEE",
              "status": "INACTIVE",
              "department": "Kế toán tài chính & nhân sự"
            }
          ]
          ''',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final auth = EmployeeViewAuth(apiClient: api);
      final backend = BackendDataProvider(api: api);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                textScaler: TextScaler.linear(1.15),
              ),
              child: const EmployeeManagementPage(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Nguyễn Văn Hoàng Nam'), findsOneWidget);
      expect(find.text('Trần Thị Thu Thảo'), findsOneWidget);
      expect(find.text('Tạo tài khoản'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test('BackendDataProvider.createSystemAccount posts to /api/v1/auth/users and reloads employees', () async {
    Map<String, dynamic>? capturedBody;
    var employeeReloadCount = 0;

    final api = ApiClient(
      client: MockClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/v1/auth/users') {
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'data': {
                'id': 'u-99',
                'username': 'nv.minh',
                'fullName': 'Lê Văn Minh',
                'employeeCode': 'KyThuat-2026-009',
                'department': 'Kỹ Thuật',
                'phone': '0912345678',
                'role': 'TECHNICIAN',
                'status': 'ACTIVE',
                'faceEnrolled': false,
              },
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.method == 'GET' && request.url.path == '/api/v1/employees') {
          employeeReloadCount++;
          return http.Response(
            jsonEncode({
              'data': {
                'content': [
                  {
                    'id': 'u-99',
                    'username': 'nv.minh',
                    'fullName': 'Lê Văn Minh',
                    'employeeCode': 'KyThuat-2026-009',
                    'department': 'Kỹ Thuật',
                    'role': 'TECHNICIAN',
                    'status': 'ACTIVE',
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      }),
    );

    final backend = BackendDataProvider(api: api);
    final created = await backend.createSystemAccount(
      username: 'nv.minh',
      password: 'Password123',
      fullName: 'Lê Văn Minh',
      role: UserRole.technician,
      department: 'Kỹ Thuật',
      phone: '0912345678',
    );

    expect(capturedBody?['username'], 'nv.minh');
    expect(capturedBody?['password'], 'Password123');
    expect(capturedBody?['fullName'], 'Lê Văn Minh');
    expect(capturedBody?['role'], 'TECHNICIAN');
    expect(capturedBody?['department'], 'Kỹ Thuật');
    expect(created.employeeId, 'KyThuat-2026-009');
    expect(employeeReloadCount, 1);
    expect(backend.employees.length, 1);
  });

  testWidgets(
    'Admin sees create system account action without overflow on 360x640 and excludes ADMIN/SUPER_ADMIN/CUSTOMER roles',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = ApiClient(
        client: MockClient((request) async {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final auth = EmployeeViewAuth(apiClient: api, testRole: UserRole.admin);
      final backend = BackendDataProvider(api: api);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider.value(value: backend),
          ],
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                textScaler: TextScaler.linear(1.15),
              ),
              child: const EmployeeManagementPage(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Tạo tài khoản'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Tạo tài khoản'));
      await tester.pumpAndSettle();

      expect(find.text('Tạo tài khoản hệ thống'), findsOneWidget);
      expect(find.text('Kỹ thuật viên'), findsOneWidget);
      expect(find.text('Quản lý'), findsOneWidget);
      expect(find.text('Super Admin'), findsNothing);
      expect(find.text('Admin'), findsNothing);
      expect(find.text('Khách hàng'), findsNothing);
    },
  );
}
