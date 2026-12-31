import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/chat_message.dart';
import '../../models/support_chat_faq.dart';
import '../../theme/app_colors.dart';
import '../../utils/auth_provider.dart';
import '../../utils/notification_provider.dart';
import 'customer_support_chat_page.dart';

/// Màn hình Hub "Chat hỗ trợ" bám sát thiết kế mẫu:
/// - Tiêu đề "Chat hỗ trợ" + phụ đề kết nối đội ngũ CSKH
/// - Hero Banner xanh pastel với hình nhân viên CSKH + nút "Chat ngay ->"
/// - Thẻ "Tạo cuộc trò chuyện mới" chọn nhanh chủ đề / đơn hàng
/// - Danh sách "Lịch sử trò chuyện" (Hỗ trợ viên + các luồng theo đơn hàng gần nhất)
class CustomerSupportChatHubPage extends StatefulWidget {
  const CustomerSupportChatHubPage({
    super.key,
    required this.hotlineNumber,
    required this.hotlineLabel,
    required this.onCallHotline,
    this.imagePicker,
    this.initialOrders = const [],
    this.initialUnreadCount = 0,
  });

  final String hotlineNumber;
  final String hotlineLabel;
  final VoidCallback onCallHotline;
  final ImagePicker? imagePicker;
  final List<Map<String, dynamic>> initialOrders;
  final int initialUnreadCount;

  @override
  State<CustomerSupportChatHubPage> createState() =>
      _CustomerSupportChatHubPageState();
}

