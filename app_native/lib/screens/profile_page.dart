import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../app/app_routes.dart';
import '../app/theme_provider.dart';
import '../models/app_permission.dart';
import '../models/user.dart';
import '../services/google_auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';
import '../utils/notification_provider.dart';
import '../utils/update_provider.dart';
import '../widgets/app_quick_actions.dart';
import '../widgets/customer/customer_profile_view.dart';
import '../widgets/navigation/mobile_navigation_bar.dart';
import '../widgets/permission_gate.dart';
import 'media_cleanup_admin_page.dart';
import 'privacy_policy_page.dart';

/// Profile Page designed faithfully according to Stitch Home Service Marketplace
/// Preserving all existing functionality, options, dialogs, and backend integrations.
class ProfilePage extends StatefulWidget {
  final bool showBottomNav;
  final bool hideTopBar;
  final VoidCallback? onNavigateToHome;
  final void Function(int tabIndex)? onNavigateToTab;

  const ProfilePage({
    super.key,
    this.showBottomNav = false,
    this.hideTopBar = false,
    this.onNavigateToHome,
    this.onNavigateToTab,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _isUploadingAvatar = false;

  static const Color _navyHeading = Color(0xFF132668);
  static const Color _navyMenuText = Color(0xFF1A2B52);
  static const Color _navyMenuIcon = Color(0xFF283C6E);
  static const Color _mutedCode = Color(0xFF6B7C9D);
  static const Color _accentBlue = Color(0xFF1769E0);
  static const Color _outlineBlue = Color(0xFF428BF2);

  ThemeProvider? _maybeReadThemeProvider(BuildContext context) {
    try {
      return Provider.of<ThemeProvider?>(context);
    } catch (_) {
      return null;
    }
  }

  void _copyEmployeeCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã sao chép mã nhân viên "$code".',
          style: AppTypography.primary(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _navyHeading,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final name = user?.name ?? 'Người dùng';
    final initials = _initials(name);
    final updateProvider = context.watch<UpdateProvider>();
    final currentVersion = updateProvider.currentVersion;
    final themeProvider = _maybeReadThemeProvider(context);

    final pageBg = CustomerProfileView.pageBackground(isDark);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final cardBorder = isDark ? AppColors.borderDark : const Color(0xFFEBF1FA);
    final menuTextColor = isDark ? AppColors.textPrimaryDark : _navyMenuText;
    final menuIconColor = isDark ? AppColors.brandCyan : _navyMenuIcon;
    final chevronColor =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF8C9BB8);
    final dangerColor =
        isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

    final roleDisplay = (user != null && user.roleLabel.isNotEmpty)
        ? user.roleLabel
        : 'Nhân viên';
    final codeDisplay = user != null
        ? (user.employeeId.isNotEmpty ? user.employeeId : '@${user.username}')
        : '-';

    return Scaffold(
      key: const ValueKey('employee_profile_view'),
      backgroundColor: pageBg,
      body: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          children: [
            // 1. Header cong mềm xanh băng nhạt đồng bộ 100% Trang cá nhân khách hàng
            _buildCurvedHeroHeader(
              isDark: isDark,
              user: user,
              name: name,
              initials: initials,
              roleDisplay: roleDisplay,
              codeDisplay: codeDisplay,
              currentVersion: currentVersion,
              themeProvider: themeProvider,
            ),

            // 2. Danh sách thẻ menu nổi bo tròn màu trắng
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              child: Column(
                children: [
                  _buildMenuCard(
                    key: const ValueKey('profile_info_row'),
                    icon: LucideIcons.user,
                    label: 'Thông tin cá nhân',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: menuTextColor,
                    iconColor: menuIconColor,
                    chevronColor: chevronColor,
                    isDark: isDark,
                    onTap: () => _showEmployeeInfoSheet(user),
                  ),
                  PermissionGate(
                    permission: AppPermission.updateOwnProfile,
                    child: _buildMenuCard(
                      key: const ValueKey('profile_edit_row'),
                      icon: LucideIcons.userCog,
                      label: 'Chỉnh sửa hồ sơ',
                      cardBg: cardBg,
                      cardBorder: cardBorder,
                      textColor: menuTextColor,
                      iconColor: menuIconColor,
                      chevronColor: chevronColor,
                      isDark: isDark,
                      onTap: user == null
                          ? () {}
                          : () => _showAccountSettings(user),
                    ),
                  ),
                  _buildMenuCard(
                    key: const ValueKey('profile_password_row'),
                    icon: LucideIcons.lockKeyhole,
                    label: 'Đổi mật khẩu',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: menuTextColor,
                    iconColor: menuIconColor,
                    chevronColor: chevronColor,
                    isDark: isDark,
                    onTap: _showChangePassword,
                  ),
                  if (themeProvider != null)
                    _buildMenuCard(
                      key: const ValueKey('profile_theme_row'),
                      icon: isDark ? LucideIcons.moon : LucideIcons.sun,
                      label: 'Giao diện',
                      trailingText: isDark ? 'Chế độ tối' : 'Chế độ sáng',
                      cardBg: cardBg,
                      cardBorder: cardBorder,
                      textColor: menuTextColor,
                      iconColor: menuIconColor,
                      chevronColor: chevronColor,
                      isDark: isDark,
                      onTap: () => themeProvider.toggleTheme(),
                    ),
                  _buildMenuCard(
                    key: const ValueKey('profile_update_row'),
                    icon: LucideIcons.refreshCw,
                    label: 'Kiểm tra cập nhật',
                    trailingText: 'v$currentVersion',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: menuTextColor,
                    iconColor: menuIconColor,
                    chevronColor: chevronColor,
                    isDark: isDark,
                    onTap: () {
                      context.read<UpdateProvider>().checkForUpdate(
                        context,
                        manual: true,
                      );
                    },
                  ),
                  if (user?.role == UserRole.superAdmin ||
                      user?.role == UserRole.admin)
                    _buildMenuCard(
                      key: const ValueKey('profile_media_cleanup_row'),
                      icon: LucideIcons.hardDrive,
                      label: 'Media Cleanup Engine (S3)',
                      cardBg: cardBg,
                      cardBorder: cardBorder,
                      textColor: menuTextColor,
                      iconColor: menuIconColor,
                      chevronColor: chevronColor,
                      isDark: isDark,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MediaCleanupAdminPage(),
                          ),
                        );
                      },
                    ),
                  _buildMenuCard(
                    key: const ValueKey('profile_policy_row'),
                    icon: LucideIcons.fileText,
                    label: 'Chính sách & Điều khoản',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: menuTextColor,
                    iconColor: menuIconColor,
                    chevronColor: chevronColor,
                    isDark: isDark,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PrivacyPolicyPage(),
                        ),
                      );
                    },
                  ),
                  _buildMenuCard(
                    key: const ValueKey('profile_delete_row'),
                    icon: LucideIcons.userX,
                    label: 'Xóa tài khoản',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: dangerColor,
                    iconColor: dangerColor,
                    chevronColor: dangerColor.withValues(alpha: 0.7),
                    isDark: isDark,
                    marginBottom: 0,
                    onTap: user == null
                        ? () {}
                        : () => _showDeleteAccountDialog(user),
                  ),

