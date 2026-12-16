import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:system_inverter_likenew/app/theme_provider.dart';
import 'package:system_inverter_likenew/theme/app_theme.dart';
import 'package:system_inverter_likenew/widgets/customer/customer_profile_view.dart';

void main() {
  Widget buildSubject({
    bool isGuest = false,
    ThemeMode themeMode = ThemeMode.light,
    VoidCallback? onEditProfile,
    VoidCallback? onCopyCustomerCode,
    VoidCallback? onOpenWarranty,
    VoidCallback? onOpenSupport,
    VoidCallback? onOpenContact,
    VoidCallback? onLogout,
    VoidCallback? onLogin,
    VoidCallback? onRegister,
  }) {
    final themeProvider = ThemeProvider();
    return ChangeNotifierProvider<ThemeProvider>.value(
      value: themeProvider,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        home: Scaffold(
          body: CustomerProfileView(
            isGuest: isGuest,
            companyName: 'Nguyễn Văn A',
            contactName: 'Nguyễn Văn A',
            formattedPhone: '0909 123 456',
            email: 'nguyenvana@example.com',
            customerCode: 'KH-123456',
            username: 'nguyenvana',
            companyTaxCode: '',
            companyAddress: '243 Quốc Lộ 1A, TP. Thủ Đức, TP.HCM',
            resolvedAvatarUrl: null,
            hotlineNumber: '0909 123 456',
            hotlineLabel: 'Liên hệ kỹ thuật',
            warrantyOrderCount: 3,
            unreadNotificationsCount: 2,
            isUploadingAvatar: false,
            onRefresh: () async {},
            onEditProfile: onEditProfile ?? () {},
            onChangeAvatar: () {},
            onCopyCustomerCode: onCopyCustomerCode ?? () {},
            onCallHotline: () {},
            onOpenWarranty: onOpenWarranty ?? () {},
            onOpenSupport: onOpenSupport ?? () {},
            onOpenNotifications: () {},
            onChangePassword: () {},
            onLogout: onLogout ?? () {},
            onOpenContact: onOpenContact,
            onLogin: onLogin,
            onRegister: onRegister,
          ),
        ),
      ),
    );
  }

  testWidgets('Redesigned CustomerProfileView matches mockup sections and actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var edited = false;
    var copied = false;
    var openedHistory = false;
    var openedSupport = false;
    var openedContact = false;
    var loggedOut = false;

    await tester.pumpWidget(
      buildSubject(
        onEditProfile: () => edited = true,
        onCopyCustomerCode: () => copied = true,
        onOpenWarranty: () => openedHistory = true,
        onOpenSupport: () => openedSupport = true,
        onOpenContact: () => openedContact = true,
        onLogout: () => loggedOut = true,
      ),
    );
    await tester.pumpAndSettle();

    // Header: gear button, role, name, customer code
    expect(find.byKey(const ValueKey('profile_settings_button')), findsOneWidget);
    expect(find.text('Khách hàng'), findsOneWidget);
    expect(find.text('Nguyễn Văn A'), findsOneWidget);
    expect(find.text('KH-123456'), findsOneWidget);

    // 6 clean white menu cards in mockup order
    expect(find.text('Thông tin cá nhân'), findsOneWidget);
    expect(find.text('Địa chỉ lắp đặt'), findsOneWidget);
    expect(find.text('Lịch sử dịch vụ'), findsOneWidget);
    expect(find.text('Hỗ trợ & khiếu nại'), findsOneWidget);
    expect(find.text('Chính sách & Điều khoản'), findsOneWidget);
    expect(find.text('Liên hệ'), findsOneWidget);
    expect(find.text('Đăng xuất'), findsOneWidget);

    // Interactions
    await tester.tap(find.byKey(const ValueKey('profile_copy_customer_code')));
    expect(copied, isTrue);

    await tester.tap(find.byKey(const ValueKey('profile_edit_button')));
    expect(edited, isTrue);

    await tester.tap(find.byKey(const ValueKey('profile_warranty_card')));
    expect(openedHistory, isTrue);

    await tester.tap(find.byKey(const ValueKey('profile_support_card')));
    expect(openedSupport, isTrue);

    await tester.tap(find.byKey(const ValueKey('profile_contact_row')));
    expect(openedContact, isTrue);

    // Installation address sheet
    await tester.tap(find.byKey(const ValueKey('profile_address_row')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile_address_sheet')), findsOneWidget);
    expect(find.text('243 Quốc Lộ 1A, TP. Thủ Đức, TP.HCM'), findsOneWidget);
    Navigator.of(
      tester.element(find.byKey(const ValueKey('profile_address_sheet'))),
    ).pop();
    await tester.pumpAndSettle();

    // Settings gear opens Cài đặt ứng dụng bottom sheet
    await tester.tap(find.byKey(const ValueKey('profile_settings_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile_settings_sheet')), findsOneWidget);
    expect(find.text('Giao diện ứng dụng'), findsOneWidget);
    expect(find.text('Đổi mật khẩu'), findsOneWidget);
    Navigator.of(
      tester.element(find.byKey(const ValueKey('profile_settings_sheet'))),
    ).pop();
    await tester.pumpAndSettle();

    // Outlined pill Đăng xuất button
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('profile_logout_row')),
      find.byKey(const ValueKey('customer_profile_page')),
      const Offset(0, -200),
    );
    await tester.tap(find.byKey(const ValueKey('profile_logout_row')));
    expect(loggedOut, isTrue);
  });

  testWidgets('Guest CustomerProfileView shows Login & Register pills and hides Đăng xuất', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var loginTapped = false;
    var registerTapped = false;

    await tester.pumpWidget(
      buildSubject(
        isGuest: true,
        onLogin: () => loginTapped = true,
        onRegister: () => registerTapped = true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('profile_guest_hero_card')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile_login_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile_register_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile_logout_row')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('profile_login_button')));
    await tester.tap(find.byKey(const ValueKey('profile_register_button')));
    expect(loginTapped, isTrue);
    expect(registerTapped, isTrue);
  });
}
