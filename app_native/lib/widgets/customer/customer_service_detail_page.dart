import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../models/service_catalog_item.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../navigation/soft_navy_header_background.dart';
import 'customer_profile_view.dart';

class CustomerServiceDetailPage extends StatelessWidget {
  const CustomerServiceDetailPage({
    super.key,
    required this.service,
    required this.baseUrl,
    required this.onBookNow,
    required this.onContactConsult,
  });

  final ServiceCatalogItem service;
  final String baseUrl;
  final VoidCallback onBookNow;
  final VoidCallback onContactConsult;

  Future<void> _handleShare(BuildContext context) async {
    final buffer = StringBuffer()
      ..writeln('${service.title} - Inverter Like New');
    if (service.subtitle.isNotEmpty) {
      buffer.writeln(service.subtitle);
    }
    if (service.highlights.isNotEmpty) {
      for (final h in service.highlights) {
        buffer.writeln('• $h');
      }
    }
    buffer.writeln('Thời gian xử lý: ${service.processingTime}');

    await Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã sao chép thông tin dịch vụ "${service.title}".',
          style: AppTypography.primary(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF132668),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildHeroVisual(bool isDark) {
    final resolvedUrl = service.resolveImageUrl(baseUrl);

    Widget fallbackAsset() {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Image.asset(
          service.fallbackHeroAsset,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Icon(
            service.iconData,
            size: 72,
            color: isDark ? AppColors.brandCyan : const Color(0xFF1B70E8),
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey('service_detail_hero_card'),
      width: double.infinity,
      height: 224,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF13233E), Color(0xFF0E1B30)]
              : const [Color(0xFFEDF5FF), Color(0xFFDCEBFF)],
        ),
        border: Border.all(
          color: isDark ? AppColors.borderDark : const Color(0xFFE0ECFC),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF132668).withValues(
              alpha: isDark ? 0.25 : 0.055,
            ),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: resolvedUrl != null
            ? Image.network(
                resolvedUrl,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (_, _, _) => fallbackAsset(),
              )
            : fallbackAsset(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.backgroundDark : const Color(0xFFF6F9FE);
    final headingColor =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF132668);
    final subtitleColor =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF4E5E84);
    final itemTextColor =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF1E2D4D);
    final accentBlue = isDark ? AppColors.brandCyan : const Color(0xFF1B70E8);
    final timeCardBg =
        isDark ? AppColors.surfaceDark : const Color(0xFFEBF3FE);
    final timeCardBorder =
        isDark ? AppColors.borderDark : const Color(0xFFDDEAFD);

    return Scaffold(
      key: const ValueKey('customer_service_detail_page'),
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: SoftNavyHeaderBackground.overlayStyle(isDark),
        flexibleSpace: CustomerProfileView.buildHeaderBackground(isDark),
        leading: IconButton(
          key: const ValueKey('service_detail_back_btn'),
          icon: Icon(
            Icons.chevron_left_rounded,
            size: 30,
            color: headingColor,
          ),
          tooltip: 'Quay lại',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          'Chi tiết dịch vụ',
          style: AppTypography.primary(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: headingColor,
          ),
        ),
        actions: [
          IconButton(
            key: const ValueKey('service_detail_share_btn'),
            icon: Icon(
              LucideIcons.share2,
              size: 20,
              color: headingColor,
            ),
            tooltip: 'Chia sẻ dịch vụ',
            onPressed: () => _handleShare(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeroVisual(isDark),
              const SizedBox(height: 22),
              Text(
                service.title,
                key: const ValueKey('service_detail_title'),
                style: AppTypography.primary(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: headingColor,
                  letterSpacing: -0.35,
                  height: 1.25,
                ),
              ),
              if (service.subtitle.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  service.subtitle,
                  key: const ValueKey('service_detail_subtitle'),
                  style: AppTypography.primary(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: subtitleColor,
                    height: 1.45,
                  ),
                ),
              ],
              if (service.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  service.description,
                  key: const ValueKey('service_detail_description'),
                  style: AppTypography.primary(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w400,
                    color: subtitleColor,
                    height: 1.5,
                  ),
                ),
              ],
              if (service.highlights.isNotEmpty) ...[
                const SizedBox(height: 20),
                Column(
                  key: const ValueKey('service_detail_highlights'),
                  children: [
                    for (int i = 0; i < service.highlights.length; i++) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: accentBlue,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              service.highlights[i],
                              style: AppTypography.primary(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: itemTextColor,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (i != service.highlights.length - 1)
                        const SizedBox(height: 14),
                    ],
                  ],
                ),
              ],
              const SizedBox(height: 22),
              Container(
                key: const ValueKey('service_detail_processing_card'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: timeCardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: timeCardBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.clock,
                      size: 28,
                      color: accentBlue,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Thời gian xử lý',
                            style: AppTypography.primary(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: subtitleColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            service.processingTime,
                            key: const ValueKey('service_detail_processing_time'),
                            style: AppTypography.primary(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: headingColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  key: const ValueKey('service_detail_book_btn'),
                  onPressed: onBookNow,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1769E0),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    service.primaryCtaLabel,
                    style: AppTypography.primary(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  key: const ValueKey('service_detail_contact_btn'),
                  onPressed: onContactConsult,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accentBlue,
                    backgroundColor:
                        isDark ? AppColors.surfaceDark : Colors.white,
                    side: BorderSide(
                      color: isDark
                          ? AppColors.brandCyan
                          : const Color(0xFF428BF2),
                      width: 1.4,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    service.secondaryCtaLabel,
                    style: AppTypography.primary(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: accentBlue,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
