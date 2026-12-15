import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app/theme_provider.dart';
import '../../screens/privacy_policy_page.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/update_provider.dart';
import '../repair_orders/order_manager_widgets.dart';

/// Dedicated Customer Profile & App Settings page shown on the "Cá nhân" navbar tab.
/// Displays customer name & enterprise partner identity, quick links to Warranty/Support,
/// application settings (Dark Mode, Updates, Privacy Policy), and account security actions.
class CustomerProfileView extends StatelessWidget {
  const CustomerProfileView({
    super.key,
    required this.companyName,
    required this.contactName,
    required this.formattedPhone,
    required this.email,
    required this.customerCode,
    required this.username,
    required this.companyTaxCode,
    required this.companyAddress,
    required this.resolvedAvatarUrl,
    required this.hotlineNumber,
    required this.hotlineLabel,
    required this.warrantyOrderCount,
    required this.unreadNotificationsCount,
    required this.isUploadingAvatar,
    required this.onRefresh,
    required this.onEditProfile,
    required this.onChangeAvatar,
    required this.onCopyCustomerCode,
    required this.onCallHotline,
    required this.onOpenWarranty,
    required this.onOpenSupport,
    required this.onOpenNotifications,
    required this.onChangePassword,
    required this.onLogout,
    this.isGuest = false,
    this.onLogin,
    this.onRegister,
    this.settingsSectionKey,
  });

  final String companyName;
  final String contactName;
  final String formattedPhone;
  final String email;
  final String customerCode;
  final String username;
  final String companyTaxCode;
  final String companyAddress;
  final String? resolvedAvatarUrl;
  final String hotlineNumber;
  final String hotlineLabel;
  final int warrantyOrderCount;
  final int unreadNotificationsCount;
  final bool isUploadingAvatar;
  final Future<void> Function() onRefresh;
  final VoidCallback onEditProfile;
  final VoidCallback onChangeAvatar;
  final VoidCallback onCopyCustomerCode;
  final VoidCallback onCallHotline;
  final VoidCallback onOpenWarranty;
  final VoidCallback onOpenSupport;
  final VoidCallback onOpenNotifications;
  final VoidCallback onChangePassword;
  final VoidCallback onLogout;
  final bool isGuest;
  final VoidCallback? onLogin;
  final VoidCallback? onRegister;
  final GlobalKey? settingsSectionKey;

  ThemeProvider? _maybeWatchThemeProvider(BuildContext context) {
    try {
      return context.watch<ThemeProvider>();
    } catch (_) {
      return null;
    }
  }

  UpdateProvider? _maybeWatchUpdateProvider(BuildContext context) {
    try {
      return context.watch<UpdateProvider>();
    } catch (_) {
      return null;
    }
  }

