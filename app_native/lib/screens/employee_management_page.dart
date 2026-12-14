import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_permission.dart';
import '../utils/auth_provider.dart';
import 'employees_page.dart';

class EmployeeManagementPage extends StatelessWidget {
  final int initialTabIndex;
  const EmployeeManagementPage({super.key, this.initialTabIndex = 0});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.can(AppPermission.viewEmployees)) {
      return const Center(
        child: Text('Bạn chưa được cấp quyền sử dụng chức năng này.'),
      );
    }

    return const EmployeesPage();
  }
}