class _CustomerSupportChatHubPageState
    extends State<CustomerSupportChatHubPage> {
  String? _conversationId;
  ChatMessage? _lastMessage;
  late int _unreadCount = widget.initialUnreadCount;
  late List<Map<String, dynamic>> _rawOrders = List<Map<String, dynamic>>.from(
    widget.initialOrders,
  );
  List<SupportChatFaqItem> _faqs = List<SupportChatFaqItem>.from(
    SupportChatFaqItem.defaults,
  );
  bool _isLoading = true;
  StreamSubscription<Map<String, dynamic>>? _messageSub;

  @override
  void initState() {
    super.initState();
    _bindRealtime();
    unawaited(_loadHubData());
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    super.dispose();
  }

  NotificationProvider? _maybeReadNotificationProvider() {
    try {
      return context.read<NotificationProvider>();
    } catch (_) {
      return null;
    }
  }

  void _bindRealtime() {
    final notifications = _maybeReadNotificationProvider();
    if (notifications == null) return;
    _messageSub = notifications.messageStream.listen((payload) {
      if (!mounted) return;
      try {
        final incoming = ChatMessage.fromJson(payload);
        if (_conversationId != null &&
            incoming.conversationId != _conversationId) {
          return;
        }
        final currentUserId = context.read<AuthProvider>().currentUser?.id ?? '';
        setState(() {
          _conversationId ??= incoming.conversationId;
          _lastMessage = incoming;
          if (incoming.sender.userId != currentUserId) {
            _unreadCount += 1;
          }
        });
      } catch (_) {}
    });
  }

  Future<void> _loadHubData() async {
    if (!mounted) return;
    final api = context.read<AuthProvider>().api;

    try {
      final results = await Future.wait<dynamic>([
        api.get('/api/v1/customer/support-chat').catchError((_) => null),
        api
            .get('/api/v1/customer/support-chat/messages?page=0&size=10')
            .catchError((_) => null),
        api
            .get('/api/v1/customer/support-chat/unread-count')
            .catchError((_) => null),
        api.get('/api/v1/portal/support-chat/faqs').catchError((_) => null),
        if (_rawOrders.isEmpty)
          api.get('/api/v1/customer/orders').catchError((_) => null),
      ]);

      if (!mounted) return;

      final convData = _unwrapMap(results[0]);
      final msgData = _unwrapMap(results[1]);
      final unreadData = results[2];
      final fetchedFaqs = SupportChatFaqItem.parseList(results[3]);

      String? convId = convData?['id']?.toString();
      ChatMessage? latest;

      final rawMsgList = msgData?['content'] ?? results[1];
      if (rawMsgList is List && rawMsgList.isNotEmpty) {
        final parsed = rawMsgList
            .whereType<Map<String, dynamic>>()
            .map(ChatMessage.fromJson)
            .toList()
          ..sort((a, b) => b.sentAt.compareTo(a.sentAt));
        if (parsed.isNotEmpty) {
          latest = parsed.first;
          convId ??= latest.conversationId;
        }
      } else if (convData?['lastMessage'] is Map<String, dynamic>) {
        latest = ChatMessage.fromJson(
          convData!['lastMessage'] as Map<String, dynamic>,
        );
      }

      int resolvedUnread = _unreadCount;
      if (unreadData is num) {
        resolvedUnread = unreadData.toInt();
      } else if (unreadData is Map<String, dynamic>) {
        final val =
            unreadData['unreadCount'] ??
            unreadData['count'] ??
            (unreadData['data'] is Map
                ? (unreadData['data'] as Map)['unreadCount']
                : unreadData['data']);
        if (val is num) {
          resolvedUnread = val.toInt();
        }
      } else if (convData?['unreadCount'] is num) {
        resolvedUnread = (convData!['unreadCount'] as num).toInt();
      }

      if (results.length > 4 && results[4] != null) {
        final orderPayload = _unwrapMap(results[4]);
        final rawList = orderPayload?['content'] ?? results[4];
        if (rawList is List) {
          _rawOrders = rawList.whereType<Map<String, dynamic>>().toList();
        }
      }

      setState(() {
        if (convId != null && convId.isNotEmpty) {
          _conversationId = convId;
        }
        if (latest != null) {
          _lastMessage = latest;
        }
        if (fetchedFaqs.isNotEmpty) {
          _faqs = fetchedFaqs;
        }
        _unreadCount = resolvedUnread;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Map<String, dynamic>? _unwrapMap(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    if (raw['data'] is Map<String, dynamic>) {
      return raw['data'] as Map<String, dynamic>;
    }
    return raw;
  }

  Future<void> _openChatRoom({
    String? initialMessage,
    SupportChatFaqItem? initialFaq,
    String? orderCode,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CustomerSupportChatPage(
          hotlineNumber: widget.hotlineNumber,
          hotlineLabel: widget.hotlineLabel,
          onCallHotline: widget.onCallHotline,
          imagePicker: widget.imagePicker,
          initialMessage: initialMessage,
          initialFaq: initialFaq,
          initialFaqs: _faqs,
          initialOrders: _rawOrders,
          initialSelectedOrderCode: orderCode,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _unreadCount = 0);
    unawaited(_loadHubData());
  }

  void _showNewConversationSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final titleColor =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF0D2149);
    final subtitleColor =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF64748B);
    final accent = isDark ? AppColors.brandCyan : const Color(0xFF1463E0);
    final borderColor =
        isDark ? AppColors.borderDark : const Color(0xFFE2EAF4);

    final parsedOrders = _rawOrders
        .map(SupportChatOrderContext.fromMap)
        .where((o) => o.orderCode.isNotEmpty)
        .take(3)
        .toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Chọn chủ đề hỗ trợ',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Chọn nhanh nhu cầu để kết nối ngay với nhân viên CSKH & kỹ thuật.',
                  style: TextStyle(fontSize: 13, color: subtitleColor),
                ),
                const SizedBox(height: 14),
                for (final faq in _faqs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: isDark
                          ? AppColors.backgroundDark
                          : const Color(0xFFF6F9FE),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: borderColor),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        dense: true,
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            faq.categoryIcon,
                            color: accent,
                            size: 19,
                          ),
                        ),
                        title: Text(
                          faq.question,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: titleColor,
                          ),
                        ),
                        subtitle: Text(
                          faq.answerPreview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: subtitleColor,
                          ),
                        ),
                        trailing: Icon(
                          LucideIcons.chevronRight,
                          size: 18,
                          color: subtitleColor,
                        ),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          unawaited(_openChatRoom(initialFaq: faq));
                        },
                      ),
                    ),
                  ),
                if (parsedOrders.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Hỏi theo đơn hàng gần đây',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final order in parsedOrders)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: isDark
                            ? AppColors.backgroundDark
                            : const Color(0xFFF6F9FE),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: borderColor),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          dense: true,
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              LucideIcons.package,
                              color: accent,
                              size: 19,
                            ),
                          ),
                          title: Text(
                            '#${order.orderCode}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                          subtitle: Text(
                            '${order.title} • ${order.statusLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: subtitleColor,
                            ),
                          ),
                          trailing: Icon(
                            LucideIcons.chevronRight,
                            size: 18,
                            color: subtitleColor,
                          ),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            unawaited(_openChatRoom(orderCode: order.orderCode));
                          },
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      unawaited(_openChatRoom());
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1463E0),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(LucideIcons.messageSquare, size: 18),
                    label: const Text(
                      'Mở khung chat tự do',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatSmartTimestamp(DateTime? dt) {
    if (dt == null) return 'Hôm nay';
    final local = dt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return DateFormat('HH:mm').format(local);
    if (diff == 1) return 'Hôm qua';
    return DateFormat('dd/MM').format(local);
  }

  String _formatOrderDate(Map<String, dynamic> raw) {
    final source =
        raw['updatedAt'] ??
        raw['receivedDate'] ??
        raw['receivedAt'] ??
        raw['expectedDeliveryDate'];
    if (source == null) return '';
    final dt = DateTime.tryParse(source.toString());
    if (dt == null) return '';
    return _formatSmartTimestamp(dt);
  }

  String _messagePreview(ChatMessage? msg) {
    if (msg == null) {
      return 'Dạ, đội ngũ CSKH Inverter Like New luôn sẵn sàng hỗ trợ bạn!';
    }
    final type = msg.messageType.toUpperCase();
    final trimmed = msg.content.trim();
    if (type == 'IMAGE') {
      return trimmed.isNotEmpty ? '[Hình ảnh] $trimmed' : '[Hình ảnh]';
    }
    if (type == 'FILE') {
      return trimmed.isNotEmpty ? '[Tệp đính kèm] $trimmed' : '[Tệp đính kèm]';
    }
    return trimmed.isNotEmpty
        ? trimmed
        : 'Dạ, em đã ghi nhận yêu cầu của anh/chị...';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.backgroundDark : Colors.white;
    final navyTitle =
        isDark ? AppColors.textPrimaryDark : const Color(0xFF0D2149);
    final subtitleColor =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF475569);
    final mutedText =
        isDark ? AppColors.textSecondaryDark : const Color(0xFF64748B);
    final cardBg = isDark ? AppColors.surfaceDark : Colors.white;
    final borderColor =
        isDark ? AppColors.borderDark : const Color(0xFFE5ECF6);
    final dividerColor =
        isDark ? AppColors.borderDark : const Color(0xFFEEF2F8);

    final orderThreads = _rawOrders
        .map((raw) => (raw: raw, order: SupportChatOrderContext.fromMap(raw)))
        .where((e) => e.order.orderCode.isNotEmpty)
        .take(3)
        .toList();

    return Scaffold(
      key: const ValueKey('customer_support_chat_hub_page'),
      backgroundColor: bgColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadHubData,
          color: const Color(0xFF1463E0),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
            children: [
              // Header row: back button + "Chat hỗ trợ" + subtitle
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (Navigator.of(context).canPop())
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: IconButton(
                        tooltip: 'Quay lại',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(
                          LucideIcons.chevronLeft,
                          size: 24,
                          color: navyTitle,
                        ),
                      ),
                    ),
                  Expanded(
                    child: Text(
                      'Chat hỗ trợ',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: navyTitle,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Kết nối nhanh chóng với đội ngũ chăm sóc khách hàng',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  color: subtitleColor,
                ),
              ),
              const SizedBox(height: 18),

              // Hero Banner matching the user's reference mockup
              _buildHeroBanner(isDark: isDark),
              const SizedBox(height: 16),

              // Action Card: "Tạo cuộc trò chuyện mới"
              Material(
                key: const ValueKey('support_hub_new_chat_card'),
                color: cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: borderColor),
                ),
                elevation: isDark ? 0 : 1.5,
                shadowColor: const Color(0xFF0F172A).withValues(alpha: 0.08),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _showNewConversationSheet,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF172C4D)
                                : const Color(0xFFEAF3FF),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Container(
                              width: 28,
                              height: 26,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1770E8),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: const Icon(
                                Icons.add_rounded,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tạo cuộc trò chuyện mới',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: navyTitle,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Đặt câu hỏi hoặc yêu cầu hỗ trợ',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: mutedText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          LucideIcons.chevronRight,
                          size: 20,
                          color: subtitleColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Section Header: "Lịch sử trò chuyện"
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Lịch sử trò chuyện',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: navyTitle,
                      ),
                    ),
                  ),
                  if (_isLoading)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF1463E0),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Primary Support Conversation Row ("Hỗ trợ viên")
              _buildConversationRow(
                key: const ValueKey('support_hub_primary_conversation'),
                avatar: const SupportAgentAvatar(
                  size: 50,
                  showOnlineDot: true,
                  icon: LucideIcons.bot,
                ),
                title: 'Hỗ trợ viên',
                subtitle: _messagePreview(_lastMessage),
                timestamp: _formatSmartTimestamp(_lastMessage?.sentAt),
                unreadCount: _unreadCount,
                isPrimaryUnread: true,
                titleColor: navyTitle,
                subtitleColor: mutedText,
                onTap: () => unawaited(_openChatRoom()),
              ),

              // Order-specific technical support threads (matches "Kỹ thuật viên / Đơn hàng #...")
              for (final entry in orderThreads) ...[
                Divider(height: 1, color: dividerColor),
                _buildConversationRow(
                  key: ValueKey('support_hub_order_${entry.order.orderCode}'),
                  avatar: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF172C4D)
                          : const Color(0xFFE5F1FF),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(
                        LucideIcons.store,
                        size: 24,
                        color: isDark
                            ? AppColors.brandCyan
                            : const Color(0xFF1770E8),
                      ),
                    ),
                  ),
                  title: 'Kỹ thuật viên',
                  subtitle:
                      'Đơn hàng #${entry.order.orderCode} • ${entry.order.statusLabel}',
                  timestamp: _formatOrderDate(entry.raw),
                  unreadCount: 0,
                  isPrimaryUnread: false,
                  titleColor: navyTitle,
                  subtitleColor: mutedText,
                  onTap: () => unawaited(
                    _openChatRoom(orderCode: entry.order.orderCode),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroBanner({required bool isDark}) {
    final gradientStart = isDark
        ? const Color(0xFF142A4F)
        : const Color(0xFFCDE3FF);
    final gradientMid = isDark
        ? const Color(0xFF1B3A6B)
        : const Color(0xFFDFEEFF);
    final gradientEnd = isDark
        ? const Color(0xFF102341)
        : const Color(0xFFD2E6FF);
    final headlineColor = isDark ? Colors.white : const Color(0xFF0D2149);

    return ClipRRect(
      key: const ValueKey('support_hub_hero_banner'),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: const BoxConstraints(minHeight: 164),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [gradientStart, gradientMid, gradientEnd],
          ),
        ),
        child: Stack(
          children: [
            // Background CSKH agent photo aligned cleanly to the right
            Positioned.fill(
              child: Image.asset(
                'assets/images/support_agent_hero.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            // Smooth readability scrim on the left half so text is always sharp
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: const [0.0, 0.44, 0.68, 1.0],
                    colors: isDark
                        ? [
                            const Color(0xFF0F2242).withValues(alpha: 0.96),
                            const Color(0xFF142D56).withValues(alpha: 0.88),
                            const Color(0xFF142D56).withValues(alpha: 0.35),
                            Colors.transparent,
                          ]
                        : [
                            const Color(0xFFCDE2FE).withValues(alpha: 0.97),
                            const Color(0xFFD9EAFF).withValues(alpha: 0.92),
                            const Color(0xFFD9EAFF).withValues(alpha: 0.25),
                            Colors.transparent,
                          ],
                  ),
                ),
              ),
            ),
            // Foreground left column: headline + "Chat ngay ->" CTA button
            LayoutBuilder(
              builder: (context, constraints) {
                final rightReserve =
                    (constraints.maxWidth * 0.31).clamp(86.0, 132.0);
                return Padding(
                  padding: EdgeInsets.fromLTRB(18, 20, rightReserve, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Chúng tôi luôn sẵn sàng hỗ trợ bạn!',
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.25,
                          fontWeight: FontWeight.w800,
                          color: headlineColor,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        key: const ValueKey('support_hub_chat_now_button'),
                        onPressed: () => unawaited(_openChatRoom()),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1463E0),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          shape: const StadiumBorder(),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Chat ngay',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(Icons.arrow_forward_rounded, size: 17),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConversationRow({
    Key? key,
    required Widget avatar,
    required String title,
    required String subtitle,
    required String timestamp,
    required int unreadCount,
    required bool isPrimaryUnread,
    required Color titleColor,
    required Color subtitleColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: titleColor,
                          ),
                        ),
                      ),
                      if (timestamp.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          timestamp,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: subtitleColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: subtitleColor,
                          ),
                        ),
                      ),
                      if (unreadCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          constraints: const BoxConstraints(
                            minWidth: 22,
                            minHeight: 22,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: isPrimaryUnread
                                ? const Color(0xFF1463E0)
                                : const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Center(
                            child: Text(
                              unreadCount > 99 ? '99+' : '$unreadCount',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isPrimaryUnread
                                    ? Colors.white
                                    : const Color(0xFF475569),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
