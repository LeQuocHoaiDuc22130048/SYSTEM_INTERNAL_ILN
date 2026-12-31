import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/chat_message.dart';
import '../../models/support_chat_faq.dart';
import '../../utils/api_client.dart';
import '../../utils/auth_provider.dart';
import '../../utils/media_auth_headers.dart';
import '../../utils/notification_provider.dart';
import '../image_preview_dialog.dart';

/// Model gọn cho đơn hàng khách hàng dùng để ghim ngữ cảnh & hiển thị thẻ đơn trong khung chat.
class SupportChatOrderContext {
  const SupportChatOrderContext({
    required this.id,
    required this.orderCode,
    required this.title,
    required this.statusCode,
    required this.statusLabel,
    this.scheduleLabel = '',
    this.secondaryMeta = '',
  });

  final String id;
  final String orderCode;
  final String title;
  final String statusCode;
  final String statusLabel;
  final String scheduleLabel;
  final String secondaryMeta;

  bool get isTerminal {
    final s = statusCode.toUpperCase();
    return s == 'DELIVERED' || s == 'CANCELLED' || s == 'COMPLETED';
  }

  factory SupportChatOrderContext.fromMap(Map<String, dynamic> raw) {
    final code = (raw['orderCode'] ?? raw['orderNumber'] ?? '').toString().trim();
    final rawTitle = (raw['orderTitle'] ?? '').toString().trim();
    final deviceName = (raw['deviceName'] ?? '').toString().trim();
    final deviceType = (raw['deviceType'] ?? '').toString().trim();

    String resolvedTitle = rawTitle;
    if (resolvedTitle.isEmpty) {
      if (deviceName.isNotEmpty) {
        resolvedTitle = deviceType.isNotEmpty &&
                !deviceName.toLowerCase().contains(deviceType.toLowerCase())
            ? '$deviceName ($deviceType)'
            : deviceName;
      } else if (deviceType.isNotEmpty) {
        resolvedTitle = deviceType;
      } else {
        resolvedTitle = code.isNotEmpty ? 'Đơn sửa chữa #$code' : 'Đơn sửa chữa';
      }
    }

    final statusCode = (raw['status'] ?? '').toString().toUpperCase();
    final statusLabel =
        (raw['workflowStepName'] ??
                raw['friendlyStatus'] ??
                raw['statusLabel'] ??
                _fallbackStatusLabel(statusCode))
            .toString()
            .trim();

    final expected = _formatShortDate(
      raw['expectedDeliveryDate'] ?? raw['estimatedDone'],
    );
    final received = _formatShortDate(raw['receivedDate'] ?? raw['receivedAt']);
    final scheduleLabel = expected.isNotEmpty
        ? 'Dự kiến: $expected'
        : (received.isNotEmpty ? 'Tiếp nhận: $received' : 'Đang cập nhật');

    final quoteCode = (raw['quoteCode'] ?? '').toString().trim();
    final deviceCount = (raw['devicesCount'] ?? raw['deviceCount'] ?? 0);
    final secondaryMeta = quoteCode.isNotEmpty
        ? 'Báo giá: $quoteCode'
        : (deviceCount is num && deviceCount > 0
              ? '$deviceCount thiết bị'
              : (raw['underWarranty'] == true ? 'Trong bảo hành' : ''));

    return SupportChatOrderContext(
      id: (raw['id'] ?? code).toString(),
      orderCode: code.isNotEmpty ? code : (raw['id'] ?? '').toString(),
      title: resolvedTitle,
      statusCode: statusCode,
      statusLabel: statusLabel.isNotEmpty ? statusLabel : 'Đang xử lý',
      scheduleLabel: scheduleLabel,
      secondaryMeta: secondaryMeta,
    );
  }

  static String _formatShortDate(dynamic raw) {
    if (raw == null) return '';
    final dt = DateTime.tryParse(raw.toString());
    if (dt == null) return '';
    return DateFormat('dd/MM/yyyy').format(dt.toLocal());
  }

  static String _fallbackStatusLabel(String status) {
    switch (status) {
      case 'PENDING':
      case 'WAITING_FOR_CHECK':
        return 'Chờ xác nhận';
      case 'CHECKING':
      case 'CHECKED':
        return 'Đang kiểm tra';
      case 'IN_PROGRESS':
      case 'REPAIRING':
        return 'Đang thực hiện';
      case 'WAITING_PARTS':
        return 'Đang giao linh kiện';
      case 'COMPLETED':
        return 'Hoàn thành';
      case 'DELIVERED':
        return 'Đã bàn giao';
      case 'CANCELLED':
        return 'Đã hủy';
      default:
        return 'Đang xử lý';
    }
  }
}

/// Design tokens bám sát hệ thống InverterCare trong Stitch "Hệ Thống Chat Hỗ Trợ".
class _StitchTokens {
  const _StitchTokens({
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.iceTint,
    required this.onIceTint,
    required this.background,
    required this.surfaceLowest,
    required this.surfaceLow,
    required this.surfaceContainer,
    required this.outlineVariant,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warningContainer,
    required this.onWarningContainer,
  });

  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color secondary;
  final Color onSecondary;
  final Color secondaryContainer;
  final Color onSecondaryContainer;
  final Color iceTint;
  final Color onIceTint;
  final Color background;
  final Color surfaceLowest;
  final Color surfaceLow;
  final Color surfaceContainer;
  final Color outlineVariant;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warningContainer;
  final Color onWarningContainer;