  String _initials(String source) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) return 'KH';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = _maybeWatchThemeProvider(context);
    final updateProvider = _maybeWatchUpdateProvider(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? AppColors.textPrimaryDark
        : OrderManagerPalette.onSurfaceLight;
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;

    final codeDisplay = customerCode.isNotEmpty
        ? customerCode
        : (username.isNotEmpty ? username : 'Chưa cập nhật');
    final initials = _initials(
      contactName.isNotEmpty ? contactName : companyName,
    );
    final currentVersion = updateProvider?.currentVersion ?? '1.0.0';

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppColors.brandBlue,
      child: ListView(
        key: const ValueKey('customer_profile_page'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          // 1. Customer Identity Hero Card (Guest Login/Register vs Authenticated)
          if (isGuest)
            Container(
              key: const ValueKey('profile_guest_hero_card'),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    OrderManagerPalette.primaryDark,
                    OrderManagerPalette.primary,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: OrderManagerPalette.primaryDark.withValues(
                      alpha: 0.2,
                    ),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.75),
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          LucideIcons.userRound,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Chào mừng đến với LikeNew',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Đăng nhập hoặc đăng ký tài khoản doanh nghiệp để theo dõi sửa chữa, báo giá & bảo hành.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.white.withValues(alpha: 0.85),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          key: const ValueKey('profile_login_button'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.brandNavy,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: onLogin,
                          icon: const Icon(LucideIcons.logIn, size: 16),
                          label: const Text(
                            'Đăng nhập',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const ValueKey('profile_register_button'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.white.withValues(alpha: 0.12),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.65),
                              width: 1.4,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: onRegister,
                          icon: const Icon(LucideIcons.userPlus, size: 16),
                          label: const Text(
                            'Đăng ký',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  OrderManagerPalette.primaryDark,
                  OrderManagerPalette.primary,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: OrderManagerPalette.primaryDark.withValues(alpha: 0.2),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Avatar with edit camera badge
                    GestureDetector(
                      onTap: isUploadingAvatar ? null : onChangeAvatar,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.85),
                                width: 2.5,
                              ),
                            ),
                            child: ClipOval(
                              child: isUploadingAvatar
                                  ? const Center(
                                      child: SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      ),
                                    )
                                  : (resolvedAvatarUrl != null &&
                                            resolvedAvatarUrl!.isNotEmpty
                                        ? Image.network(
                                            resolvedAvatarUrl!,
                                            width: 68,
                                            height: 68,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) => Center(
                                              child: Text(
                                                initials,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 22,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          )
                                        : Center(
                                            child: Text(
                                              initials,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 22,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          )),
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.brandNavy,
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                LucideIcons.camera,
                                size: 12,
                                color: AppColors.brandNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            companyName,
                            key: const ValueKey('profile_customer_name'),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              height: 1.25,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          if (contactName.isNotEmpty &&
                              contactName != companyName)
                            Text(
                              contactName,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.white.withValues(alpha: 0.88),
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          if (formattedPhone.isNotEmpty)
                            Text(
                              formattedPhone,
                              style: AppTypography.metric(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          const SizedBox(height: 8),
                          // Partner badge pill
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A).withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    LucideIcons.crown,
                                    size: 11,
                                    color: Color(0xFFFBBF24),
                                  ),
                                  const SizedBox(width: 5),
                                  const Text(
                                    'ĐỐI TÁC DOANH NGHIỆP',
                                    style: TextStyle(
                                      color: Color(0xFFFCD34D),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    width: 1,
                                    height: 9,
                                    color: Colors.white.withValues(alpha: 0.28),
                                  ),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF10B981),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    '24/7',
                                    style: TextStyle(
                                      color: Color(0xFF34D399),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Copyable Customer Code Row
                InkWell(
                  key: const ValueKey('profile_copy_customer_code'),
                  onTap: onCopyCustomerCode,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Mã khách hàng:',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '#$codeDisplay',
                            style: AppTypography.metric(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          LucideIcons.copy,
                          size: 14,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Quick Actions: Edit Profile + Call Tech
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const ValueKey('profile_edit_button'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.brandNavy,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onEditProfile,
                        icon: const Icon(LucideIcons.userCog, size: 15),
                        label: const Text(
                          'Hồ sơ cá nhân',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('profile_call_tech_button'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onCallHotline,
                        icon: const Icon(LucideIcons.phoneCall, size: 14),
                        label: const Text(
                          'Gọi kỹ thuật',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. Quick Access Services (Warranty & Support)
          Row(
            children: [
              if (!isGuest) ...[
                Expanded(
                  child: _buildQuickServiceCard(
                    key: const ValueKey('profile_warranty_card'),
                    icon: LucideIcons.shieldCheck,
                    iconBg: const Color(0xFFEFF6FF),
                    iconColor: AppColors.brandBlue,
                    title: 'Sổ bảo hành',
                    subtitle: '$warrantyOrderCount thiết bị',
                    isDark: isDark,
                    surface: surface,
                    border: border,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    onTap: onOpenWarranty,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: _buildQuickServiceCard(
                  key: const ValueKey('profile_support_card'),
                  icon: LucideIcons.headset,
                  iconBg: const Color(0xFFECFDF5),
                  iconColor: const Color(0xFF059669),
                  title: 'Hỗ trợ kỹ thuật',
                  subtitle: hotlineNumber,
                  isDark: isDark,
                  surface: surface,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: onOpenSupport,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 3. Unified Menu Card (App Settings, Security & Account Actions)
          Container(
            key: settingsSectionKey,
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
              boxShadow: [
                BoxShadow(
                  color: const Color(
                    0xFF172033,
                  ).withValues(alpha: isDark ? 0.16 : 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Column(
                children: [
                  // Theme mode setting (System / Light / Dark)
                  Builder(
                    builder: (_) {
                      final activeMode =
                          themeProvider?.themeMode ?? ThemeMode.system;
                      final modeSubtitle = switch (activeMode) {
                        ThemeMode.system => isDark
                            ? 'Theo cài đặt máy (hiện tại: Nền tối)'
                            : 'Theo cài đặt máy (hiện tại: Nền sáng)',
                        ThemeMode.dark => 'Luôn dùng chế độ nền tối',
                        ThemeMode.light => 'Luôn dùng chế độ nền sáng',
                      };
                      final modeIcon = switch (activeMode) {
                        ThemeMode.system => LucideIcons.smartphone,
                        ThemeMode.dark => LucideIcons.moon,
                        ThemeMode.light => LucideIcons.sun,
                      };
                      final segmentBg = isDark
                          ? AppColors.backgroundDark
                          : const Color(0xFFF1F5F9);
                      final selectedBg = OrderManagerPalette.primaryDark;

                      Widget buildModeOption({
                        required Key key,
                        required ThemeMode mode,
                        required IconData icon,
                        required String label,
                      }) {
                        final selected = activeMode == mode;
                        return Expanded(
                          child: InkWell(
                            key: key,
                            borderRadius: BorderRadius.circular(10),
                            onTap: themeProvider == null
                                ? null
                                : () => themeProvider.setThemeMode(mode),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? selectedBg
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    icon,
                                    size: 14,
                                    color: selected
                                        ? Colors.white
                                        : textSecondary,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: selected
                                            ? Colors.white
                                            : textSecondary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      return Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF162338)
                                        : const Color(0xFFEEF2FF),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    modeIcon,
                                    size: 18,
                                    color: isDark
                                        ? AppColors.brandCyan
                                        : const Color(0xFF4F46E5),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Giao diện ứng dụng',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        modeSubtitle,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              key: const ValueKey(
                                'customer_theme_mode_selector',
                              ),
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: segmentBg,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: border),
                              ),
                              child: Row(
                                children: [
                                  buildModeOption(
                                    key: const ValueKey(
                                      'customer_theme_mode_system',
                                    ),
                                    mode: ThemeMode.system,
                                    icon: LucideIcons.smartphone,
                                    label: 'Hệ thống',
                                  ),
                                  const SizedBox(width: 4),
                                  buildModeOption(
                                    key: const ValueKey(
                                      'customer_theme_mode_light',
                                    ),
                                    mode: ThemeMode.light,
                                    icon: LucideIcons.sun,
                                    label: 'Sáng',
                                  ),
                                  const SizedBox(width: 4),
                                  buildModeOption(
                                    key: const ValueKey(
                                      'customer_theme_mode_dark',
                                    ),
                                    mode: ThemeMode.dark,
                                    icon: LucideIcons.moon,
                                    label: 'Tối',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (!isGuest) ...[
                    _buildDivider(border),
                    _buildActionRow(
                      icon: LucideIcons.bell,
                      iconBg: const Color(0xFFEFF6FF),
                      iconColor: const Color(0xFF2563EB),
                      title: 'Thông báo đơn hàng',
                      subtitle: unreadNotificationsCount > 0
                          ? '$unreadNotificationsCount thông báo chưa đọc'
                          : 'Xem tất cả thông báo cập nhật',
                      isDark: isDark,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      trailingBadge: unreadNotificationsCount > 0
                          ? (unreadNotificationsCount > 9
                                ? '9+'
                                : '$unreadNotificationsCount')
                          : null,
                      onTap: onOpenNotifications,
                    ),
                  ],
                  _buildDivider(border),
                  _buildActionRow(
                    icon: LucideIcons.refreshCw,
                    iconBg: const Color(0xFFF0FDF4),
                    iconColor: const Color(0xFF16A34A),
                    title: 'Kiểm tra cập nhật',
                    subtitle: 'Phiên bản hiện tại: v$currentVersion',
                    isDark: isDark,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    onTap: () {
                      if (updateProvider != null) {
                        updateProvider.checkForUpdate(
                          context,
                          manual: true,
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Ứng dụng đang ở phiên bản mới nhất (v$currentVersion)',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  _buildDivider(border),
                  _buildActionRow(
                    icon: LucideIcons.shieldCheck,
                    iconBg: const Color(0xFFFAF5FF),
                    iconColor: const Color(0xFF9333EA),
                    title: 'Chính sách bảo mật',
                    subtitle: 'Quy định quyền riêng tư & bảo vệ dữ liệu',
                    isDark: isDark,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PrivacyPolicyPage(),
                        ),
                      );
                    },
                  ),
                  if (!isGuest) ...[
                    _buildDivider(border),
                    _buildActionRow(
                      key: const ValueKey('profile_change_password_row'),
                      icon: LucideIcons.keyRound,
                      iconBg: const Color(0xFFEEF2FF),
                      iconColor: const Color(0xFF4F46E5),
                      title: 'Đổi mật khẩu',
                      subtitle: 'Cập nhật mật khẩu bảo vệ tài khoản',
                      isDark: isDark,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      onTap: onChangePassword,
                    ),
                    _buildDivider(border),
                    _buildActionRow(
                      key: const ValueKey('profile_logout_row'),
                      icon: LucideIcons.logOut,
                      iconBg: const Color(0xFFFEF2F2),
                      iconColor: const Color(0xFFDC2626),
                      title: 'Đăng xuất',
                      subtitle: 'Thoát khỏi phiên đăng nhập hiện tại',
                      titleColor: const Color(0xFFDC2626),
                      isDark: isDark,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      onTap: onLogout,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickServiceCard({
    required Key key,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
    required VoidCallback onTap,
  }) {
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF162338) : iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDivider(Color border) {
    return Divider(height: 1, thickness: 1, color: border.withValues(alpha: 0.65));
  }

  Widget _buildActionRow({
    Key? key,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    String? subtitle,
    Color? titleColor,
    String? trailingBadge,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
    VoidCallback? onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF162338) : iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 18, color: iconColor),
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
                      color: titleColor ?? textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingBadge != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  trailingBadge,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: titleColor ?? textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
