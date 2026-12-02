import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/chat_message.dart';
import '../../theme/app_colors.dart';
import '../../utils/api_client.dart';
import '../../utils/auth_provider.dart';
import '../../utils/media_auth_headers.dart';
import '../../utils/notification_provider.dart';
import '../image_preview_dialog.dart';

class CustomerSupportChatPage extends StatefulWidget {
  const CustomerSupportChatPage({
    super.key,
    required this.hotlineNumber,
    required this.hotlineLabel,
    required this.onCallHotline,
    this.imagePicker,
  });

  final String hotlineNumber;
  final String hotlineLabel;
  final VoidCallback onCallHotline;
  final ImagePicker? imagePicker;

  @override
  State<CustomerSupportChatPage> createState() =>
      _CustomerSupportChatPageState();
}

class _CustomerSupportChatPageState extends State<CustomerSupportChatPage> {
  static const List<String> _quickReplies = [
    'Tôi muốn hỏi tiến độ đơn sửa chữa',
    'Tôi cần tư vấn lỗi thiết bị',
    'Tôi cần hỗ trợ báo giá & thanh toán',
  ];

  final TextEditingController _composerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final ImagePicker _imagePicker = widget.imagePicker ?? ImagePicker();

  String? _conversationId;
  List<ChatMessage> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isLoadingOlder = false;
  bool _hasMore = false;
  int _page = 0;
  String? _error;