  static const light = _StitchTokens(
    primary: Color(0xFF1B365D),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF143057),
    secondary: Color(0xFF465F88),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFD6E3FF),
    onSecondaryContainer: Color(0xFF143057),
    iceTint: Color(0xFFEBF2FF),
    onIceTint: Color(0xFF143057),
    background: Color(0xFFF5F7FA),
    surfaceLowest: Color(0xFFFFFFFF),
    surfaceLow: Color(0xFFF4F6FA),
    surfaceContainer: Color(0xFFEBF0F8),
    outlineVariant: Color(0xFFD8E0EC),
    onSurface: Color(0xFF1A1B1E),
    onSurfaceVariant: Color(0xFF44474E),
    success: Color(0xFF15803D),
    successContainer: Color(0xFFDCFCE7),
    onSuccessContainer: Color(0xFF14532D),
    warningContainer: Color(0xFFFEF3C7),
    onWarningContainer: Color(0xFF78350F),
  );

  static const dark = _StitchTokens(
    primary: Color(0xFFAEC7F7),
    onPrimary: Color(0xFF143057),
    primaryContainer: Color(0xFF1B365D),
    secondary: Color(0xFFBEC7DB),
    onSecondary: Color(0xFF283141),
    secondaryContainer: Color(0xFF3E4758),
    onSecondaryContainer: Color(0xFFDAE3F8),
    iceTint: Color(0xFF1C2B42),
    onIceTint: Color(0xFFD6E3FF),
    background: Color(0xFF121316),
    surfaceLowest: Color(0xFF0D0E11),
    surfaceLow: Color(0xFF1A1B1E),
    surfaceContainer: Color(0xFF1E2022),
    outlineVariant: Color(0xFF44474E),
    onSurface: Color(0xFFE3E2E6),
    onSurfaceVariant: Color(0xFFC4C6CF),
    success: Color(0xFF4ADE80),
    successContainer: Color(0xFF14532D),
    onSuccessContainer: Color(0xFFDCFCE7),
    warningContainer: Color(0xFF78350F),
    onWarningContainer: Color(0xFFFEF3C7),
  );

  static _StitchTokens of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Avatar chuẩn cho hỗ trợ viên (giữ export tương thích ngược).
class SupportAgentAvatar extends StatelessWidget {
  const SupportAgentAvatar({
    super.key,
    this.size = 36,
    this.showOnlineDot = true,
    this.icon = LucideIcons.bot,
  });

