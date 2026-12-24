import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app/theme_provider.dart';
import '../../screens/privacy_policy_page.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/update_provider.dart';

/// Trang Cá nhân / Tài khoản khách hàng thiết kế lại theo giao diện mới:
/// - Header cong mềm màu xanh băng nhạt, icon Cài đặt góc trên phải, avatar tròn
///   ở giữa, nhãn "Khách hàng", tên khách hàng và mã khách hàng.
/// - 6 thẻ menu nổi bo tròn màu trắng: Thông tin cá nhân, Địa chỉ lắp đặt,
///   Lịch sử dịch vụ, Hỗ trợ & khiếu nại, Chính sách & Điều khoản, Liên hệ.
/// - Nút pill viền xanh "Đăng xuất" ở cuối trang (hoặc Đăng nhập/Đăng ký cho khách).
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
    this.hasPassword = true,
    this.googleLinked = false,
    this.googleEmail,
    this.onLinkGoogle,
    this.onLinkExistingProfile,
    this.onDeleteAccount,
    this.onOpenContact,
    this.isGuest = false,
    this.onLogin,
    this.onRegister,
    this.onRequireLogin,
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
  final bool hasPassword;
  final bool googleLinked;
  final String? googleEmail;
  final VoidCallback? onLinkGoogle;
  final VoidCallback? onLinkExistingProfile;
  final VoidCallback? onDeleteAccount;
  final VoidCallback? onOpenContact;
  final bool isGuest;
  final VoidCallback? onLogin;
  final VoidCallback? onRegister;
  final bool Function(String featureName)? onRequireLogin;
  final GlobalKey? settingsSectionKey;

  static const Color _navyHeading = Color(0xFF132668);
  static const Color _navyMenuText = Color(0xFF1A2B52);
  static const Color _navyMenuIcon = Color(0xFF283C6E);
  static const Color _mutedCode = Color(0xFF6B7C9D);
  static const Color _accentBlue = Color(0xFF1769E0);
  static const Color _outlineBlue = Color(0xFF428BF2);
  static const Color _pageBgLight = Color(0xFFF6F9FE);

  /// Gradient nền chuẩn của header Trang cá nhân, dùng đồng bộ cho các header
  /// trong Cổng khách hàng (Trang chủ, Đơn hàng, Dịch vụ, Chi tiết dịch vụ...).
  static LinearGradient headerGradient(bool isDark) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [
                Color(0xFF162640),
                Color(0xFF122038),
                Color(0xFF0E1A2E),
              ]
            : const [
                Color(0xFFF1F6FE),
                Color(0xFFE6F0FE),
                Color(0xFFDCEBFE),
              ],
      );

  static Color headerBorderColor(bool isDark) =>
      isDark ? AppColors.headerBorderDark : const Color(0xFFD6E6FD);

  static Color pageBackground(bool isDark) =>
      isDark ? AppColors.backgroundDark : _pageBgLight;

  static Widget buildHeaderBackground(bool isDark) => ClipRect(
        key: const ValueKey('customer_profile_style_header_bg'),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: headerGradient(isDark),
                border: Border(
                  bottom: BorderSide(
                    color: headerBorderColor(isDark),
                    width: 1,
                  ),
                ),
              ),
            ),
            // Họa tiết tròn sáng bên trái — đồng bộ với nền Trang cá nhân
            Positioned(
              left: -46,
              top: -24,
              child: IgnorePointer(
                child: Container(
                  key: const ValueKey('customer_header_orb_left'),
                  width: 156,
                  height: 156,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (isDark ? AppColors.brandCyan : Colors.white)
                        .withValues(alpha: isDark ? 0.06 : 0.36),
                  ),
                ),
              ),
            ),
            // Họa tiết tròn xanh nhạt bên phải — đồng bộ với nền Trang cá nhân
            Positioned(
              right: -38,
              bottom: -52,
              child: IgnorePointer(
                child: Container(
                  key: const ValueKey('customer_header_orb_right'),
                  width: 152,
                  height: 152,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (isDark
                            ? AppColors.brandBlue
                            : const Color(0xFFBFDBFE))
                        .withValues(alpha: isDark ? 0.10 : 0.30),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  static Widget buildHeaderAmbientTransition(
    bool isDark, {
    double height = 40,
  }) {
    final edgeColor =
        isDark ? const Color(0xFF0E1A2E) : const Color(0xFFDCEBFE);
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  edgeColor.withValues(alpha: isDark ? 0.36 : 0.42),
                  edgeColor.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static AppBar buildPortalAppBar({
    Key? key,
    required bool isDark,
    required Widget title,
    Widget? leading,
    List<Widget>? actions,
    bool centerTitle = true,
    bool automaticallyImplyLeading = true,
    double? titleSpacing,
  }) {
    final foreground = isDark ? AppColors.textPrimaryDark : _navyHeading;
    return AppBar(
      key: key,
      automaticallyImplyLeading: automaticallyImplyLeading,
      centerTitle: centerTitle,
      titleSpacing: titleSpacing,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: foreground,
      iconTheme: IconThemeData(color: foreground),
      actionsIconTheme: IconThemeData(color: foreground),
      systemOverlayStyle: isDark
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
            ),
      flexibleSpace: buildHeaderBackground(isDark),
      leading: leading,
      title: title,
      actions: actions,
    );
  }

  ThemeProvider? _maybeReadThemeProvider(BuildContext context) {
    try {
      return Provider.of<ThemeProvider>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  UpdateProvider? _maybeReadUpdateProvider(BuildContext context) {
    try {
      return Provider.of<UpdateProvider>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  /// Mở bottom sheet Cài đặt ứng dụng (giao diện, thông báo, đổi mật khẩu, cập nhật).
  void showSettingsSheet(BuildContext context) {
    final updateProvider = _maybeReadUpdateProvider(context);
    final currentVersion = updateProvider?.currentVersion ?? '1.0.0';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _ProfileSettingsBottomSheet(
          isGuest: isGuest,
          hasPassword: hasPassword,
          googleLinked: googleLinked,
          googleEmail: googleEmail,
          unreadNotificationsCount: unreadNotificationsCount,
          currentVersion: currentVersion,
          themeProvider: _maybeReadThemeProvider(context),
          updateProvider: updateProvider,
          onOpenNotifications: () {
            Navigator.of(sheetContext).pop();
            onOpenNotifications();
          },
          onChangePassword: () {
            Navigator.of(sheetContext).pop();
            onChangePassword();
          },
          onLinkGoogle: onLinkGoogle == null
              ? null
              : () {
                  Navigator.of(sheetContext).pop();
                  onLinkGoogle!();
                },
          onLinkExistingProfile: onLinkExistingProfile == null
              ? null
              : () {
                  Navigator.of(sheetContext).pop();
                  onLinkExistingProfile!();
                },
          onDeleteAccount: onDeleteAccount == null
              ? null
              : () {
                  Navigator.of(sheetContext).pop();
                  onDeleteAccount!();
                },
        );
      },
    );
  }

  void _showInstallationAddressSheet(BuildContext context) {
    if (isGuest) {
      if (onRequireLogin != null) {
        onRequireLogin!('xem và cập nhật địa chỉ lắp đặt');
      } else {
        onLogin?.call();
      }
      return;
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final textPrimary = isDark ? AppColors.textPrimaryDark : _navyMenuText;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final hasAddress = companyAddress.trim().isNotEmpty;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            key: const ValueKey('profile_address_sheet'),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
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
                      color: isDark
                          ? AppColors.borderDark
                          : const Color(0xFFD6E0EE),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF162338)
                            : const Color(0xFFEAF2FE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        LucideIcons.mapPin,
                        color: _accentBlue,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Địa chỉ lắp đặt',
                        style: AppTypography.primary(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.backgroundDark
                        : const Color(0xFFF6F9FE),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? AppColors.borderDark
                          : const Color(0xFFE4ECF7),
                    ),
                  ),
                  child: Text(
                    hasAddress
                        ? companyAddress.trim()
                        : 'Bạn chưa cập nhật địa chỉ lắp đặt thiết bị.',
                    style: AppTypography.primary(
                      fontSize: 14,
                      fontWeight:
                          hasAddress ? FontWeight.w500 : FontWeight.w400,
                      color: hasAddress ? textPrimary : textSecondary,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      onEditProfile();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accentBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(LucideIcons.pencil, size: 16),
                    label: Text(
                      hasAddress ? 'Chỉnh sửa địa chỉ' : 'Cập nhật địa chỉ',
                      style: AppTypography.primary(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : _pageBgLight;
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final cardBorder = isDark ? AppColors.borderDark : const Color(0xFFEEF3FA);
    final textPrimary = isDark ? AppColors.textPrimaryDark : _navyMenuText;
    final iconColor = isDark ? AppColors.brandCyan : _navyMenuIcon;
    final chevronColor =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF7B8BA6);

    final displayName = companyName.trim().isNotEmpty
        ? companyName.trim()
        : (contactName.trim().isNotEmpty ? contactName.trim() : 'Quý khách');
    final codeDisplay = customerCode.trim().isNotEmpty
        ? customerCode.trim()
        : (username.trim().isNotEmpty ? username.trim() : 'Chưa cập nhật');

    return ColoredBox(
      color: pageBg,
      child: RefreshIndicator(
        onRefresh: onRefresh,
        color: _accentBlue,
        child: ListView(
          key: const ValueKey('customer_profile_page'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // 1. Header cong mềm xanh băng + nút Cài đặt + Avatar + Danh tính
            _buildCurvedHeader(
              context: context,
              isDark: isDark,
              displayName: displayName,
              codeDisplay: codeDisplay,
            ),

            // 1.5 Gợi ý bổ sung SĐT / liên kết hồ sơ cũ cho khách mới đăng nhập Google
            if (!isGuest && formattedPhone.trim().isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF152540)
                        : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF284570)
                          : const Color(0xFFBFDBFE),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            LucideIcons.info,
                            size: 16,
                            color: Color(0xFF1D4ED8),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Hoàn thiện hồ sơ khách hàng',
                              style: AppTypography.primary(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E3A8A),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Bổ sung số điện thoại để gửi yêu cầu sửa chữa thuận tiện hơn, hoặc liên kết với hồ sơ cũ nếu bạn từng gửi thiết bị tại xưởng.',
                        style: AppTypography.primary(
                          fontSize: 12.2,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : const Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: onEditProfile,
                            icon: const Icon(LucideIcons.phone, size: 14),
                            label: const Text('Bổ sung SĐT'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1769E0),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (onLinkExistingProfile != null)
                            OutlinedButton.icon(
                              onPressed: onLinkExistingProfile,
                              icon: const Icon(LucideIcons.link2, size: 14),
                              label: const Text('Liên kết hồ sơ cũ'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF1769E0),
                                side: const BorderSide(
                                  color: Color(0xFF93C5FD),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

            // 2. Danh sách 6 mục menu dạng thẻ trắng bo tròn nổi
            Padding(
              key: settingsSectionKey,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Column(
                children: [
                  _buildMenuCard(
                    key: const ValueKey('profile_edit_button'),
                    icon: LucideIcons.userRound,
                    label: 'Thông tin cá nhân',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: textPrimary,
                    iconColor: iconColor,
                    chevronColor: chevronColor,
                    isDark: isDark,
                    onTap: () {
                      if (isGuest && onRequireLogin != null) {
                        onRequireLogin!('xem và chỉnh sửa thông tin cá nhân');
                        return;
                      }
                      onEditProfile();
                    },
                  ),
                  _buildMenuCard(
                    key: const ValueKey('profile_address_row'),
                    icon: LucideIcons.mapPin,
                    label: 'Địa chỉ lắp đặt',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: textPrimary,
                    iconColor: iconColor,
                    chevronColor: chevronColor,
                    isDark: isDark,
                    onTap: () => _showInstallationAddressSheet(context),
                  ),
                  _buildMenuCard(
                    key: const ValueKey('profile_warranty_card'),
                    icon: LucideIcons.history,
                    label: 'Lịch sử dịch vụ',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: textPrimary,
                    iconColor: iconColor,
                    chevronColor: chevronColor,
                    isDark: isDark,
                    onTap: onOpenWarranty,
                  ),
                  _buildMenuCard(
                    key: const ValueKey('profile_support_card'),
                    icon: LucideIcons.bell,
                    label: 'Hỗ trợ & khiếu nại',
                    badge: (!isGuest && unreadNotificationsCount > 0)
                        ? (unreadNotificationsCount > 9
                              ? '9+'
                              : '$unreadNotificationsCount')
                        : null,
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: textPrimary,
                    iconColor: iconColor,
                    chevronColor: chevronColor,
                    isDark: isDark,
                    onTap: onOpenSupport,
                  ),
                  _buildMenuCard(
                    key: const ValueKey('profile_privacy_policy_row'),
                    icon: LucideIcons.fileText,
                    label: 'Chính sách & Điều khoản',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: textPrimary,
                    iconColor: iconColor,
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
                    key: const ValueKey('profile_contact_row'),
                    icon: LucideIcons.contact,
                    label: 'Liên hệ',
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textColor: textPrimary,
                    iconColor: iconColor,
                    chevronColor: chevronColor,
                    isDark: isDark,
                    marginBottom: 0,
                    onTap: onOpenContact ?? onCallHotline,
                  ),

                  // 3. Nút Đăng xuất dạng pill viền xanh (hoặc khoảng đệm cho khách)
                  if (!isGuest) ...[
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton(
                        key: const ValueKey('profile_logout_row'),
                        onPressed: onLogout,
                        style: OutlinedButton.styleFrom(
                          backgroundColor:
                              isDark ? Colors.transparent : Colors.white,
                          foregroundColor:
                              isDark ? AppColors.brandCyan : _accentBlue,
                          side: BorderSide(
                            color: isDark ? AppColors.brandCyan : _outlineBlue,
                            width: 1.4,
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurvedHeader({
    required BuildContext context,
    required bool isDark,
    required String displayName,
    required String codeDisplay,
  }) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final headingColor = isDark ? AppColors.textPrimaryDark : _navyHeading;
    final subColor = isDark ? AppColors.textSecondaryDark : _mutedCode;
    final gearColor = isDark ? AppColors.brandCyan : _accentBlue;
    final avatarBg = isDark ? const Color(0xFF1C3357) : const Color(0xFFC5DDFD);
    final avatarIconColor =
        isDark ? AppColors.brandCyan : const Color(0xFF2374EA);

    return ClipPath(
      clipper: _CurvedProfileHeaderClipper(),
      child: Container(
        key: isGuest ? const ValueKey('profile_guest_hero_card') : null,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: headerGradient(isDark),
        ),
        child: Stack(
          children: [
            // Dải sáng cong nhẹ trang trí nền header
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
                    color: (isDark ? AppColors.brandBlue : const Color(0xFFBFDBFE))
                        .withValues(alpha: isDark ? 0.08 : 0.25),
                  ),
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.fromLTRB(20, topPadding + 10, 20, 34),
              child: Column(
                children: [
                  // Hàng trên cùng: Icon cài đặt góc trên phải
                  Align(
                    alignment: Alignment.centerRight,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const ValueKey('profile_settings_button'),
                        onTap: () => showSettingsSheet(context),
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
                  ),

                  // Avatar tròn ở trung tâm
                  GestureDetector(
                    onTap: isUploadingAvatar
                        ? null
                        : () {
                            if (isGuest) {
                              onRequireLogin?.call('cập nhật ảnh đại diện');
                              return;
                            }
                            onChangeAvatar();
                          },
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
                            child: isUploadingAvatar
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
                                : (!isGuest &&
                                          resolvedAvatarUrl != null &&
                                          resolvedAvatarUrl!.isNotEmpty
                                      ? Image.network(
                                          resolvedAvatarUrl!,
                                          width: 88,
                                          height: 88,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) =>
                                              _buildDefaultAvatarGlyph(
                                                avatarIconColor,
                                              ),
                                        )
                                      : _buildDefaultAvatarGlyph(
                                          avatarIconColor,
                                        )),
                          ),
                        ),
                        if (!isGuest)
                          Positioned(
                            right: 0,
                            bottom: 0,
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
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Nhãn vai trò & Tên khách hàng
                  Text(
                    'Khách hàng',
                    textAlign: TextAlign.center,
                    style: AppTypography.primary(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: headingColor,
                      height: 1.25,
                    ),
                  ),

                  if (isGuest) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Đăng nhập để theo dõi sửa chữa & bảo hành',
                      textAlign: TextAlign.center,
                      style: AppTypography.primary(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: subColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              key: const ValueKey('profile_login_button'),
                              onPressed: onLogin,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _accentBlue,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                'Đăng nhập',
                                style: AppTypography.primary(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              key: const ValueKey('profile_register_button'),
                              onPressed: onRegister,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: isDark
                                    ? Colors.transparent
                                    : Colors.white.withValues(alpha: 0.85),
                                foregroundColor:
                                    isDark ? AppColors.brandCyan : _accentBlue,
                                side: BorderSide(
                                  color: isDark
                                      ? AppColors.brandCyan
                                      : _outlineBlue,
                                  width: 1.3,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                'Đăng ký',
                                style: AppTypography.primary(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.brandCyan
                                      : _accentBlue,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 2),
                    Text(
                      displayName,
                      key: const ValueKey('profile_customer_name'),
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
                      key: const ValueKey('profile_copy_customer_code'),
                      onTap: onCopyCustomerCode,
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultAvatarGlyph(Color color) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: 15,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Positioned(
          bottom: -14,
          child: Container(
            width: 58,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(30),
              ),
            ),
          ),
        ),
      ],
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
    String? badge,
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
                if (badge != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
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
}

class _CurvedProfileHeaderClipper extends CustomClipper<Path> {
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

class _ProfileSettingsBottomSheet extends StatelessWidget {
  const _ProfileSettingsBottomSheet({
    required this.isGuest,
    required this.hasPassword,
    required this.googleLinked,
    required this.googleEmail,
    required this.unreadNotificationsCount,
    required this.currentVersion,
    required this.themeProvider,
    required this.updateProvider,
    required this.onOpenNotifications,
    required this.onChangePassword,
    this.onLinkGoogle,
    this.onLinkExistingProfile,
    this.onDeleteAccount,
  });

  final bool isGuest;
  final bool hasPassword;
  final bool googleLinked;
  final String? googleEmail;
  final int unreadNotificationsCount;
  final String currentVersion;
  final ThemeProvider? themeProvider;
  final UpdateProvider? updateProvider;
  final VoidCallback onOpenNotifications;
  final VoidCallback onChangePassword;
  final VoidCallback? onLinkGoogle;
  final VoidCallback? onLinkExistingProfile;
  final VoidCallback? onDeleteAccount;

  @override
  Widget build(BuildContext context) {
    final activeThemeProvider = themeProvider;

    Widget buildSheetBody(BuildContext ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surface = isDark ? AppColors.surfaceDark : Colors.white;
      final border = isDark ? AppColors.borderDark : const Color(0xFFE4ECF7);
      final textPrimary = isDark
          ? AppColors.textPrimaryDark
          : CustomerProfileView._navyMenuText;
      final textSecondary =
          isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
      final activeMode = activeThemeProvider?.themeMode ?? ThemeMode.system;
      final modeSubtitle = switch (activeMode) {
        ThemeMode.system => isDark
            ? 'Theo cài đặt máy (hiện tại: Nền tối)'
            : 'Theo cài đặt máy (hiện tại: Nền sáng)',
        ThemeMode.dark => 'Luôn dùng chế độ nền tối',
        ThemeMode.light => 'Luôn dùng chế độ nền sáng',
      };
      final segmentBg =
          isDark ? AppColors.backgroundDark : const Color(0xFFF1F5F9);
      const selectedBg = Color(0xFF1769E0);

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
            onTap: activeThemeProvider == null
                ? null
                : () => activeThemeProvider.setThemeMode(mode),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              decoration: BoxDecoration(
                color: selected ? selectedBg : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 14,
                    color: selected ? Colors.white : textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      style: AppTypography.primary(
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                        color: selected ? Colors.white : textSecondary,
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

      return SafeArea(
        child: Container(
          key: const ValueKey('profile_settings_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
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
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Cài đặt ứng dụng',
                style: AppTypography.primary(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 14),

              // Chọn giao diện Sáng / Tối / Hệ thống
              Text(
                'Giao diện ứng dụng',
                style: AppTypography.primary(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                modeSubtitle,
                style: AppTypography.primary(
                  fontSize: 12,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                key: const ValueKey('customer_theme_mode_selector'),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: segmentBg,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    buildModeOption(
                      key: const ValueKey('customer_theme_mode_system'),
                      mode: ThemeMode.system,
                      icon: LucideIcons.smartphone,
                      label: 'Hệ thống',
                    ),
                    const SizedBox(width: 4),
                    buildModeOption(
                      key: const ValueKey('customer_theme_mode_light'),
                      mode: ThemeMode.light,
                      icon: LucideIcons.sun,
                      label: 'Sáng',
                    ),
                    const SizedBox(width: 4),
                    buildModeOption(
                      key: const ValueKey('customer_theme_mode_dark'),
                      mode: ThemeMode.dark,
                      icon: LucideIcons.moon,
                      label: 'Tối',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: border),

              if (!isGuest) ...[
                _buildSheetRow(
                  icon: LucideIcons.bell,
                  iconColor: const Color(0xFF1769E0),
                  title: 'Thông báo đơn hàng',
                  subtitle: unreadNotificationsCount > 0
                      ? '$unreadNotificationsCount thông báo chưa đọc'
                      : 'Xem tất cả thông báo cập nhật',
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: onOpenNotifications,
                ),
                Divider(height: 1, color: border),
                _buildSheetRow(
                  key: const ValueKey('profile_change_password_row'),
                  icon: LucideIcons.keyRound,
                  iconColor: const Color(0xFF4F46E5),
                  title: hasPassword ? 'Đổi mật khẩu' : 'Thiết lập mật khẩu',
                  subtitle: hasPassword
                      ? 'Cập nhật mật khẩu bảo vệ tài khoản'
                      : 'Tạo mật khẩu để đăng nhập thêm bằng tên đăng nhập',
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: onChangePassword,
                ),
                Divider(height: 1, color: border),
                if (onLinkGoogle != null) ...[
                  _buildSheetRow(
                    key: const ValueKey('profile_link_google_row'),
                    icon: LucideIcons.mail,
                    iconColor: googleLinked
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFEA4335),
                    title: googleLinked
                        ? 'Đã liên kết Google'
                        : 'Liên kết tài khoản Google',
                    subtitle: googleLinked
                        ? (googleEmail != null && googleEmail!.isNotEmpty
                            ? googleEmail!
                            : 'Đăng nhập nhanh bằng Google đã bật')
                        : 'Gắn Google để đăng nhập 1 chạm',
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    onTap: googleLinked ? () {} : onLinkGoogle!,
                  ),
                  Divider(height: 1, color: border),
                ],
                if (onLinkExistingProfile != null) ...[
                  _buildSheetRow(
                    key: const ValueKey('profile_link_existing_row'),
                    icon: LucideIcons.link2,
                    iconColor: const Color(0xFF0EA5E9),
                    title: 'Liên kết hồ sơ khách hàng cũ',
                    subtitle: 'Đồng bộ đơn cũ bằng SĐT & mã đơn sửa chữa',
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    onTap: onLinkExistingProfile!,
                  ),
                  Divider(height: 1, color: border),
                ],
                if (onDeleteAccount != null) ...[
                  _buildSheetRow(
                    key: const ValueKey('profile_delete_account_row'),
                    icon: LucideIcons.trash2,
                    iconColor: const Color(0xFFDC2626),
                    title: 'Xóa tài khoản',
                    subtitle: 'Vô hiệu hóa và xóa dữ liệu tài khoản của bạn',
                    textPrimary: const Color(0xFFDC2626),
                    textSecondary: textSecondary,
                    onTap: onDeleteAccount!,
                  ),
                  Divider(height: 1, color: border),
                ],
              ],
              _buildSheetRow(
                icon: LucideIcons.refreshCw,
                iconColor: const Color(0xFF16A34A),
                title: 'Kiểm tra cập nhật',
                subtitle: 'Phiên bản hiện tại: v$currentVersion',
                textPrimary: textPrimary,
                textSecondary: textSecondary,
                onTap: () {
                  Navigator.of(ctx).pop();
                  if (updateProvider != null) {
                    updateProvider!.checkForUpdate(context, manual: true);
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
            ],
          ),
        ),
      );
    }

    if (activeThemeProvider == null) {
      return buildSheetBody(context);
    }
    return ListenableBuilder(
      listenable: activeThemeProvider,
      builder: (ctx, _) => buildSheetBody(ctx),
    );
  }

  Widget _buildSheetRow({
    Key? key,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Color textPrimary,
    required Color textSecondary,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.primary(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTypography.primary(
                      fontSize: 12,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.chevronRight, size: 17, color: textSecondary),
          ],
        ),
      ),
    );
  }
}