  StreamSubscription<Map<String, dynamic>>? _messageSub;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _bindRealtime();
    _initChat();
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    _scrollController.dispose();
    _composerController.dispose();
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
      try {
        final incoming = ChatMessage.fromJson(payload);
        if (_conversationId != null &&
            incoming.conversationId != _conversationId) {
          return;
        }
        if (!mounted) return;
        if (!_messages.any((m) => m.id == incoming.id)) {
          setState(() {
            _messages = [incoming, ..._messages];
          });
          unawaited(_markAsReadQuietly());
        }
      } catch (_) {
        // Ignore malformed real-time payload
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
      // Keep current messages on pagination error
    } finally {
      if (mounted) {
        setState(() => _isLoadingOlder = false);
      }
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

  Future<void> _sendText([String? presetText]) async {
    final text = (presetText ?? _composerController.text).trim();
    if (text.isEmpty || _isSending) return;

    if (presetText == null) {
      _composerController.clear();
    }
    setState(() => _isSending = true);

    final api = context.read<AuthProvider>().api;
    try {
      final data = await api.post(
        '/api/v1/customer/support-chat/messages',
        body: {'content': text, 'messageType': 'TEXT'},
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
        _composerController.text = text;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      if (presetText == null && _composerController.text.isEmpty) {
        _composerController.text = text;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể gửi tin nhắn. Vui lòng thử lại.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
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
      final data = await api.postMultipart(
        '/api/v1/customer/support-chat/messages/media',
        fields: const {'messageType': 'IMAGE'},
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
        const SnackBar(content: Text('Không thể gửi hình ảnh. Vui lòng thử lại.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  void _showAttachmentOptions() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  LucideIcons.image,
                  color: Color(0xFF2563EB),
                ),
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
                leading: const Icon(
                  LucideIcons.camera,
                  color: Color(0xFF059669),
                ),
                title: const Text(
                  'Chụp ảnh mới',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  unawaited(_pickAndSendImage(ImageSource.camera));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final now = DateTime.now();
    final isToday =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    return isToday
        ? DateFormat('HH:mm').format(local)
        : DateFormat('dd/MM HH:mm').format(local);
  }

  String _initials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'KT';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final currentUserId = auth.currentUser?.id ?? '';
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textPrimary = isDark
        ? AppColors.textPrimaryDark
        : const Color(0xFF0F172A);
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : const Color(0xFF64748B);

    return Scaffold(
      key: const ValueKey('customer_support_chat_page'),
      backgroundColor:
          isDark ? AppColors.backgroundDark : const Color(0xFFF1F5F9),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppColors.brandNavy,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chat hỗ trợ kỹ thuật',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
            Text(
              'Đội ngũ kỹ thuật viên & CSKH LikeNew',
              style: TextStyle(fontSize: 11.5, color: Color(0xFFCBD5E1)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '${widget.hotlineLabel}: ${widget.hotlineNumber}',
            icon: const Icon(LucideIcons.phoneCall, size: 19),
            onPressed: widget.onCallHotline,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF2563EB)),
                  )
                : _error != null
                ? _buildErrorState(textPrimary, textSecondary)
                : _messages.isEmpty
                ? _buildEmptyState(isDark, textPrimary, textSecondary)
                : _buildMessageList(
                    api: auth.api,
                    currentUserId: currentUserId,
                    isDark: isDark,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                  ),
          ),
          _buildComposer(
            surface: surface,
            border: border,
            isDark: isDark,
            textPrimary: textPrimary,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(Color textPrimary, Color textSecondary) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.messageCircleWarning,
              size: 40,
              color: Color(0xFFEF4444),
            ),
            const SizedBox(height: 12),
            Text(
              _error ?? 'Không thể tải cuộc trò chuyện',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: _initChat,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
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

  Widget _buildEmptyState(
    bool isDark,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.messageCircle,
                size: 30,
                color: Color(0xFF2563EB),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Xin chào Quý khách!',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Gửi tin nhắn hoặc hình ảnh thiết bị để đội ngũ kỹ thuật viên & CSKH LikeNew hỗ trợ trực tiếp.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: textSecondary, height: 1.4),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _quickReplies
                  .map(
                    (reply) => ActionChip(
                      label: Text(
                        reply,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.brandCyan
                              : const Color(0xFF1D4ED8),
                        ),
                      ),
                      backgroundColor: isDark
                          ? AppColors.surfaceDark
                          : const Color(0xFFEFF6FF),
                      side: BorderSide(
                        color: isDark
                            ? AppColors.borderDark
                            : const Color(0xFFBFDBFE),
                      ),
                      onPressed: () => _sendText(reply),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageList({
    required ApiClient api,
    required String currentUserId,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      itemCount: _messages.length + (_isLoadingOlder ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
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
        final msg = _messages[index];
        final isMine = msg.sender.userId == currentUserId;
        return _buildMessageBubble(
          msg: msg,
          isMine: isMine,
          api: api,
          isDark: isDark,
          textPrimary: textPrimary,
          textSecondary: textSecondary,
        );
      },
    );
  }

  Widget _buildMessageBubble({
    required ChatMessage msg,
    required bool isMine,
    required ApiClient api,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final bubbleColor = isMine
        ? const Color(0xFF2563EB)
        : (isDark ? AppColors.surfaceDark : Colors.white);
    final bubbleTextColor = isMine ? Colors.white : textPrimary;
    final resolvedMediaUrl =
        (msg.mediaUrl != null && msg.mediaUrl!.trim().isNotEmpty)
        ? api.resolveUrl(msg.mediaUrl!)
        : null;
    final isImage = msg.messageType == 'IMAGE' && resolvedMediaUrl != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment:
            isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMine) ...[
            CircleAvatar(
              radius: 15,
              backgroundColor: const Color(0xFF1E3A8A),
              child: Text(
                _initials(msg.sender.fullName),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.74,
              ),
              child: Column(
                crossAxisAlignment: isMine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  if (!isMine && msg.sender.fullName.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 3),
                      child: Text(
                        msg.sender.fullName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  Container(
                    padding: isImage
                        ? const EdgeInsets.all(6)
                        : const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                    decoration: BoxDecoration(
                      color: bubbleColor,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(16),
                        topRight: const Radius.circular(16),
                        bottomLeft: Radius.circular(isMine ? 16 : 4),
                        bottomRight: Radius.circular(isMine ? 4 : 16),
                      ),
                      border: isMine
                          ? null
                          : Border.all(
                              color: isDark
                                  ? AppColors.borderDark
                                  : const Color(0xFFE2E8F0),
                            ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isImage)
                          GestureDetector(
                            onTap: () {
                              showDialog<void>(
                                context: context,
                                builder: (_) => ImagePreviewDialog(
                                  imageUrl: resolvedMediaUrl,
                                  caption: msg.content.isNotEmpty
                                      ? msg.content
                                      : null,
                                ),
                              );
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                resolvedMediaUrl,
                                headers: mediaAuthHeaders(
                                  context,
                                  resolvedMediaUrl,
                                ),
                                width: 210,
                                height: 170,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  width: 210,
                                  height: 120,
                                  color: Colors.black12,
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    LucideIcons.imageOff,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (msg.content.trim().isNotEmpty)
                          Padding(
                            padding: isImage
                                ? const EdgeInsets.fromLTRB(6, 6, 6, 2)
                                : EdgeInsets.zero,
                            child: Text(
                              msg.content,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: bubbleTextColor,
                                height: 1.35,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
                    child: Text(
                      _formatTime(msg.sentAt),
                      style: TextStyle(fontSize: 10, color: textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer({
    required Color surface,
    required Color border,
    required bool isDark,
    required Color textPrimary,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                key: const ValueKey('support_chat_attach_button'),
                tooltip: 'Gửi ảnh',
                onPressed: _isSending ? null : _showAttachmentOptions,
                icon: Icon(
                  LucideIcons.imagePlus,
                  size: 21,
                  color: isDark
                      ? AppColors.brandCyan
                      : const Color(0xFF2563EB),
                ),
              ),
              Expanded(
                child: TextField(
                  key: const ValueKey('support_chat_input'),
                  controller: _composerController,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendText(),
                  style: TextStyle(fontSize: 13.5, color: textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Nhập tin nhắn hỗ trợ...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF94A3B8),
                    ),
                    filled: true,
                    fillColor: isDark
                        ? AppColors.backgroundDark
                        : const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide(color: border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: const BorderSide(
                        color: Color(0xFF2563EB),
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 42,
                height: 42,
                child: ElevatedButton(
                  key: const ValueKey('support_chat_send_button'),
                  onPressed: _isSending ? null : () => _sendText(),
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 0,
                  ),
                  child: _isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(LucideIcons.sendHorizontal, size: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