  final double size;
  final bool showOnlineDot;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = _StitchTokens.of(context);
    final dotSize = (size * 0.28).clamp(8.0, 12.0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: t.secondaryContainer,
          ),
          child: Center(
            child: Icon(
              icon,
              size: size * 0.52,
              color: t.onSecondaryContainer,
            ),
          ),
        ),
        if (showOnlineDot)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: t.success,
                shape: BoxShape.circle,
                border: Border.all(color: t.surfaceLowest, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class CustomerSupportChatPage extends StatefulWidget {
  const CustomerSupportChatPage({
    super.key,
    required this.hotlineNumber,
    required this.hotlineLabel,
    required this.onCallHotline,
    this.imagePicker,
    this.initialMessage,
    this.initialFaq,
    this.initialFaqs,
    this.initialOrders = const [],
    this.initialSelectedOrderCode,
    this.headerTitle = 'Hỗ trợ Inverter Like New',
  });

  final String hotlineNumber;
  final String hotlineLabel;
  final VoidCallback onCallHotline;
  final ImagePicker? imagePicker;
  final String? initialMessage;
  final SupportChatFaqItem? initialFaq;
  final List<SupportChatFaqItem>? initialFaqs;
  final List<Map<String, dynamic>> initialOrders;
  final String? initialSelectedOrderCode;
  final String headerTitle;

  @override
  State<CustomerSupportChatPage> createState() =>
      _CustomerSupportChatPageState();
}

class _CustomerSupportChatPageState extends State<CustomerSupportChatPage> {
  static final RegExp _orderTagRegex = RegExp(
    r'^\[Đơn\s+#([^\]]+)\]\s*',
    caseSensitive: false,
  );
  static final RegExp _autoReplyPrefixRegex = RegExp(
    r'^\[Trả lời tự động\]\s*',
    caseSensitive: false,
  );

  final TextEditingController _composerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final ImagePicker _imagePicker = widget.imagePicker ?? ImagePicker();

  String? _conversationId;
  List<ChatMessage> _messages = [];
  List<SupportChatOrderContext> _orders = [];
  late List<SupportChatFaqItem> _faqs =
      (widget.initialFaqs != null && widget.initialFaqs!.isNotEmpty)
      ? List<SupportChatFaqItem>.from(widget.initialFaqs!)
      : List<SupportChatFaqItem>.from(SupportChatFaqItem.defaults);
  SupportChatOrderContext? _selectedOrder;

  List<SupportChatFaqItem> get _quickChipFaqs {
    final pinned = _faqs.where((f) => f.showAsQuickChip).toList();
    return pinned.isNotEmpty ? pinned : _faqs.take(3).toList();
  }
  bool _isLoading = true;
  bool _isSending = false;
  bool _isLoadingOlder = false;
  bool _hasMore = false;
  bool _agentTyping = false;
  int _page = 0;
  String? _error;

  StreamSubscription<Map<String, dynamic>>? _messageSub;
  StreamSubscription<Map<String, dynamic>>? _eventSub;
  Timer? _typingTimer;

  @override
  void initState() {
    super.initState();
    _applyOrders(widget.initialOrders);
    _scrollController.addListener(_onScroll);
    _bindRealtime();
    _initChat();
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _messageSub?.cancel();
    _eventSub?.cancel();
    _scrollController.dispose();
    _composerController.dispose();
    super.dispose();
  }

  void _applyOrders(List<Map<String, dynamic>> rawOrders) {
    final parsed = rawOrders
        .map(SupportChatOrderContext.fromMap)
        .where((o) => o.orderCode.isNotEmpty)
        .toList();
    _orders = parsed;
    if (_orders.isEmpty) return;

    if (widget.initialSelectedOrderCode != null &&
        widget.initialSelectedOrderCode!.trim().isNotEmpty) {
      final target = widget.initialSelectedOrderCode!.trim().toLowerCase();
      for (final o in _orders) {
        if (o.orderCode.toLowerCase() == target) {
          _selectedOrder = o;
          return;
        }
      }
    }
    _selectedOrder ??=
        _orders.where((o) => !o.isTerminal).firstOrNull ?? _orders.first;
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
      try {
        final incoming = ChatMessage.fromJson(payload);
        if (_conversationId != null &&
            incoming.conversationId != _conversationId) {
          return;
        }
        if (!mounted) return;
        if (!_messages.any((m) => m.id == incoming.id)) {
          setState(() {
            _agentTyping = false;
            _messages = [incoming, ..._messages];
          });
          unawaited(_markAsReadQuietly());
        }
      } catch (_) {
        // Ignore malformed real-time payload
      }
    });

    _eventSub = notifications.conversationEventStream.listen((payload) {
      if (!mounted) return;
      final type = payload['type']?.toString().toUpperCase();
      final convId = payload['conversationId']?.toString();
      final senderId = payload['userId']?.toString();
      final myId = context.read<AuthProvider>().currentUser?.id;
      if (type != 'TYPING') return;
      if (_conversationId != null &&
          convId != null &&
          convId != _conversationId) {
        return;
      }
      if (senderId != null && senderId == myId) return;
      final isTyping = payload['typing'] != false;
      _typingTimer?.cancel();
      setState(() => _agentTyping = isTyping);
      if (isTyping) {
        _typingTimer = Timer(const Duration(seconds: 4), () {
          if (mounted) setState(() => _agentTyping = false);
        });
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isLoadingOlder || !_hasMore) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 160) {
      unawaited(_loadOlderMessages());
    }
  }

  Future<void> _initChat() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final api = context.read<AuthProvider>().api;
    try {
      // Nếu chưa có danh sách đơn truyền vào thì tải nhẹ song song
      if (_orders.isEmpty) {
        unawaited(_fetchOrdersQuietly(api));
      }
      unawaited(_fetchFaqsQuietly(api));

      final convData = await api.get('/api/v1/customer/support-chat');
      if (!mounted) return;
      if (convData is Map<String, dynamic>) {
        _conversationId = convData['id']?.toString();
      }

      final pageData = await api.get(
        '/api/v1/customer/support-chat/messages',
        queryParameters: {'page': 0, 'size': 30},
      );
      if (!mounted) return;
      final fetched = _parseMessages(pageData);
      setState(() {
        _messages = fetched;
        _page = 0;
        _hasMore = pageData is Map<String, dynamic> && pageData['last'] is bool
            ? pageData['last'] == false
            : fetched.length == 30;
        _isLoading = false;
      });
      unawaited(_markAsReadQuietly());

      if (widget.initialFaq != null) {
        unawaited(_askPresetFaq(widget.initialFaq!));
      } else {
        final initialText = widget.initialMessage?.trim();
        if (initialText != null && initialText.isNotEmpty) {
          unawaited(_sendText(initialText));
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'Không thể kết nối phòng chat hỗ trợ. Vui lòng thử lại hoặc gọi hotline.';
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchOrdersQuietly(ApiClient api) async {
    try {
      final res = await api.get('/api/v1/customer/orders');
      if (!mounted) return;
      if (res is Map<String, dynamic> && res['content'] is List) {
        final raw = (res['content'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (raw.isNotEmpty) {
          setState(() => _applyOrders(raw));
        }
      }
    } catch (_) {
      // Optional enrichment — non-blocking
    }
  }

  Future<void> _fetchFaqsQuietly(ApiClient api) async {
    try {
      final res = await api.get('/api/v1/portal/support-chat/faqs');
      if (!mounted) return;
      final parsed = SupportChatFaqItem.parseList(res);
      if (parsed.isNotEmpty) {
        setState(() => _faqs = parsed);
      }
    } catch (_) {
      // Keep default FAQs when endpoint is unavailable
    }
  }

  Future<void> _askPresetFaq(
    SupportChatFaqItem faq, {
    bool includePinnedOrder = false,
  }) async {
    if (_isSending) return;
    setState(() => _isSending = true);

    final api = context.read<AuthProvider>().api;
    final orderCode = includePinnedOrder ? _selectedOrder?.orderCode : null;

    try {
      if (!faq.id.startsWith('local-')) {
        try {
          final res = await api.post(
            '/api/v1/customer/support-chat/faqs/${Uri.encodeComponent(faq.id)}/ask',
            body: orderCode != null
                ? {'orderCode': orderCode}
                : <String, dynamic>{},
          );
          if (!mounted) return;
          if (res is Map<String, dynamic>) {
            final payload = res['data'] is Map<String, dynamic>
                ? res['data'] as Map<String, dynamic>
                : res;
            final rawCustomer = payload['customerMessage'];
            final rawAutoReply = payload['autoReplyMessage'];
            final added = <ChatMessage>[];
            if (rawAutoReply is Map<String, dynamic>) {
              final replyMsg = ChatMessage.fromJson(rawAutoReply);
              _conversationId ??= replyMsg.conversationId;
              added.add(replyMsg);
            }
            if (rawCustomer is Map<String, dynamic>) {
              final custMsg = ChatMessage.fromJson(rawCustomer);
              _conversationId ??= custMsg.conversationId;
              added.add(custMsg);
            }
            if (added.isNotEmpty) {
              setState(() {
                final existingIds = _messages.map((m) => m.id).toSet();
                _messages = [
                  ...added.where((m) => existingIds.add(m.id)),
                  ..._messages,
                ];
              });
              return;
            }
          }
        } catch (_) {
          // Fall back below if backend auto-reply endpoint is unavailable
        }
      }

      // Fallback: send customer's question and show preset answer immediately
      final payloadText = orderCode != null
          ? '[Đơn #$orderCode] ${faq.question}'
          : faq.question;
      final data = await api.post(
        '/api/v1/customer/support-chat/messages',
        body: {'content': payloadText, 'messageType': 'TEXT'},
      );
      if (!mounted) return;
      if (data is Map<String, dynamic>) {
        final sent = ChatMessage.fromJson(data);
        _conversationId ??= sent.conversationId;
        final autoReply = ChatMessage(
          id: 'auto-reply-${DateTime.now().microsecondsSinceEpoch}',
          conversationId: sent.conversationId,
          sender: SenderInfo(
            userId: 'support-auto-bot',
            fullName: widget.headerTitle,
          ),
          content: '[Trả lời tự động]\n${faq.answer}',
          messageType: 'TEXT',
          sentAt: DateTime.now().add(const Duration(milliseconds: 50)),
          readByUserIds: const ['support-auto-bot'],
        );
        setState(() {
          final next = <ChatMessage>[autoReply];
          if (!_messages.any((m) => m.id == sent.id)) {
            next.add(sent);
          }
          _messages = [...next, ..._messages];
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể gửi câu hỏi. Vui lòng thử lại.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _loadOlderMessages() async {
    if (_isLoadingOlder || !_hasMore) return;
    setState(() => _isLoadingOlder = true);
    final api = context.read<AuthProvider>().api;
    try {
      final nextPage = _page + 1;
      final pageData = await api.get(
        '/api/v1/customer/support-chat/messages',
        queryParameters: {'page': nextPage, 'size': 30},
      );
      if (!mounted) return;
      final fetched = _parseMessages(pageData);
      final existingIds = _messages.map((m) => m.id).toSet();
      setState(() {
        _messages = [
          ..._messages,
          ...fetched.where((m) => existingIds.add(m.id)),
        ];
        _page = nextPage;
        _hasMore = pageData is Map<String, dynamic> && pageData['last'] is bool
            ? pageData['last'] == false
            : fetched.length == 30;
      });
    } catch (_) {
      // Keep current messages
    } finally {
      if (mounted) setState(() => _isLoadingOlder = false);
    }
  }

  Future<void> _markAsReadQuietly() async {
    try {
      await context.read<AuthProvider>().api.put(
        '/api/v1/customer/support-chat/read',
      );
    } catch (_) {
      // Non-blocking
    }
  }

  List<ChatMessage> _parseMessages(dynamic data) {
    if (data is Map<String, dynamic> && data['content'] is List) {
      return (data['content'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList();
    }
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList();
    }
    return const [];
  }

  Future<void> _sendText(
    String? presetText, {
    bool includePinnedOrder = true,
  }) async {
    final raw = (presetText ?? _composerController.text).trim();
    if (raw.isEmpty || _isSending) return;

    final pinned = includePinnedOrder ? _selectedOrder : null;
    final alreadyHasCode =
        pinned != null &&
        raw.toLowerCase().contains(pinned.orderCode.toLowerCase());
    final payloadText = (pinned != null && !alreadyHasCode)
        ? '[Đơn #${pinned.orderCode}] $raw'
        : raw;

    if (presetText == null) {
      _composerController.clear();
    }
    setState(() => _isSending = true);

    final api = context.read<AuthProvider>().api;
    try {
      final data = await api.post(
        '/api/v1/customer/support-chat/messages',
        body: {'content': payloadText, 'messageType': 'TEXT'},
      );
      if (!mounted) return;
      if (data is Map<String, dynamic>) {
        final sent = ChatMessage.fromJson(data);
        _conversationId ??= sent.conversationId;
        if (!_messages.any((m) => m.id == sent.id)) {
          setState(() {
            _messages = [sent, ..._messages];
          });
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (presetText == null && _composerController.text.isEmpty) {
        _composerController.text = raw;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      if (presetText == null && _composerController.text.isEmpty) {
        _composerController.text = raw;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể gửi tin nhắn. Vui lòng thử lại.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    if (_isSending) return;
    final XFile? picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;

    setState(() => _isSending = true);
    final api = context.read<AuthProvider>().api;
    try {
      final Uint8List bytes = await picked.readAsBytes();
      final fields = <String, String>{'messageType': 'IMAGE'};
      if (_selectedOrder != null) {
        fields['content'] = '[Đơn #${_selectedOrder!.orderCode}]';
      }
      final data = await api.postMultipart(
        '/api/v1/customer/support-chat/messages/media',
        fields: fields,
        filename: picked.name.isNotEmpty ? picked.name : 'support_image.jpg',
        bytes: bytes,
      );
      if (!mounted) return;
      if (data is Map<String, dynamic>) {
        final sent = ChatMessage.fromJson(data);
        _conversationId ??= sent.conversationId;
        if (!_messages.any((m) => m.id == sent.id)) {
          setState(() {
            _messages = [sent, ..._messages];
          });
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể gửi hình ảnh. Vui lòng thử lại.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _pickAndSendFile() async {
    if (_isSending) return;
    final result = await FilePicker.platform.pickFiles(
      withData: true,
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'doc',
        'docx',
        'xls',
        'xlsx',
        'txt',
        'png',
        'jpg',
        'jpeg',
      ],
    );
    if (result == null || result.files.isEmpty || !mounted) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể đọc dữ liệu tệp đã chọn.')),
      );
      return;
    }

    setState(() => _isSending = true);
    final api = context.read<AuthProvider>().api;
    try {
      final data = await api.postMultipart(
        '/api/v1/customer/support-chat/messages/media',
        fields: {'messageType': 'FILE', 'content': file.name},
        filename: file.name.isNotEmpty ? file.name : 'attachment.pdf',
        bytes: bytes,
      );
      if (!mounted) return;
      if (data is Map<String, dynamic>) {
        final sent = ChatMessage.fromJson(data);
        _conversationId ??= sent.conversationId;
        if (!_messages.any((m) => m.id == sent.id)) {
          setState(() {
            _messages = [sent, ..._messages];
          });
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể gửi tệp. Vui lòng thử lại.')),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  /// Tách ngữ cảnh đơn hàng & nhãn trả lời tự động trong nội dung tin nhắn.
  ({
    SupportChatOrderContext? order,
    String? rawCode,
    String displayBody,
    bool isAutoReply,
  })
  _parseOrderFromContent(String content) {
    var trimmed = content.trim();
    var isAutoReply = false;
    if (_autoReplyPrefixRegex.hasMatch(trimmed)) {
      isAutoReply = true;
      trimmed = trimmed.replaceFirst(_autoReplyPrefixRegex, '').trim();
    }

    final tagMatch = _orderTagRegex.firstMatch(trimmed);
    if (tagMatch != null) {
      final code = tagMatch.group(1)?.trim() ?? '';
      final body = trimmed.substring(tagMatch.end).trim();
      final matched = _findOrderByCode(code);
      return (
        order: matched,
        rawCode: code,
        displayBody: body,
        isAutoReply: isAutoReply,
      );
    }

    final upper = trimmed.toUpperCase();
    for (final order in _orders) {
      final codeUpper = order.orderCode.toUpperCase();
      if (codeUpper.length >= 4 && upper.contains(codeUpper)) {
        return (
          order: order,
          rawCode: order.orderCode,
          displayBody: trimmed,
          isAutoReply: isAutoReply,
        );
      }
    }
    return (
      order: null,
      rawCode: null,
      displayBody: trimmed,
      isAutoReply: isAutoReply,
    );
  }

  SupportChatOrderContext? _findOrderByCode(String code) {
    final normalized = code.trim().toLowerCase();
    for (final o in _orders) {
      if (o.orderCode.toLowerCase() == normalized) return o;
    }
    return null;
  }

  ({Color bg, Color fg}) _statusBadgeColors(
    String statusCode,
    _StitchTokens t,
  ) {
    final s = statusCode.toUpperCase();
    if (s == 'IN_PROGRESS' ||
        s == 'REPAIRING' ||
        s == 'COMPLETED' ||
        s == 'DELIVERED') {
      return (bg: t.successContainer, fg: t.onSuccessContainer);
    }
    if (s == 'PENDING' || s == 'WAITING_FOR_CHECK' || s == 'CHECKING') {
      return (bg: t.warningContainer, fg: t.onWarningContainer);
    }
    return (bg: t.secondaryContainer, fg: t.onSecondaryContainer);
  }

  void _showOrdersSheet() {
    final t = _StitchTokens.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.75,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Chọn đơn hàng để hỏi',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: t.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng bảng chọn',
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: Icon(
                        LucideIcons.x,
                        size: 20,
                        color: t.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                Divider(height: 16, color: t.outlineVariant),
                if (_orders.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.packageOpen,
                            size: 36,
                            color: t.onSurfaceVariant.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Bạn chưa có đơn hàng nào đang theo dõi.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: t.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _orders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final order = _orders[index];
                        final isSelected =
                            _selectedOrder?.orderCode == order.orderCode;
                        final badge = _statusBadgeColors(order.statusCode, t);

                        return Material(
                          color: isSelected ? t.iceTint : t.surfaceLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: isSelected ? t.primary : t.outlineVariant,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: ValueKey(
                              'support_order_option_${order.orderCode}',
                            ),
                            onTap: () {
                              setState(() => _selectedOrder = order);
                              Navigator.of(ctx).pop();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '#${order.orderCode}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            fontFamily: 'monospace',
                                            color: isSelected
                                                ? t.primary
                                                : t.secondary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badge.bg,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          order.statusLabel,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: badge.fg,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    order.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: t.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      order.scheduleLabel,
                                      if (order.secondaryMeta.isNotEmpty)
                                        order.secondaryMeta,
                                    ].join(' · '),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isSelected
                                          ? t.onIceTint
                                          : t.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showFaqSheet() {
    final t = _StitchTokens.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Câu hỏi thường gặp',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: t.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Chạm vào câu hỏi để xem ngay câu trả lời có sẵn',
                            style: TextStyle(
                              fontSize: 12,
                              color: t.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng bảng chọn',
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: Icon(
                        LucideIcons.x,
                        size: 20,
                        color: t.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                Divider(height: 16, color: t.outlineVariant),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _faqs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final faq = _faqs[index];
                      return Material(
                        color: t.surfaceLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: t.outlineVariant),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            faq.categoryIcon,
                            size: 18,
                            color: t.primary,
                          ),
                          title: Text(
                            faq.question,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: t.onSurface,
                            ),
                          ),
                          subtitle: Text(
                            faq.answerPreview,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: t.onSurfaceVariant,
                            ),
                          ),
                          trailing: Icon(
                            LucideIcons.sendHorizontal,
                            size: 15,
                            color: t.primary,
                          ),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            unawaited(
                              _askPresetFaq(faq, includePinnedOrder: false),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAttachmentOptions() {
    final t = _StitchTokens.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: t.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(LucideIcons.image, color: t.primary),
                title: const Text(
                  'Chọn ảnh từ thư viện',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  unawaited(_pickAndSendImage(ImageSource.gallery));
                },
              ),
              ListTile(
                leading: Icon(LucideIcons.camera, color: t.success),
                title: const Text(
                  'Chụp ảnh mới',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  unawaited(_pickAndSendImage(ImageSource.camera));
                },
              ),
              ListTile(
                leading: Icon(LucideIcons.paperclip, color: t.secondary),
                title: const Text(
                  'Gửi tệp tài liệu (PDF, Word, Excel...)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  unawaited(_pickAndSendFile());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dateTime) =>
      DateFormat('HH:mm').format(dateTime.toLocal());

  String _formatDateHeader(DateTime dateTime) {
    final local = dateTime.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(local.year, local.month, local.day);
    final diff = today.difference(msgDay).inDays;
    if (diff == 0) return 'Hôm nay';
    if (diff == 1) return 'Hôm qua';
    return DateFormat('dd/MM/yyyy').format(local);
  }

  bool _isSameDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  @override
  Widget build(BuildContext context) {
    final t = _StitchTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final currentUserId = auth.currentUser?.id ?? '';

    return Scaffold(
      key: const ValueKey('customer_support_chat_page'),
      backgroundColor: t.background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(62),
        child: Container(
          decoration: BoxDecoration(
            color: t.surfaceLowest,
            border: Border(bottom: BorderSide(color: t.outlineVariant)),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  if (Navigator.of(context).canPop())
                    IconButton(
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
                        size: 22,
                        color: t.onSurface,
                      ),
                    ),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isDark ? t.primaryContainer : t.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.headset,
                      size: 19,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.headerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: t.onSurface,
                          ),
                        ),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: t.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Trực tuyến',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: t.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: isDark ? t.primaryContainer : t.secondary,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      key: const ValueKey('support_chat_orders_button'),
                      onTap: _showOrdersSheet,
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.package,
                              size: 15,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Đơn hàng (${_orders.length})',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('support_chat_call_button'),
                    tooltip: '${widget.hotlineLabel}: ${widget.hotlineNumber}',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    padding: const EdgeInsets.all(4),
                    onPressed: widget.onCallHotline,
                    icon: Icon(
                      LucideIcons.phone,
                      size: 18,
                      color: t.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          _buildQuickTopicBar(t),
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: t.primary))
                : _error != null
                ? _buildErrorState(t)
                : _messages.isEmpty
                ? _buildWelcomeEmptyState(t)
                : _buildMessageList(
                    api: auth.api,
                    currentUserId: currentUserId,
                    t: t,
                    isDark: isDark,
                  ),
          ),
          _buildBottomComposer(t, isDark: isDark),
        ],
      ),
    );
  }

  Widget _buildQuickTopicBar(_StitchTokens t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: t.surfaceLow,
        border: Border(bottom: BorderSide(color: t.outlineVariant)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _iceTopicChip(
              key: const ValueKey('support_chat_chip_faq'),
              icon: LucideIcons.circleHelp,
              label: 'Câu hỏi thường gặp',
              t: t,
              onTap: _showFaqSheet,
            ),
            const SizedBox(width: 8),
            _iceTopicChip(
              key: const ValueKey('support_chat_chip_services'),
              icon: LucideIcons.wrench,
              label: 'Dịch vụ',
              t: t,
              onTap: () => _sendText(
                'Cho tôi xem các gói dịch vụ bảo trì và sửa chữa hiện có.',
                includePinnedOrder: false,
              ),
            ),
            const SizedBox(width: 8),
            _iceTopicChip(
              key: const ValueKey('support_chat_chip_progress'),
              icon: LucideIcons.truck,
              label: 'Tiến độ đơn',
              t: t,
              onTap: () => _sendText('Kiểm tra tiến độ đơn hàng đang dùng.'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _iceTopicChip({
    required Key key,
    required IconData icon,
    required String label,
    required _StitchTokens t,
    required VoidCallback onTap,
  }) {
    return Material(
      color: t.iceTint,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: t.onIceTint),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: t.onIceTint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(_StitchTokens t) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.messageCircleWarning,
              size: 40,
              color: Color(0xFFBA1A1A),
            ),
            const SizedBox(height: 12),
            Text(
              _error ?? 'Không thể tải cuộc trò chuyện',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: t.onSurface,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _initChat,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1B365D),
                  ),
                  icon: const Icon(LucideIcons.refreshCw, size: 15),
                  label: const Text('Thử lại'),
                ),
                OutlinedButton.icon(
                  onPressed: widget.onCallHotline,
                  icon: const Icon(LucideIcons.phoneCall, size: 15),
                  label: Text('Gọi ${widget.hotlineNumber}'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeEmptyState(_StitchTokens t) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Text(
            'Hôm nay',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: t.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: t.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.bot,
                size: 14,
                color: t.onSecondaryContainer,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: t.surfaceLowest,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(6),
                        topRight: Radius.circular(16),
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                      border: Border.all(color: t.outlineVariant),
                    ),
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: t.onSurface,
                        ),
                        children: [
                          const TextSpan(text: 'Xin chào! Bạn có thể hỏi về '),
                          const TextSpan(
                            text: 'dịch vụ',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const TextSpan(text: ', '),
                          const TextSpan(
                            text: 'câu hỏi thường gặp',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const TextSpan(text: ' hoặc bấm '),
                          TextSpan(
                            text: 'Đơn hàng (${_orders.length})',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const TextSpan(text: ' để chọn đơn cần hỗ trợ.'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatTime(DateTime.now()),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontFamily: 'monospace',
                      color: t.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMessageList({
    required ApiClient api,
    required String currentUserId,
    required _StitchTokens t,
    required bool isDark,
  }) {
    final extraLeading = _agentTyping ? 1 : 0;
    final extraTrailing = _isLoadingOlder ? 1 : 0;
    final totalCount = _messages.length + extraLeading + extraTrailing;

    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: totalCount,
      itemBuilder: (context, index) {
        if (_agentTyping && index == 0) {
          return _StitchTypingBubble(t: t);
        }
        final msgIndex = index - extraLeading;
        if (msgIndex >= _messages.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        final msg = _messages[msgIndex];
        final isMine = msg.sender.userId == currentUserId;
        final isOldestOrNewDay =
            msgIndex == _messages.length - 1 ||
            !_isSameDay(msg.sentAt, _messages[msgIndex + 1].sentAt);

        return Column(
          children: [
            if (isOldestOrNewDay)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 14),
                child: Text(
                  _formatDateHeader(msg.sentAt),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: t.onSurfaceVariant,
                  ),
                ),
              ),
            _buildMessageItem(
              msg: msg,
              isMine: isMine,
              currentUserId: currentUserId,
              api: api,
              t: t,
              isDark: isDark,
            ),
          ],
        );
      },
    );
  }

  Widget _buildMessageItem({
    required ChatMessage msg,
    required bool isMine,
    required String currentUserId,
    required ApiClient api,
    required _StitchTokens t,
    required bool isDark,
  }) {
    final parsed = _parseOrderFromContent(msg.content);
    final resolvedMediaUrl =
        (msg.mediaUrl != null && msg.mediaUrl!.trim().isNotEmpty)
        ? api.resolveUrl(msg.mediaUrl!)
        : null;
    final isImage = msg.messageType == 'IMAGE' && resolvedMediaUrl != null;
    final isFile = msg.messageType == 'FILE' && resolvedMediaUrl != null;
    final isReadByOther = msg.readByUserIds.any(
      (id) => id.isNotEmpty && id != currentUserId,
    );

    if (isMine) {
      final outgoingBg = isDark ? t.primaryContainer : t.primary;
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.86,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (parsed.rawCode != null && parsed.rawCode!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: _buildMentionedOrderChip(
                      code: parsed.rawCode!,
                      order: parsed.order,
                      t: t,
                    ),
                  ),
                Container(
                  padding: isImage
                      ? const EdgeInsets.all(6)
                      : const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                  decoration: BoxDecoration(
                    color: outgoingBg,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(6),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isImage)
                        _buildImageContent(
                          resolvedMediaUrl,
                          parsed.displayBody,
                        ),
                      if (isFile)
                        _buildFileContent(
                          resolvedMediaUrl,
                          parsed.displayBody,
                          textColor: Colors.white,
                          surfaceColor: Colors.white.withValues(alpha: 0.14),
                          iconColor: Colors.white,
                        ),
                      if (!isFile && parsed.displayBody.isNotEmpty)
                        Padding(
                          padding: isImage
                              ? const EdgeInsets.fromLTRB(6, 6, 6, 2)
                              : EdgeInsets.zero,
                          child: Text(
                            parsed.displayBody,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.42,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatTime(msg.sentAt),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontFamily: 'monospace',
                        color: t.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.done_all_rounded,
                      size: 14,
                      color: isReadByOther ? t.primary : t.onSurfaceVariant,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Incoming message (Left — Hỗ trợ viên / Hệ thống)
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: parsed.order != null
                  ? (isDark ? t.primaryContainer : t.primary)
                  : t.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.bot,
              size: 14,
              color: parsed.order != null
                  ? Colors.white
                  : t.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.84,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: isImage
                          ? const EdgeInsets.all(6)
                          : const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                      decoration: BoxDecoration(
                        color: parsed.order != null
                            ? t.surfaceLow
                            : t.surfaceLowest,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(6),
                          topRight: Radius.circular(16),
                          bottomLeft: Radius.circular(16),
                          bottomRight: Radius.circular(16),
                        ),
                        border: Border.all(color: t.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (parsed.isAutoReply)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: t.iceTint,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Trả lời tự động',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: t.onIceTint,
                                  ),
                                ),
                              ),
                            ),
                          if (isImage)
                            _buildImageContent(
                              resolvedMediaUrl,
                              parsed.displayBody,
                            ),
                          if (isFile)
                            _buildFileContent(
                              resolvedMediaUrl,
                              parsed.displayBody,
                              textColor: t.onSurface,
                              surfaceColor: t.surfaceContainer,
                              iconColor: t.primary,
                            ),
                          if (!isFile && parsed.displayBody.isNotEmpty)
                            Padding(
                              padding: isImage
                                  ? const EdgeInsets.fromLTRB(6, 6, 6, 2)
                                  : EdgeInsets.zero,
                              child: Text(
                                parsed.displayBody,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.45,
                                  color: t.onSurface,
                                ),
                              ),
                            ),
                          if (parsed.order != null) ...[
                            const SizedBox(height: 8),
                            _buildEmbeddedOrderCard(parsed.order!, t),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatTime(msg.sentAt),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontFamily: 'monospace',
                        color: t.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMentionedOrderChip({
    required String code,
    required SupportChatOrderContext? order,
    required _StitchTokens t,
  }) {
    final badge = order != null
        ? _statusBadgeColors(order.statusCode, t)
        : (bg: t.secondaryContainer, fg: t.onSecondaryContainer);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: t.secondaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.secondary.withValues(alpha: 0.3)),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(LucideIcons.package, size: 15, color: t.primary),
          Text(
            '#$code',
            style: TextStyle(
              fontSize: 12,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
              color: t.primary,
            ),
          ),
          if (order != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: badge.bg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                order.statusLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: badge.fg,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmbeddedOrderCard(
    SupportChatOrderContext order,
    _StitchTokens t,
  ) {
    final badge = _statusBadgeColors(order.statusCode, t);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: t.surfaceLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: t.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badge.bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  order.statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: badge.fg,
                  ),
                ),
              ),
            ],
          ),
          Divider(height: 12, color: t.outlineVariant),
          Row(
            children: [
              Expanded(
                child: Text(
                  order.scheduleLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: t.onSurfaceVariant),
                ),
              ),
              if (order.secondaryMeta.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  order.secondaryMeta,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: t.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImageContent(String resolvedMediaUrl, String caption) {
    return GestureDetector(
      onTap: () {
        showDialog<void>(
          context: context,
          builder: (_) => ImagePreviewDialog(
            imageUrl: resolvedMediaUrl,
            caption: caption.isNotEmpty ? caption : null,
          ),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          resolvedMediaUrl,
          headers: mediaAuthHeaders(context, resolvedMediaUrl),
          width: 220,
          height: 165,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            width: 220,
            height: 120,
            color: Colors.black12,
            alignment: Alignment.center,
            child: const Icon(LucideIcons.imageOff, color: Colors.grey),
          ),
        ),
      ),
    );
  }

  Widget _buildFileContent(
    String resolvedMediaUrl,
    String fileName, {
    required Color textColor,
    required Color surfaceColor,
    required Color iconColor,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final uri = Uri.tryParse(resolvedMediaUrl);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.fileText, size: 18, color: iconColor),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                fileName.isNotEmpty ? fileName : 'Tệp đính kèm',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomComposer(_StitchTokens t, {required bool isDark}) {
    final hintText = _selectedOrder != null
        ? 'Hỏi về đơn #${_selectedOrder!.orderCode} hoặc dịch vụ...'
        : 'Hỏi về dịch vụ, FAQ hoặc chọn đơn...';

    return Container(
      decoration: BoxDecoration(
        color: t.surfaceLow,
        border: Border(top: BorderSide(color: t.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pinned Order Context Bar (Fixed Above Input)
              if (_selectedOrder != null) ...[
                Container(
                  key: const ValueKey('support_chat_pinned_order_bar'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: t.surfaceLowest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: t.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.pin, size: 15, color: t.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '#${_selectedOrder!.orderCode}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                color: t.primary,
                              ),
                            ),
                            Text(
                              _selectedOrder!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: t.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Material(
                        color: t.iceTint,
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          key: const ValueKey(
                            'support_chat_change_order_button',
                          ),
                          onTap: _showOrdersSheet,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Text(
                              'Đổi đơn',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: t.onIceTint,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        key: const ValueKey('support_chat_detach_order_button'),
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => setState(() => _selectedOrder = null),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            LucideIcons.x,
                            size: 14,
                            color: t.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],

              // Suggestion Chips Row
              SizedBox(
                height: 32,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final faq in _quickChipFaqs) ...[
                      _suggestionPill(
                        label: faq.chipLabel,
                        t: t,
                        onTap: _isSending
                            ? null
                            : () => unawaited(
                                _askPresetFaq(faq, includePinnedOrder: false),
                              ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    _suggestionPill(
                      key: const ValueKey('support_chat_chip_image'),
                      icon: LucideIcons.image,
                      label: 'Gửi ảnh',
                      t: t,
                      onTap: _isSending
                          ? null
                          : () => unawaited(
                              _pickAndSendImage(ImageSource.gallery),
                            ),
                    ),
                    const SizedBox(width: 6),
                    _suggestionPill(
                      key: const ValueKey('support_chat_chip_file'),
                      icon: LucideIcons.paperclip,
                      label: 'Gửi file',
                      t: t,
                      onTap: _isSending
                          ? null
                          : () => unawaited(_pickAndSendFile()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Pill Input Row
              Container(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
                decoration: BoxDecoration(
                  color: t.surfaceLowest,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: t.outlineVariant),
                ),
                child: Row(
                  children: [
                    IconButton(
                      key: const ValueKey('support_chat_attach_button'),
                      tooltip: 'Đính kèm ảnh hoặc tệp',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      onPressed: _isSending ? null : _showAttachmentOptions,
                      icon: Icon(
                        LucideIcons.paperclip,
                        size: 19,
                        color: t.onSurfaceVariant,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('support_chat_input'),
                        controller: _composerController,
                        minLines: 1,
                        maxLines: 3,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendText(null),
                        style: TextStyle(fontSize: 14, color: t.onSurface),
                        decoration: InputDecoration(
                          hintText: hintText,
                          hintStyle: TextStyle(
                            fontSize: 13.5,
                            color: t.onSurfaceVariant,
                          ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 38,
                      height: 38,
                      child: ElevatedButton(
                        key: const ValueKey('support_chat_send_button'),
                        onPressed: _isSending ? null : () => _sendText(null),
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: isDark
                              ? t.primaryContainer
                              : t.primary,
                          foregroundColor: Colors.white,
                          shape: const CircleBorder(),
                          elevation: 0,
                        ),
                        child: _isSending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(LucideIcons.send, size: 17),
                      ),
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

  Widget _suggestionPill({
    Key? key,
    IconData? icon,
    required String label,
    required _StitchTokens t,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: t.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: t.outlineVariant),
      ),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: t.secondary),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: t.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StitchTypingBubble extends StatefulWidget {
  const _StitchTypingBubble({required this.t});

  final _StitchTokens t;

  @override
  State<_StitchTypingBubble> createState() => _StitchTypingBubbleState();
}

class _StitchTypingBubbleState extends State<_StitchTypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: t.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.bot,
              size: 14,
              color: t.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: t.surfaceLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: t.outlineVariant),
            ),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (_, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  final wave = math.sin(
                    _controller.value * 2 * math.pi - i * 0.75,
                  );
                  final opacity = (0.35 + 0.65 * math.max(0.0, wave)).clamp(
                    0.35,
                    1.0,
                  );
                  return Container(
                    width: 6,
                    height: 6,
                    margin: EdgeInsets.only(right: i < 2 ? 4 : 0),
                    decoration: BoxDecoration(
                      color: t.secondary.withValues(alpha: opacity),
                      shape: BoxShape.circle,
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