                  const SizedBox(height: 22),

                  // 3. Nút Đăng xuất dạng pill viền xanh đồng bộ Trang cá nhân khách hàng
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton(
                      key: const ValueKey('profile_logout_button'),
                      onPressed: _handleLogout,
                      style: OutlinedButton.styleFrom(
                        backgroundColor:
                            isDark ? AppColors.surfaceDark : Colors.white,
                        foregroundColor:
                            isDark ? AppColors.brandCyan : _accentBlue,
                        side: BorderSide(
                          color: isDark ? AppColors.brandCyan : _outlineBlue,
                          width: 1.35,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        'Đăng xuất',
                        style: AppTypography.primary(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.brandCyan : _accentBlue,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: widget.showBottomNav
          ? MobileNavigationBar(
              isDark: isDark,
              profileSelected: true,
              onHome:
                  widget.onNavigateToHome ??
                  () => Navigator.of(
                    context,
                  ).pushReplacementNamed(AppRoutes.home),
              onBooking: () => showAppQuickActions(
                context,
                onNavigateToTab: widget.onNavigateToTab,
              ),
              onProfile: () {},
            )
          : null,
    );
  }

  Widget _buildCurvedHeroHeader({
    required bool isDark,
    required User? user,
    required String name,
    required String initials,
    required String roleDisplay,
    required String codeDisplay,
    required String currentVersion,
    required ThemeProvider? themeProvider,
  }) {
    final topPadding =
        widget.hideTopBar ? 4.0 : MediaQuery.paddingOf(context).top;
    final canPop = Navigator.of(context).canPop();
    final showBack = !widget.hideTopBar &&
        (widget.onNavigateToHome != null || canPop);
    final headingColor = isDark ? AppColors.textPrimaryDark : _navyHeading;
    final subColor = isDark ? AppColors.textSecondaryDark : _mutedCode;
    final gearColor = isDark ? AppColors.brandCyan : _accentBlue;
    final avatarBg = isDark ? const Color(0xFF1C3357) : const Color(0xFFC5DDFD);
    final avatarIconColor =
        isDark ? AppColors.brandCyan : const Color(0xFF2374EA);

    return ClipPath(
      clipper: _EmployeeCurvedHeaderClipper(),
      child: Container(
        key: const ValueKey('employee_profile_curved_header'),
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: CustomerProfileView.headerGradient(isDark),
        ),
        child: Stack(
          children: [
            // 2 họa tiết tròn sáng cong nhẹ đồng bộ nền Trang cá nhân khách hàng
            Positioned(
              left: -60,
              top: topPadding + 10,
              child: IgnorePointer(
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (isDark ? AppColors.brandCyan : Colors.white)
                        .withValues(alpha: isDark ? 0.05 : 0.34),
                  ),
                ),
              ),
            ),
            Positioned(
              right: -50,
              bottom: -30,
              child: IgnorePointer(
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (isDark
                            ? AppColors.brandBlue
                            : const Color(0xFFBFDBFE))
                        .withValues(alpha: isDark ? 0.08 : 0.25),
                  ),
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.fromLTRB(20, topPadding + 10, 20, 34),
              child: Column(
                children: [
                  // Hàng trên cùng: Nút quay lại (nếu standalone) & Icon cài đặt góc phải
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (showBack)
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: const ValueKey('employee_profile_back_btn'),
                            onTap: () {
                              if (widget.onNavigateToHome != null) {
                                widget.onNavigateToHome!();
                              } else if (canPop) {
                                Navigator.of(context).maybePop();
                              } else {
                                Navigator.of(
                                  context,
                                ).pushReplacementNamed(AppRoutes.home);
                              }
                            },
                            borderRadius: BorderRadius.circular(22),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Icon(
                                LucideIcons.chevronLeft,
                                size: 24,
                                color: headingColor,
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox(width: 40),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: const ValueKey('profile_settings_button'),
                          onTap: () => _showSettingsBottomSheet(
                            user: user,
                            currentVersion: currentVersion,
                            themeProvider: themeProvider,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              Icons.settings,
                              size: 26,
                              color: gearColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Avatar tròn ở trung tâm
                  GestureDetector(
                    onTap: (_isUploadingAvatar || user == null)
                        ? null
                        : _showAvatarOptionsSheet,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: avatarBg,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF1D6CE0).withValues(
                                  alpha: isDark ? 0.16 : 0.10,
                                ),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: _isUploadingAvatar
                                ? Center(
                                    child: SizedBox(
                                      width: 26,
                                      height: 26,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: avatarIconColor,
                                      ),
                                    ),
                                  )
                                : (user?.avatar != null &&
                                          user!.avatar!.isNotEmpty
                                      ? Image.network(
                                          context
                                              .read<AuthProvider>()
                                              .api
                                              .resolveUrl(user.avatar!),
                                          width: 88,
                                          height: 88,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) =>
                                              _buildInitialsWidget(
                                                initials,
                                                avatarIconColor,
                                              ),
                                        )
                                      : _buildInitialsWidget(
                                          initials,
                                          avatarIconColor,
                                        )),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: PermissionGate(
                            permission: AppPermission.updateOwnProfile,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.surfaceDark
                                    : Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: avatarBg,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.10),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                LucideIcons.camera,
                                size: 12,
                                color: avatarIconColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Vai trò & Họ tên nhân viên
                  Text(
                    roleDisplay,
                    textAlign: TextAlign.center,
                    style: AppTypography.primary(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: headingColor,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name,
                    key: const ValueKey('employee_profile_name'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.primary(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: headingColor,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    key: const ValueKey('profile_copy_employee_code'),
                    onTap: () => _copyEmployeeCode(codeDisplay),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      child: Text(
                        codeDisplay,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.metric(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: subColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInitialsWidget(String initials, [Color iconColor = Colors.white]) {
    return Center(
      child: Text(
        initials,
        style: AppTypography.primary(
          color: iconColor,
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required Key key,
    required IconData icon,
    required String label,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color iconColor,
    required Color chevronColor,
    required bool isDark,
    required VoidCallback onTap,
    String? trailingText,
    double marginBottom = 10,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: marginBottom),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF132668).withValues(
              alpha: isDark ? 0.18 : 0.045,
            ),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Icon(icon, size: 21, color: iconColor),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.primary(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                ),
                if (trailingText != null) ...[
                  Text(
                    trailingText,
                    style: AppTypography.primary(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : _mutedCode,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: chevronColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEmployeeInfoSheet(User? user) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : const Color(0xFFE4ECF7);
    final textPrimary = isDark ? AppColors.textPrimaryDark : _navyMenuText;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final iconColor = isDark ? AppColors.brandCyan : _accentBlue;

    Widget buildSheetInfoRow({
      required IconData icon,
      required String title,
      required String value,
      bool useMetricFont = false,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: isDark ? 0.16 : 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.primary(
                      fontSize: 12,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: useMetricFont
                        ? AppTypography.metric(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          )
                        : AppTypography.primary(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return SafeArea(
          child: Container(
            key: const ValueKey('employee_profile_info_sheet'),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Thông tin cá nhân',
                  style: AppTypography.primary(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                buildSheetInfoRow(
                  icon: LucideIcons.user,
                  title: 'Tên đăng nhập',
                  value: user?.username ?? '-',
                  useMetricFont: true,
                ),
                Divider(height: 1, color: border),
                buildSheetInfoRow(
                  icon: LucideIcons.phone,
                  title: 'Số điện thoại',
                  value: (user?.phone?.trim().isNotEmpty == true)
                      ? user!.phone!
                      : '-',
                  useMetricFont: true,
                ),
                Divider(height: 1, color: border),
                buildSheetInfoRow(
                  icon: LucideIcons.building2,
                  title: 'Bộ phận',
                  value: (user?.department?.trim().isNotEmpty == true)
                      ? user!.department!
                      : '-',
                ),
                Divider(height: 1, color: border),
                buildSheetInfoRow(
                  icon: LucideIcons.badgeCheck,
                  title: 'Mã nhân viên / Vai trò',
                  value: user != null
                      ? '${user.employeeId.isNotEmpty ? user.employeeId : user.username} (${user.roleLabel})'
                      : '-',
                  useMetricFont: true,
                ),
                const SizedBox(height: 16),
                PermissionGate(
                  permission: AppPermission.updateOwnProfile,
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: user == null
                          ? null
                          : () {
                              Navigator.of(sheetCtx).pop();
                              _showAccountSettings(user);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accentBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        'Chỉnh sửa hồ sơ',
                        style: AppTypography.primary(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSettingsBottomSheet({
    required User? user,
    required String currentVersion,
    required ThemeProvider? themeProvider,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : const Color(0xFFE4ECF7);
    final textPrimary = isDark ? AppColors.textPrimaryDark : _navyMenuText;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final accent = isDark ? AppColors.brandCyan : _accentBlue;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return SafeArea(
          child: Material(
            key: const ValueKey('profile_settings_sheet'),
            color: surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(24),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Cài đặt ứng dụng',
                  style: AppTypography.primary(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                if (themeProvider != null) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      isDark ? LucideIcons.moon : LucideIcons.sun,
                      color: accent,
                    ),
                    title: Text(
                      'Giao diện tối',
                      style: AppTypography.primary(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      isDark ? 'Đang bật chế độ tối' : 'Đang dùng chế độ sáng',
                      style: AppTypography.primary(
                        fontSize: 12.5,
                        color: textSecondary,
                      ),
                    ),
                    trailing: Switch(
                      value: isDark,
                      activeThumbColor: accent,
                      onChanged: (_) => themeProvider.toggleTheme(),
                    ),
                  ),
                  Divider(height: 1, color: border),
                ],
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(LucideIcons.lockKeyhole, color: accent),
                  title: Text(
                    'Đổi mật khẩu',
                    style: AppTypography.primary(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                  trailing: Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: textSecondary,
                  ),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _showChangePassword();
                  },
                ),
                Divider(height: 1, color: border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(LucideIcons.refreshCw, color: accent),
                  title: Text(
                    'Kiểm tra cập nhật',
                    style: AppTypography.primary(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Phiên bản hiện tại: v$currentVersion',
                    style: AppTypography.primary(
                      fontSize: 12.5,
                      color: textSecondary,
                    ),
                  ),
                  trailing: Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: textSecondary,
                  ),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    context.read<UpdateProvider>().checkForUpdate(
                      context,
                      manual: true,
                    );
                  },
                ),
              ],
            ),
            ),
          ),
        );
      },
    );
  }

  // =========================================================================
  // PRESERVED MODALS & ACTION HANDLERS (Identical Logic & Validation)
  // =========================================================================

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null) return;

      setState(() => _isUploadingAvatar = true);
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      await context.read<AuthProvider>().uploadAvatar(bytes, picked.name);
      if (!mounted) return;
      _showSnackBar('Cập nhật ảnh đại diện thành công.');
    } on ApiException catch (e) {
      if (!mounted) return;
      _showSnackBar(e.message, isError: true);
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Không thể tải ảnh lên: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
      }
    }
  }

  void _showAvatarOptionsSheet() {
    final user = context.read<AuthProvider>().currentUser;
    if (user == null) return;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Cập nhật ảnh đại diện',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              ListTile(
                leading: const Icon(LucideIcons.camera, color: Color(0xFF2563EB)),
                title: const Text('Chụp ảnh mới'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _pickAndUploadAvatar(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(LucideIcons.image, color: Color(0xFF16A34A)),
                title: const Text('Chọn từ thư viện'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _pickAndUploadAvatar(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(LucideIcons.userCog, color: Color(0xFF4F46E5)),
                title: const Text('Chỉnh sửa thông tin tài khoản'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _showAccountSettings(user);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Đăng xuất'),
          content: const Text(
            'Bạn có chắc chắn muốn đăng xuất khỏi tài khoản?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Đăng xuất'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      try {
        await context.read<NotificationProvider>().prepareForLogout();
        if (!mounted) return;
        await context.read<AuthProvider>().logout();
      } catch (_) {
        _showSnackBar('Không thể đăng xuất. Vui lòng thử lại.', isError: true);
      }
    }
  }

  Future<void> _showAccountSettings(User user) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: user.name);
    final phoneController = TextEditingController(text: user.phone ?? '');
    final departmentController = TextEditingController(
      text: user.department ?? '',
    );

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          var isSaving = false;

          Future<void> submit(StateSetter setDialogState) async {
            if (!formKey.currentState!.validate()) return;

            setDialogState(() => isSaving = true);
            try {
              await context.read<AuthProvider>().updateProfile(
                fullName: nameController.text.trim(),
                phone: phoneController.text.trim(),
                department: departmentController.text.trim(),
              );

              if (!mounted || !dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              _showSnackBar('Đã cập nhật thông tin tài khoản thành công.');
            } on ApiException catch (error) {
              if (dialogContext.mounted) {
                _showSnackBar(error.message, isError: true);
              }
            } catch (_) {
              if (dialogContext.mounted) {
                _showSnackBar(
                  'Không thể cập nhật thông tin. Vui lòng thử lại.',
                  isError: true,
                );
              }
            } finally {
              if (dialogContext.mounted) {
                setDialogState(() => isSaving = false);
              }
            }
          }

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                title: const Text(
                  'Cài đặt tài khoản',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                content: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Center(
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
                                  ),
                                  border: Border.all(color: Colors.white, width: 2.5),
                                ),
                                child: ClipOval(
                                  child: user.avatar != null && user.avatar!.isNotEmpty
                                      ? Image.network(
                                          context.read<AuthProvider>().api.resolveUrl(user.avatar!),
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) =>
                                              _buildInitialsWidget(_initials(user.name)),
                                        )
                                      : _buildInitialsWidget(_initials(user.name)),
                                ),
                              ),
                              Positioned(
                                bottom: -2,
                                right: -2,
                                child: InkWell(
                                  onTap: () {
                                    Navigator.of(dialogContext).pop();
                                    _showAvatarOptionsSheet();
                                  },
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF2563EB),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(LucideIcons.camera, size: 14, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                        controller: nameController,
                        decoration: _inputDecoration('Họ tên'),
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Vui lòng nhập họ tên.';
                          }
                          if (value.trim().length > 100) {
                            return 'Họ tên tối đa 100 ký tự.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: phoneController,
                        decoration: _inputDecoration('Số điện thoại'),
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          final phone = value?.trim() ?? '';
                          if (phone.isEmpty) return null;
                          if (!RegExp(r'^[0-9]{10,11}$').hasMatch(phone)) {
                            return 'Số điện thoại phải có 10-11 chữ số.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: departmentController,
                        decoration: _inputDecoration('Bộ phận'),
                        textInputAction: TextInputAction.done,
                        validator: (value) {
                          if ((value?.trim().length ?? 0) > 100) {
                            return 'Bộ phận tối đa 100 ký tự.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                  TextButton(
                    onPressed: isSaving
                        ? null
                        : () {
                            FocusScope.of(dialogContext).unfocus();
                            Navigator.of(dialogContext).pop();
                          },
                    child: const Text('Hủy'),
                  ),
                  FilledButton(
                    onPressed: isSaving ? null : () => submit(setDialogState),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Lưu thay đổi'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      Future.delayed(const Duration(milliseconds: 500), () {
        nameController.dispose();
        phoneController.dispose();
        departmentController.dispose();
      });
    }
  }

  Future<void> _showChangePassword() async {
    final formKey = GlobalKey<FormState>();
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          var isSaving = false;

          Future<void> submit(StateSetter setDialogState) async {
            if (!formKey.currentState!.validate()) return;

            setDialogState(() => isSaving = true);
            try {
              await context.read<AuthProvider>().changePassword(
                currentPassword: currentController.text,
                newPassword: newController.text,
                confirmPassword: confirmController.text,
              );

              if (!mounted || !dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              _showSnackBar('Đổi mật khẩu thành công. Vui lòng đăng nhập lại.');
            } on ApiException catch (error) {
              if (dialogContext.mounted) {
                _showSnackBar(error.message, isError: true);
              }
            } catch (_) {
              if (dialogContext.mounted) {
                _showSnackBar(
                  'Không thể đổi mật khẩu. Vui lòng thử lại.',
                  isError: true,
                );
              }
            } finally {
              if (dialogContext.mounted) {
                setDialogState(() => isSaving = false);
              }
            }
          }

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                title: const Text(
                  'Đổi mật khẩu',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                content: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: currentController,
                        decoration: _inputDecoration('Mật khẩu hiện tại'),
                        obscureText: true,
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Vui lòng nhập mật khẩu hiện tại.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: newController,
                        decoration: _inputDecoration('Mật khẩu mới'),
                        obscureText: true,
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          final password = value ?? '';
                          if (!RegExp(
                            r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).{8,}$',
                          ).hasMatch(password)) {
                            return 'Tối thiểu 8 ký tự, gồm chữ hoa, chữ thường và số.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmController,
                        decoration: _inputDecoration('Xác nhận mật khẩu mới'),
                        obscureText: true,
                        textInputAction: TextInputAction.done,
                        validator: (value) {
                          if (value != newController.text) {
                            return 'Mật khẩu xác nhận không khớp.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSaving
                        ? null
                        : () {
                            FocusScope.of(dialogContext).unfocus();
                            Navigator.of(dialogContext).pop();
                          },
                    child: const Text('Hủy'),
                  ),
                  FilledButton(
                    onPressed: isSaving ? null : () => submit(setDialogState),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Đổi mật khẩu'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      Future.delayed(const Duration(milliseconds: 500), () {
        currentController.dispose();
        newController.dispose();
        confirmController.dispose();
      });
    }
  }

  Future<void> _showDeleteAccountDialog(User user) async {
    final formKey = GlobalKey<FormState>();
    final passwordController = TextEditingController();
    final reasonController = TextEditingController();
    final requiresGoogleReauth = !user.hasPassword && user.googleLinked;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          var isDeleting = false;
          var obscurePassword = true;
          var confirmedCheckbox = false;
          final isDark = Theme.of(dialogContext).brightness == Brightness.dark;

          Future<void> submit(StateSetter setDialogState) async {
            if (!requiresGoogleReauth && !formKey.currentState!.validate()) return;
            if (!confirmedCheckbox) {
              _showSnackBar(
                'Vui lòng đánh dấu xác nhận đồng ý xóa tài khoản.',
                isError: true,
              );
              return;
            }

            setDialogState(() => isDeleting = true);
            try {
              String? googleIdToken;
              if (requiresGoogleReauth) {
                googleIdToken = await context
                    .read<AuthProvider>()
                    .googleAuth
                    .obtainIdToken();
                if (!mounted) return;
              }
              await context.read<NotificationProvider>().prepareForLogout();
              if (!mounted) return;
              await context.read<AuthProvider>().deleteAccount(
                password: requiresGoogleReauth ? null : passwordController.text,
                googleIdToken: googleIdToken,
                reason: reasonController.text.trim().isEmpty
                    ? null
                    : reasonController.text.trim(),
              );

              if (!mounted || !dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              _showSnackBar(
                'Tài khoản của bạn đã được xóa và vô hiệu hóa thành công.',
              );
            } on GoogleAuthCancelledException {
              if (dialogContext.mounted) {
                _showSnackBar('Đã hủy xác thực Google.', isError: true);
              }
            } on ApiException catch (error) {
              if (dialogContext.mounted) {
                _showSnackBar(error.message, isError: true);
              }
            } catch (_) {
              if (dialogContext.mounted) {
                _showSnackBar(
                  'Không thể xóa tài khoản. Vui lòng thử lại.',
                  isError: true,
                );
              }
            } finally {
              if (dialogContext.mounted) {
                setDialogState(() => isDeleting = false);
              }
            }
          }

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                title: const Row(
                  children: [
                    Icon(
                      LucideIcons.alertTriangle,
                      color: Colors.red,
                      size: 24,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Xóa tài khoản',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(
                              alpha: isDark ? 0.15 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.3),
                            ),
                          ),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CẢNH BÁO BẢO MẬT & DỮ LIỆU:',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                '• Hành động này không thể hoàn tác.\n'
                                '• Mọi quyền truy cập hệ thống và phiên đăng nhập sẽ bị chấm dứt ngay lập tức.\n'
                                '• Dữ liệu tài khoản cá nhân và thông báo đẩy sẽ bị hủy bỏ hoàn toàn.\n'
                                '• Tài khoản sẽ bị vô hiệu hóa theo đúng quy trình bảo mật hệ thống.',
                                style: TextStyle(fontSize: 12, height: 1.4),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          requiresGoogleReauth
                              ? 'Tài khoản này đăng nhập bằng Google. Nhấn Xác nhận để xác thực lại với Google trước khi xóa:'
                              : 'Xác minh mật khẩu để tiếp tục:',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight,
                          ),
                        ),
                        if (!requiresGoogleReauth) ...[
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: passwordController,
                            decoration: InputDecoration(
                              labelText: 'Mật khẩu hiện tại *',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscurePassword
                                      ? LucideIcons.eyeOff
                                      : LucideIcons.eye,
                                  size: 18,
                                ),
                                onPressed: () {
                                  setDialogState(() {
                                    obscurePassword = !obscurePassword;
                                  });
                                },
                              ),
                            ),
                            obscureText: obscurePassword,
                            textInputAction: TextInputAction.next,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Vui lòng nhập mật khẩu xác nhận.';
                              }
                              return null;
                            },
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: reasonController,
                          decoration: InputDecoration(
                            labelText: 'Lý do xóa (tùy chọn)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          textInputAction: TextInputAction.done,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: isDeleting
                              ? null
                              : () {
                                  setDialogState(() {
                                    confirmedCheckbox = !confirmedCheckbox;
                                  });
                                },
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6.0),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: Checkbox(
                                    value: confirmedCheckbox,
                                    activeColor: Colors.red,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    onChanged: isDeleting
                                        ? null
                                        : (val) {
                                            setDialogState(() {
                                              confirmedCheckbox = val ?? false;
                                            });
                                          },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Tôi hiểu và đồng ý xóa vĩnh viễn tài khoản này.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isDeleting
                        ? null
                        : () {
                            FocusScope.of(dialogContext).unfocus();
                            Navigator.of(dialogContext).pop();
                          },
                    child: const Text('Hủy'),
                  ),
                  FilledButton(
                    onPressed: isDeleting ? null : () => submit(setDialogState),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isDeleting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Xác nhận xóa tài khoản'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      Future.delayed(const Duration(milliseconds: 500), () {
        passwordController.dispose();
        reasonController.dispose();
      });
    }
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
      ),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return 'ND';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return '${words.first.substring(0, 1)}${words.last.substring(0, 1)}'
        .toUpperCase();
  }
}

class _EmployeeCurvedHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const curveHeight = 26.0;
    final path = Path()
      ..lineTo(0, size.height - curveHeight)
      ..quadraticBezierTo(
        size.width / 2,
        size.height + curveHeight,
        size.width,
        size.height - curveHeight,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
