import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/app_routes.dart';
import '../../theme/app_colors.dart';
import '../repair_orders/order_manager_widgets.dart';
import 'app_back_button.dart';
import 'soft_navy_header_background.dart';

/// Shared brand lockup (app logo + two-line "Inverter Like New" wordmark)
/// synchronized with the Stitch "Inverter Service Order Manager UI" header.
class AppBrandHeaderLockup extends StatelessWidget {
  const AppBrandHeaderLockup({
    super.key,
    required this.isDark,
    this.logoKey,
    this.compact = false,
  });

  final bool isDark;
  final Key? logoKey;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final blueText = isDark
        ? const Color(0xFF93C5FD)
        : OrderManagerPalette.primaryDark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/images/app_logo.png',
          key: logoKey,
          height: compact ? 28 : 32,
          fit: BoxFit.contain,
          alignment: Alignment.centerLeft,
          errorBuilder: (_, _, _) => Container(
            width: compact ? 28 : 32,
            height: compact ? 28 : 32,
            decoration: BoxDecoration(
              color: isDark
                  ? OrderManagerPalette.primary.withValues(alpha: 0.24)
                  : OrderManagerPalette.primaryLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              LucideIcons.wrench,
              size: compact ? 16 : 18,
              color: blueText,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Inverter',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 13.5 : 14.5,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                  letterSpacing: -0.2,
                  color: blueText,
                ),
              ),
              Text(
                'Like New',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 13 : 14,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  letterSpacing: -0.2,
                  color: blueText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class DashboardMobileAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const DashboardMobileAppBar({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
    this.notificationBadge = '',
    this.onToggleNotifications,
    this.showNotification = false,
    this.onAdd,
    this.addTooltip = 'Tạo mới',
    this.onBack,
    this.showBack = false,
    this.isScrolledListenable,
  });

  final bool isDark;
  final String notificationBadge;
  final VoidCallback onToggleTheme;
  final VoidCallback? onToggleNotifications;
  final bool showNotification;
  final VoidCallback? onAdd;
  final String addTooltip;
  final VoidCallback? onBack;
  final bool showBack;
  final ValueListenable<bool>? isScrolledListenable;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);
    final foreground = SoftNavyHeaderBackground.foregroundColor(isDark);
    final circleBg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.85);
    final circleBorder = isDark
        ? AppColors.borderDark
        : AppColors.headerBorderLight;

    return buildSoftNavyAppBar(
      isDark: isDark,
      toolbarHeight: 60,
      centerTitle: false,
      titleSpacing: showBack ? 4 : 16,
      leadingWidth: showBack ? 52 : null,
      automaticallyImplyLeading: false,
      showBottomBorder: false,
      isScrolledListenable: isScrolledListenable,
      leading: showBack
          ? Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Center(
                child: AppBackButton(
                  isDark: isDark,
                  size: 36,
                  iconSize: 18,
                  tooltip: 'Quay lại Trang chủ',
                  backgroundColor: circleBg,
                  borderColor: circleBorder,
                  iconColor: foreground,
                  onPressed:
                      onBack ??
                      () {
                        if (canPop) {
                          Navigator.of(context).maybePop();
                        } else {
                          Navigator.of(context).pushNamedAndRemoveUntil(
                            AppRoutes.home,
                            (route) => false,
                          );
                        }
                      },
                ),
              ),
            )
          : null,
      title: AppBrandHeaderLockup(
        key: const ValueKey('header-brand-lockup'),
        isDark: isDark,
        compact: showBack,
      ),
      actions: [
        Center(
          child: _HeaderCircleIconButton(
            key: const ValueKey('header-theme-button'),
            tooltip: 'Giao diện',
            icon: isDark ? LucideIcons.sun : LucideIcons.moon,
            iconSize: 18,
            size: 36,
            backgroundColor: circleBg,
            borderColor: circleBorder,
            iconColor: foreground,
            onPressed: onToggleTheme,
          ),
        ),
        const SizedBox(width: 14),
      ],
    );
  }
}

class _HeaderCircleIconButton extends StatelessWidget {
  const _HeaderCircleIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.iconSize,
    required this.size,
    required this.backgroundColor,
    required this.borderColor,
    required this.iconColor,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final double iconSize;
  final double size;
  final Color backgroundColor;
  final Color borderColor;
  final Color iconColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: Icon(icon, size: iconSize, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}
