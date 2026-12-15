import '../widgets/permission_gate.dart';
import '../models/app_permission.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../app/app_routes.dart';
import '../app/theme_provider.dart';
import '../models/user.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';
import '../utils/notification_provider.dart';
import '../utils/update_provider.dart';
import '../widgets/navigation/app_back_button.dart';
import '../widgets/navigation/mobile_navigation_bar.dart';
import '../widgets/navigation/soft_navy_header_background.dart';
import '../widgets/repair_orders/order_manager_widgets.dart';
import '../widgets/app_quick_actions.dart';
import 'package:image_picker/image_picker.dart';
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final name = user?.name ?? 'Người dùng';
    final initials = _initials(name);
    final updateProvider = context.watch<UpdateProvider>();
    final currentVersion = updateProvider.currentVersion;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.backgroundDark
          : OrderManagerPalette.surfaceLight,
      body: SafeArea(
        child: Column(
          children: [
            // Top Navigation Bar matching Stitch & Soft Navy Header
            if (!widget.hideTopBar) _buildTopBar(isDark, user),

            // Scrollable Profile Content
            Expanded(
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 32),
                child: Column(
                  children: [
                    // Hero Section with Stitch blue top banner & overlapping avatar
                    _buildHeroSection(isDark, user, name, initials),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                      child: Column(
                        children: [
                          // Section 1: Thông tin tài khoản
                          _buildSectionHeader(isDark, 'THÔNG TIN TÀI KHOẢN'),
                          const SizedBox(height: 8),
                          _buildAccountInfoCard(isDark, user),
                          const SizedBox(height: 18),

                          // Section 2: Cài đặt & Tiện ích
                          _buildSectionHeader(isDark, 'CÀI ĐẶT & HỆ THỐNG'),
                          const SizedBox(height: 8),
                          _buildSettingsCard(isDark, user, currentVersion),
                          const SizedBox(height: 18),

                          // Section 3: Bảo mật & Tài khoản
                          _buildSectionHeader(isDark, 'BẢO MẬT & TÀI KHOẢN'),
                          const SizedBox(height: 8),
                          _buildSecurityActionsCard(isDark, user),
                        ],
                      ),
                    ),
                  ],
                ),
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

  // 1. Top Navigation Bar (Soft Navy seamless header)
  Widget _buildTopBar(bool isDark, User? user) {
    final canPop = Navigator.of(context).canPop();

    return Stack(
      children: [
        Positioned.fill(child: SoftNavyHeaderBackground(isDark: isDark)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppBackButton(
                isDark: isDark,
                icon: (widget.onNavigateToHome != null || canPop)
                    ? LucideIcons.chevronLeft
                    : LucideIcons.house,
                onPressed: () {
                  if (widget.onNavigateToHome != null) {
                    widget.onNavigateToHome!();
                  } else if (canPop) {
                    Navigator.of(context).maybePop();
                  } else {
                    Navigator.of(context).pushReplacementNamed(AppRoutes.home);
                  }
                },
              ),
              Text(
                'Hồ sơ của tôi',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : OrderManagerPalette.onSurfaceLight,
                  letterSpacing: -0.2,
                ),
              ),
              PermissionGate(
                permission: AppPermission.updateOwnProfile,
                child: InkWell(
                  onTap: user == null
                      ? null
                      : () => _showAccountSettings(user),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.surfaceDark.withValues(alpha: 0.9)
                          : Colors.white.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark
                            ? AppColors.borderDark
                            : AppColors.borderLight,
                      ),
                    ),
                    child: Icon(
                      LucideIcons.settings,
                      size: 18,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : OrderManagerPalette.onSurfaceLight,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 2. Hero Avatar & Profile Identity (Stitch Account banner + overlapping avatar)
  Widget _buildHeroSection(
    bool isDark,
    User? user,
    String name,
    String initials,
  ) {
    final cardColor = isDark ? AppColors.surfaceDark : Colors.white;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardColor,
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? AppColors.borderDark
                : OrderManagerPalette.outlineSubtleLight,
          ),
        ),
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              // Top Blue Profile Banner
              Container(
                height: 84,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF0F2544), Color(0xFF163B6E)]
                        : const [
                            OrderManagerPalette.primaryDark,
                            OrderManagerPalette.primary,
                          ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
              Positioned(
                bottom: -48,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    GestureDetector(
                      onTap: user == null ? null : _showAvatarOptionsSheet,
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [
                              OrderManagerPalette.primaryDark,
                              OrderManagerPalette.primary,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: OrderManagerPalette.primaryDark.withValues(
                                alpha: 0.2,
                              ),
                              blurRadius: 14,
                              offset: const Offset(0, 5),
                            ),
                          ],
                          border: Border.all(color: cardColor, width: 4),
                        ),
                        child: ClipOval(
                          child: _isUploadingAvatar
                              ? const Center(
                                  child: SizedBox(
                                    width: 30,
                                    height: 30,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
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
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                _buildInitialsWidget(initials),
                                      )
                                    : _buildInitialsWidget(initials)),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: PermissionGate(
                        permission: AppPermission.updateOwnProfile,
                        child: InkWell(
                          onTap: user == null ? null : _showAvatarOptionsSheet,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark
                                    ? AppColors.borderDark
                                    : AppColors.borderLight,
                                width: 1.5,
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
                              size: 15,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : OrderManagerPalette.primaryDark,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 56),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              name,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : OrderManagerPalette.onSurfaceLight,
                letterSpacing: -0.25,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (user != null && user.roleLabel.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? OrderManagerPalette.primary.withValues(alpha: 0.16)
                        : OrderManagerPalette.primaryLight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    user.roleLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFF60A5FA)
                          : OrderManagerPalette.primaryDark,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                '@${user?.username ?? 'user'}',
                style: AppTypography.metric(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondaryLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PermissionGate(
            permission: AppPermission.updateOwnProfile,
            child: ElevatedButton(
              onPressed: user == null ? null : () => _showAccountSettings(user),
              style: ElevatedButton.styleFrom(
                backgroundColor: OrderManagerPalette.primaryDark,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.pencil, size: 14),
                  SizedBox(width: 6),
                  Text(
                    'Chỉnh sửa hồ sơ',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }

  Widget _buildInitialsWidget(String initials) {
    return Center(
      child: Text(
        initials,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
        ),
      ),
    );
  }

  // 3. Section Header
  Widget _buildSectionHeader(bool isDark, String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isDark
                ? AppColors.textSecondaryDark
                : const Color(0xFF94A3B8),
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }

  // 4. Section 1: Thông tin tài khoản
  Widget _buildAccountInfoCard(bool isDark, User? user) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFF172033,
            ).withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            _buildInfoRow(
              icon: LucideIcons.user,
              iconBg: OrderManagerPalette.primaryLight,
              iconColor: OrderManagerPalette.primaryDark,
              title: 'Tên đăng nhập',
              value: user?.username ?? '-',
              isDark: isDark,
              useMetricFont: true,
            ),
            _buildDivider(isDark),
            _buildInfoRow(
              icon: LucideIcons.phone,
              iconBg: OrderManagerPalette.completedBgLight,
              iconColor: OrderManagerPalette.completedFgLight,
              title: 'Số điện thoại',
              value: user?.phone ?? '-',
              isDark: isDark,
              useMetricFont: true,
            ),
            _buildDivider(isDark),
            _buildInfoRow(
              icon: LucideIcons.building2,
              iconBg: OrderManagerPalette.pendingBgLight,
              iconColor: OrderManagerPalette.pendingFgLight,
              title: 'Bộ phận',
              value: user?.department ?? '-',
              isDark: isDark,
            ),
            _buildDivider(isDark),
            _buildInfoRow(
              icon: LucideIcons.badgeCheck,
              iconBg: OrderManagerPalette.primaryLight,
              iconColor: OrderManagerPalette.primaryDark,
              title: 'Mã nhân viên / Vai trò',
              value: user != null
                  ? '${user.employeeId.isNotEmpty ? user.employeeId : user.username} (${user.roleLabel})'
                  : '-',
              isDark: isDark,
              useMetricFont: true,
            ),
          ],
        ),
      ),
    );
  }

  // 5. Section 2: Cài đặt & Tiện ích
  Widget _buildSettingsCard(bool isDark, User? user, String currentVersion) {
    final themeProvider = Provider.of<ThemeProvider?>(context);
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFF172033,
            ).withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            _buildActionRow(
              icon: LucideIcons.userCog,
              iconBg: OrderManagerPalette.primaryLight,
              iconColor: OrderManagerPalette.primaryDark,
              title: 'Cài đặt tài khoản',
              subtitle: 'Cập nhật họ tên, điện thoại, bộ phận',
              isDark: isDark,
              onTap: user == null ? null : () => _showAccountSettings(user),
            ),
            _buildDivider(isDark),
            _buildActionRow(
              icon: LucideIcons.lockKeyhole,
              iconBg: OrderManagerPalette.primaryLight,
              iconColor: OrderManagerPalette.primaryDark,
              title: 'Đổi mật khẩu',
              subtitle: 'Cập nhật mật khẩu bảo vệ tài khoản',
              isDark: isDark,
              onTap: _showChangePassword,
            ),
            if (themeProvider != null) ...[
              _buildDivider(isDark),
              _buildActionRow(
                icon: isDark ? LucideIcons.moon : LucideIcons.sun,
                iconBg: OrderManagerPalette.primaryLight,
                iconColor: OrderManagerPalette.primaryDark,
                title: 'Giao diện',
                subtitle: isDark ? 'Chế độ tối' : 'Chế độ sáng',
                isDark: isDark,
                onTap: () => themeProvider.toggleTheme(),
              ),
            ],
            _buildDivider(isDark),
            _buildActionRow(
              icon: LucideIcons.refreshCw,
              iconBg: OrderManagerPalette.completedBgLight,
              iconColor: OrderManagerPalette.completedFgLight,
              title: 'Kiểm tra cập nhật',
              subtitle: 'Phiên bản hiện tại: v$currentVersion',
              isDark: isDark,
              onTap: () {
                context.read<UpdateProvider>().checkForUpdate(
                  context,
                  manual: true,
                );
              },
            ),
            _buildDivider(isDark),
            if (user?.role == UserRole.superAdmin ||
                user?.role == UserRole.admin) ...[
              _buildActionRow(
                icon: LucideIcons.hardDrive,
                iconBg: OrderManagerPalette.primaryLight,
                iconColor: OrderManagerPalette.primaryDark,
                title: 'Media Cleanup Engine (S3)',
                subtitle: 'Giám sát, Audit Log & dọn dẹp dữ liệu S3/PostgreSQL',
                isDark: isDark,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const MediaCleanupAdminPage(),
                    ),
                  );
                },
              ),
              _buildDivider(isDark),
            ],
            _buildActionRow(
              icon: LucideIcons.fileText,
              iconBg: OrderManagerPalette.primaryLight,
              iconColor: OrderManagerPalette.primaryDark,
              title: 'Chính sách bảo mật',
              subtitle: 'Quy định quyền riêng tư & bảo vệ dữ liệu',
              isDark: isDark,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // 6. Section 3: Bảo mật & Thao tác tài khoản
  Widget _buildSecurityActionsCard(bool isDark, User? user) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFF172033,
            ).withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            _buildActionRow(
              icon: LucideIcons.logOut,
              iconBg: OrderManagerPalette.cancelledBgLight,
              iconColor: OrderManagerPalette.cancelledFgLight,
              title: 'Đăng xuất',
              subtitle: 'Đăng xuất khỏi phiên làm việc hiện tại',
              titleColor: isDark
                  ? const Color(0xFFF87171)
                  : OrderManagerPalette.cancelledFgLight,
              isDark: isDark,
              onTap: _handleLogout,
            ),
            _buildDivider(isDark),
            _buildActionRow(
              icon: LucideIcons.userX,
              iconBg: OrderManagerPalette.cancelledBgLight,
              iconColor: AppColors.error,
              title: 'Xóa tài khoản',
              subtitle: 'Vô hiệu hóa vĩnh viễn tài khoản và dữ liệu',
              titleColor: isDark ? const Color(0xFFF87171) : AppColors.error,
              isDark: isDark,
              onTap: user == null ? null : () => _showDeleteAccountDialog(user),
            ),
          ],
        ),
      ),
    );
  }

  // Helper row for info display
  Widget _buildInfoRow({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String value,
    required bool isDark,
    bool useMetricFont = false,
  }) {
    final adaptedIconColor = isDark
        ? (iconColor == OrderManagerPalette.primaryDark
              ? const Color(0xFF60A5FA)
              : iconColor)
        : iconColor;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark
                  ? adaptedIconColor.withValues(alpha: 0.16)
                  : iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: adaptedIconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: useMetricFont
                      ? AppTypography.metric(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : OrderManagerPalette.onSurfaceLight,
                        )
                      : TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : OrderManagerPalette.onSurfaceLight,
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Helper row for interactive action
  Widget _buildActionRow({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    String? subtitle,
    Color? titleColor,
    required bool isDark,
    VoidCallback? onTap,
  }) {
    final adaptedIconColor = isDark
        ? (iconColor == OrderManagerPalette.primaryDark
              ? const Color(0xFF60A5FA)
              : iconColor)
        : iconColor;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isDark
                    ? adaptedIconColor.withValues(alpha: 0.16)
                    : iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 18, color: adaptedIconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color:
                          titleColor ??
                          (isDark
                              ? AppColors.textPrimaryDark
                              : OrderManagerPalette.onSurfaceLight),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              LucideIcons.chevronRight,
              size: 16,
              color:
                  titleColor ??
                  (isDark
                      ? AppColors.textSecondaryDark
                      : const Color(0xFF94A3B8)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider(bool isDark) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 64,
      endIndent: 14,
      color: isDark
          ? AppColors.borderDark
          : OrderManagerPalette.outlineSubtleLight,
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

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          var isDeleting = false;
          var obscurePassword = true;
          var confirmedCheckbox = false;
          final isDark = Theme.of(dialogContext).brightness == Brightness.dark;

          Future<void> submit(StateSetter setDialogState) async {
            if (!formKey.currentState!.validate()) return;
            if (!confirmedCheckbox) {
              _showSnackBar(
                'Vui lòng đánh dấu xác nhận đồng ý xóa tài khoản.',
                isError: true,
              );
              return;
            }

            setDialogState(() => isDeleting = true);
            try {
              await context.read<NotificationProvider>().prepareForLogout();
              if (!mounted) return;
              await context.read<AuthProvider>().deleteAccount(
                password: passwordController.text,
                reason: reasonController.text.trim().isEmpty
                    ? null
                    : reasonController.text.trim(),
              );

              if (!mounted || !dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              _showSnackBar(
                'Tài khoản của bạn đã được xóa và vô hiệu hóa thành công.',
              );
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
                          'Xác minh mật khẩu để tiếp tục:',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight,
                          ),
                        ),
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
