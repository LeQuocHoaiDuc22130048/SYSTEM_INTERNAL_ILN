import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/app_permission.dart';
import '../models/attendance.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/auth_provider.dart';
import '../utils/backend_data_provider.dart';
import '../utils/notification_provider.dart';
import 'field_work_bottom_sheet.dart';
import 'modal_top_bar.dart';

class FieldWorkRequests extends StatefulWidget {
  const FieldWorkRequests({super.key});

  /// Clears in-memory viewed cache (primarily used by tests).
  @visibleForTesting
  static void resetSessionViewedCache() {
    _FieldWorkRequestsState._sessionViewedKeys.clear();
  }

  @override
  State<FieldWorkRequests> createState() => _FieldWorkRequestsState();
}

class _FieldWorkRequestsState extends State<FieldWorkRequests> {
  static const _storage = FlutterSecureStorage();
  static final Set<String> _sessionViewedKeys = <String>{};

  late Future<List<FieldWorkDay>> _requests;
  bool _busy = false;
  int _revision = -1;
  String _notificationId = '';
  DateTime _month = DateTime.now();
  String? _loadedStorageUserId;
  final Set<String> _expandedIds = <String>{};
  final Set<String> _viewedKeys = <String>{..._sessionViewedKeys};

  static String _requestKey(FieldWorkDay day) => '${day.id}:v${day.version}';

  static String _storageKeyForUser(String userId) =>
      'field_work_viewed_keys_$userId';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<AuthProvider>();
    final userId = auth.currentUser?.id ?? 'default';
    if (_loadedStorageUserId != userId) {
      _loadedStorageUserId = userId;
      unawaited(_restoreViewedKeys(userId));
    }

    final revision = context.watch<BackendDataProvider>().fieldWorkRevision;
    final notifications = context.watch<NotificationProvider>().notifications;
    final latest =
        notifications.where((n) => n.refType == 'FIELD_WORK').firstOrNull?.id ??
        '';
    if (_revision != revision || _notificationId != latest) {
      _notificationId = latest;
      _revision = revision;
      _requests = _load();
    }
  }

  Future<void> _restoreViewedKeys(String userId) async {
    try {
      final raw = await _storage.read(key: _storageKeyForUser(userId));
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final restored = decoded.map((e) => e.toString()).toSet();
        _sessionViewedKeys.addAll(restored);
        if (mounted) {
          setState(() {
            _viewedKeys.addAll(restored);
          });
        }
      }
    } catch (_) {
      // Ignore secure storage unavailability in tests or restricted sandboxes.
    }
  }

  Future<void> _persistViewedKeys() async {
    final userId = _loadedStorageUserId;
    if (userId == null) return;
    try {
      final bounded = _viewedKeys.length > 200
          ? _viewedKeys.skip(_viewedKeys.length - 200).toList()
          : _viewedKeys.toList();
      await _storage.write(
        key: _storageKeyForUser(userId),
        value: jsonEncode(bounded),
      );
    } catch (_) {
      // Ignore secure storage write errors gracefully.
    }
  }

  bool _isViewed(FieldWorkDay day, Set<String> readNotificationRefIds) {
    if (day.status != 'PENDING') return true;
    final key = _requestKey(day);
    if (_viewedKeys.contains(key)) return true;
    if (readNotificationRefIds.contains(day.id)) return true;
    return false;
  }

  void _markAsViewed(FieldWorkDay day) {
    final key = _requestKey(day);
    if (_viewedKeys.contains(key)) return;
    setState(() {
      _viewedKeys.add(key);
      _sessionViewedKeys.add(key);
    });
    unawaited(_persistViewedKeys());
  }

  void _markAllAsViewed(List<FieldWorkDay> days) {
    final newKeys = days
        .where((d) => d.status == 'PENDING')
        .map(_requestKey)
        .where((k) => !_viewedKeys.contains(k))
        .toList();
    if (newKeys.isEmpty) return;
    setState(() {
      _viewedKeys.addAll(newKeys);
      _sessionViewedKeys.addAll(newKeys);
    });
    unawaited(_persistViewedKeys());
  }

  Future<List<FieldWorkDay>> _load() {
    final backend = context.read<BackendDataProvider>();
    final auth = context.read<AuthProvider>();
    if (!auth.isAdminOrAbove && !auth.can(AppPermission.saveFieldWork)) {
      return Future.value([]);
    }
    return auth.isAdminOrAbove
        ? backend.getPendingFieldWork()
        : backend.getFieldWorkDays(
            from: DateTime(_month.year, _month.month),
            to: DateTime(_month.year, _month.month + 1, 0),
          );
  }

  void _refresh() {
    final next = _load();
    final currentRevision = context.read<BackendDataProvider>().fieldWorkRevision;
    setState(() {
      _revision = currentRevision;
      _requests = next;
    });
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String? _formatSubmittedTime(FieldWorkDay day) {
    final ts = day.updatedAt ?? day.createdAt;
    if (ts == null) return null;
    final local = ts.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _initialsOf(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'NV';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts[parts.length - 2].characters.first +
            parts.last.characters.first)
        .toUpperCase();
  }

  bool _isLongNote(String note) {
    final trimmed = note.trim();
    return trimmed.length > 90 || '\n'.allMatches(trimmed).length >= 2;
  }

  Future<void> _openDetailSheet(
    FieldWorkDay day, {
    required bool canReview,
    required bool isOwnRequest,
  }) async {
    _markAsViewed(day);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusStyle = _FieldWorkStatusStyle.of(day.status, isDark: isDark);
    final employeeLabel = day.employeeName?.trim().isNotEmpty == true
        ? day.employeeName!.trim()
        : day.employeeId;
    final submittedTime = _formatSubmittedTime(day);

    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ModalTopBar(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Chi tiết đi công trình',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight,
                        ),
                      ),
                    ),
                    _StatusPillBadge(style: statusStyle),
                    const SizedBox(width: 4),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: const Icon(LucideIcons.x, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.surfaceSubtleDark
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? AppColors.borderDark
                          : AppColors.borderLight,
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: isDark
                            ? AppColors.brandBlue.withValues(alpha: 0.25)
                            : const Color(0xFFE8F2FF),
                        child: Text(
                          _initialsOf(employeeLabel),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? const Color(0xFF93C5FD)
                                : const Color(0xFF0056B3),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$employeeLabel${isOwnRequest ? ' (bạn)' : ''}',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimaryLight,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.calendarDays,
                                  size: 13,
                                  color: isDark
                                      ? AppColors.textSecondaryDark
                                      : AppColors.textSecondaryLight,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  submittedTime != null
                                      ? '${_formatDate(day.workDate)} • Gửi lúc $submittedTime'
                                      : _formatDate(day.workDate),
                                  style: AppTypography.metric(
                                    fontSize: 12,
                                    color: isDark
                                        ? AppColors.textSecondaryDark
                                        : AppColors.textSecondaryLight,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Địa điểm & nội dung công việc',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: SingleChildScrollView(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.surfaceSubtleDark
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? AppColors.borderDark
                              : AppColors.borderLight,
                        ),
                      ),
                      child: Text(
                        day.note.trim().isNotEmpty
                            ? day.note.trim()
                            : 'Không có mô tả chi tiết.',
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight,
                        ),
                      ),
                    ),
                  ),
                ),
                if (canReview) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _RejectActionButton(
                          isDark: isDark,
                          enabled: !_busy,
                          onPressed: () => Navigator.pop(sheetCtx, 'reject'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ApproveActionButton(
                          enabled: !_busy,
                          onPressed: () => Navigator.pop(sheetCtx, 'approve'),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => Navigator.pop(sheetCtx, 'edit'),
                      icon: const Icon(LucideIcons.pencil, size: 15),
                      label: const Text('Sửa / Hủy yêu cầu'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;
    if (action == 'approve') {
      await _review(day, true);
    } else if (action == 'reject') {
      await _review(day, false);
    } else if (action == 'edit') {
      await _edit(day);
    }
  }

  Future<void> _review(FieldWorkDay day, bool approve) async {
    _markAsViewed(day);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: approve
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFFEE2E2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                approve ? Icons.check_circle_rounded : Icons.cancel_rounded,
                size: 19,
                color: approve
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFDC2626),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                approve ? 'Chấp nhận đi công trình?' : 'Từ chối yêu cầu?',
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.surfaceSubtleDark
                : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nhân viên: ${day.employeeName ?? day.employeeId}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Ngày: ${_formatDate(day.workDate)}',
                style: AppTypography.metric(fontSize: 12.5),
              ),
              const SizedBox(height: 6),
              Text(
                'Nội dung: ${day.note}',
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.35),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: approve
                  ? const Color(0xFF16A34A)
                  : const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      () => context.read<BackendDataProvider>().reviewFieldWork(
        day.id,
        approve,
        day.version,
      ),
      successMessage: approve
          ? 'Đã chấp nhận yêu cầu đi công trình'
          : 'Đã từ chối yêu cầu đi công trình',
    );
  }

  Future<void> _run(
    Future<void> Function() action, {
    String successMessage = 'Đã cập nhật yêu cầu',
  }) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(successMessage),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } on Exception catch (e) {
      if (mounted) {
        final message = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(FieldWorkDay day) async {
    final dateStr =
        '${day.workDate.year.toString().padLeft(4, '0')}-${day.workDate.month.toString().padLeft(2, '0')}-${day.workDate.day.toString().padLeft(2, '0')}';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showFieldWorkBottomSheet(
      context,
      dateStr: dateStr,
      initialNote: day.note,
      isExisting: true,
      isDark: isDark,
    );
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final admin = auth.isAdminOrAbove;
    if (!admin && !auth.can(AppPermission.saveFieldWork)) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notifications = context.watch<NotificationProvider>().notifications;
    final readFieldWorkRefIds = notifications
        .where((n) => n.refType == 'FIELD_WORK' && n.isRead && n.refId != null)
        .map((n) => n.refId!)
        .toSet();

    return FutureBuilder<List<FieldWorkDay>>(
      future: _requests,
      builder: (context, snapshot) {
        final days = snapshot.data ?? const <FieldWorkDay>[];
        final newCount = admin
            ? days
                  .where((d) => !_isViewed(d, readFieldWorkRefIds))
                  .length
            : 0;

        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.03),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Section Header with live Pending & New counters ──
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(
                          alpha: isDark ? 0.2 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        LucideIcons.briefcase,
                        color: Color(0xFFD97706),
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  admin
                                      ? 'Duyệt đi công trình'
                                      : 'Báo cáo công trình',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? AppColors.textPrimaryDark
                                        : AppColors.textPrimaryLight,
                                  ),
                                ),
                              ),
                              if (admin && newCount > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  key: const ValueKey('field-work-new-count'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$newCount mới',
                                    style: AppTypography.metric(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (admin &&
                              snapshot.connectionState ==
                                  ConnectionState.done &&
                              days.isNotEmpty)
                            Text(
                              '${days.length} yêu cầu đang chờ xử lý',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (admin && newCount > 1)
                      Tooltip(
                        message: 'Đánh dấu tất cả đã xem',
                        child: InkWell(
                          key: const ValueKey('field-work-mark-all-viewed'),
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _markAllAsViewed(days),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Icon(
                              LucideIcons.checkCheck,
                              size: 17,
                              color: isDark
                                  ? const Color(0xFF93C5FD)
                                  : AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    IconButton(
                      tooltip: 'Tải lại',
                      visualDensity: VisualDensity.compact,
                      onPressed: _busy ? null : _refresh,
                      icon: Icon(
                        LucideIcons.refreshCw,
                        size: 16,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),

                if (!admin)
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                          ),
                          onPressed: _busy
                              ? null
                              : () async {
                                  final date = await showDatePicker(
                                    context: context,
                                    initialDate: _month,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime.now(),
                                  );
                                  if (date != null && mounted) {
                                    _month = date;
                                    _refresh();
                                  }
                                },
                          icon: const Icon(LucideIcons.calendarDays, size: 15),
                          label: Text(
                            'Tháng ${_month.month}/${_month.year}',
                            style: AppTypography.metric(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFD97706),
                            side: const BorderSide(color: Color(0xFFFDE68A)),
                            backgroundColor: isDark
                                ? const Color(0xFFD97706).withValues(alpha: 0.16)
                                : const Color(0xFFFEF3C7),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () async {
                            await showFieldWorkBottomSheet(
                              context,
                              isDark: isDark,
                            );
                            if (mounted) _refresh();
                          },
                          icon: const Icon(LucideIcons.plus, size: 14),
                          label: const Text(
                            'Báo công trình',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 10),

                // ── Content State ──
                if (snapshot.connectionState != ConnectionState.done)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(minHeight: 3),
                  )
                else if (snapshot.hasError)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Không tải được yêu cầu: ${snapshot.error}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.error,
                      ),
                    ),
                  )
                else if (days.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.surfaceSubtleDark
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.inbox,
                          size: 16,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondaryLight,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Không có yêu cầu.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: [
                      for (var i = 0; i < days.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        _buildRequestCard(
                          day: days[i],
                          admin: admin,
                          isDark: isDark,
                          currentUserId: auth.currentUser?.id,
                          isViewed: _isViewed(days[i], readFieldWorkRefIds),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRequestCard({
    required FieldWorkDay day,
    required bool admin,
    required bool isDark,
    required String? currentUserId,
    required bool isViewed,
  }) {
    final isOwnRequest =
        currentUserId != null &&
        currentUserId.isNotEmpty &&
        day.employeeId == currentUserId;
    final canReview = admin && !isOwnRequest && day.status == 'PENDING';
    final isNew = admin && !isViewed && day.status == 'PENDING';
    final isExpanded = _expandedIds.contains(day.id);
    final isLong = _isLongNote(day.note);
    final statusStyle = _FieldWorkStatusStyle.of(day.status, isDark: isDark);
    final employeeLabel = day.employeeName?.trim().isNotEmpty == true
        ? day.employeeName!.trim()
        : day.employeeId;
    final submittedTime = _formatSubmittedTime(day);

    final cardBg = isNew
        ? (isDark ? const Color(0xFF15253E) : const Color(0xFFF4F8FF))
        : (isDark ? AppColors.surfaceSubtleDark : const Color(0xFFFAFBFD));
    final borderColor = isNew
        ? (isDark
              ? AppColors.brandBlue.withValues(alpha: 0.65)
              : const Color(0xFFBFDBFE))
        : (isDark ? AppColors.borderDark : AppColors.borderLight);
    final primaryText = isDark
        ? AppColors.textPrimaryDark
        : AppColors.textPrimaryLight;
    final secondaryText = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;

    return Material(
      key: ValueKey('field-work-card-${day.id}'),
      color: cardBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openDetailSheet(
          day,
          canReview: canReview,
          isOwnRequest: isOwnRequest,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: isNew ? 1.2 : 1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Left blue unread indicator strip for new requests
                  if (isNew)
                    Container(
                      key: ValueKey('field-work-unread-bar-${day.id}'),
                      width: 3.5,
                      color: AppColors.primary,
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Row 1: Employee + Date + New/Seen + Status Pill ──
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (admin) ...[
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: isNew
                                        ? (isDark
                                              ? AppColors.primary.withValues(
                                                  alpha: 0.28,
                                                )
                                              : const Color(0xFFDBEAFE))
                                        : (isDark
                                              ? AppColors.surfaceDark
                                              : const Color(0xFFEFF3F8)),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      _initialsOf(employeeLabel),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: isNew
                                            ? (isDark
                                                  ? const Color(0xFF93C5FD)
                                                  : const Color(0xFF0056B3))
                                            : secondaryText,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 9),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        if (isNew) ...[
                                          Container(
                                            key: ValueKey(
                                              'field-work-unread-dot-${day.id}',
                                            ),
                                            width: 7,
                                            height: 7,
                                            margin: const EdgeInsets.only(
                                              right: 5,
                                            ),
                                            decoration: const BoxDecoration(
                                              color: AppColors.primary,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ],
                                        Expanded(
                                          child: Text(
                                            admin
                                                ? '$employeeLabel${isOwnRequest ? ' (bạn)' : ''}'
                                                : _formatDate(day.workDate),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: isNew
                                                  ? FontWeight.w800
                                                  : FontWeight.w700,
                                              color: primaryText,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2.5),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        if (admin)
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.calendarDays,
                                                size: 12,
                                                color: secondaryText,
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  submittedTime != null
                                                      ? '${_formatDate(day.workDate)} • $submittedTime'
                                                      : _formatDate(
                                                          day.workDate,
                                                        ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTypography.metric(
                                                    fontSize: 11.5,
                                                    color: secondaryText,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        if (admin &&
                                            day.status == 'PENDING')
                                          isNew
                                              ? Container(
                                                  key: ValueKey(
                                                    'field-work-new-badge-${day.id}',
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 1.5,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.primary,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          999,
                                                        ),
                                                  ),
                                                  child: const Text(
                                                    'Mới',
                                                    style: TextStyle(
                                                      fontSize: 9.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                )
                                              : Row(
                                                  key: ValueKey(
                                                    'field-work-seen-badge-${day.id}',
                                                  ),
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      LucideIcons.eye,
                                                      size: 11.5,
                                                      color: secondaryText,
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      'Đã xem',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color: secondaryText,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              _StatusPillBadge(style: statusStyle),
                            ],
                          ),

                          const SizedBox(height: 10),

                          // ── Row 2: Compact 2-line Request Note Box + Expand Toggle ──
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.surfaceDark.withValues(
                                      alpha: 0.72,
                                    )
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.borderDark.withValues(
                                        alpha: 0.7,
                                      )
                                    : const Color(0xFFE9EEF5),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  day.note.trim().isNotEmpty
                                      ? day.note.trim()
                                      : 'Không có mô tả chi tiết.',
                                  maxLines: isExpanded ? null : 2,
                                  overflow: isExpanded
                                      ? TextOverflow.visible
                                      : TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: primaryText,
                                  ),
                                ),
                                if (isLong) ...[
                                  const SizedBox(height: 4),
                                  GestureDetector(
                                    key: ValueKey(
                                      'field-work-toggle-note-${day.id}',
                                    ),
                                    onTap: () {
                                      _markAsViewed(day);
                                      setState(() {
                                        if (isExpanded) {
                                          _expandedIds.remove(day.id);
                                        } else {
                                          _expandedIds.add(day.id);
                                        }
                                      });
                                    },
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          isExpanded ? 'Thu gọn' : 'Xem thêm',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? const Color(0xFF93C5FD)
                                                : AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        Icon(
                                          isExpanded
                                              ? LucideIcons.chevronUp
                                              : LucideIcons.chevronDown,
                                          size: 13,
                                          color: isDark
                                              ? const Color(0xFF93C5FD)
                                              : AppColors.primary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          const SizedBox(height: 10),

                          // ── Row 3: Prominent Action Buttons ──
                          if (canReview)
                            Row(
                              children: [
                                Expanded(
                                  child: _RejectActionButton(
                                    key: ValueKey(
                                      'field-work-reject-${day.id}',
                                    ),
                                    isDark: isDark,
                                    enabled: !_busy,
                                    onPressed: () => _review(day, false),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _ApproveActionButton(
                                    key: ValueKey(
                                      'field-work-approve-${day.id}',
                                    ),
                                    enabled: !_busy,
                                    onPressed: () => _review(day, true),
                                  ),
                                ),
                              ],
                            )
                          else
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                key: ValueKey('field-work-edit-${day.id}'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isDark
                                      ? AppColors.textPrimaryDark
                                      : AppColors.brandNavy,
                                  side: BorderSide(
                                    color: isDark
                                        ? AppColors.borderDark
                                        : AppColors.borderLight,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: _busy ? null : () => _edit(day),
                                icon: const Icon(LucideIcons.pencil, size: 13.5),
                                label: const Text(
                                  'Sửa / Hủy yêu cầu',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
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
        ),
      ),
    );
  }
}

class _FieldWorkStatusStyle {
  const _FieldWorkStatusStyle({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;

  static _FieldWorkStatusStyle of(String status, {required bool isDark}) {
    switch (status) {
      case 'APPROVED':
        return _FieldWorkStatusStyle(
          label: 'Đã chấp nhận',
          icon: Icons.check_circle_rounded,
          background: isDark
              ? const Color(0xFF16A34A).withValues(alpha: 0.22)
              : const Color(0xFFDCFCE7),
          foreground: isDark
              ? const Color(0xFF86EFAC)
              : const Color(0xFF166534),
        );
      case 'REJECTED':
        return _FieldWorkStatusStyle(
          label: 'Đã từ chối',
          icon: Icons.cancel_rounded,
          background: isDark
              ? const Color(0xFFDC2626).withValues(alpha: 0.22)
              : const Color(0xFFFEE2E2),
          foreground: isDark
              ? const Color(0xFFFCA5A5)
              : const Color(0xFF991B1B),
        );
      case 'PENDING':
      default:
        return _FieldWorkStatusStyle(
          label: status == 'PENDING' ? 'Chờ duyệt' : status,
          icon: Icons.access_time_filled_rounded,
          background: isDark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.22)
              : const Color(0xFFFEF3C7),
          foreground: isDark
              ? const Color(0xFFFCD34D)
              : const Color(0xFF92400E),
        );
    }
  }
}

class _StatusPillBadge extends StatelessWidget {
  const _StatusPillBadge({required this.style});

  final _FieldWorkStatusStyle style;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 13, color: style.foreground),
          const SizedBox(width: 4),
          Text(
            style.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: style.foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class _ApproveActionButton extends StatelessWidget {
  const _ApproveActionButton({
    super.key,
    required this.enabled,
    required this.onPressed,
  });

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF16A34A),
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        elevation: 0,
      ),
      child: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_rounded, size: 17),
            SizedBox(width: 5),
            Text(
              'Chấp nhận',
              maxLines: 1,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _RejectActionButton extends StatelessWidget {
  const _RejectActionButton({
    super.key,
    required this.isDark,
    required this.enabled,
    required this.onPressed,
  });

  final bool isDark;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fg = isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
    final bg = isDark
        ? const Color(0xFFDC2626).withValues(alpha: 0.14)
        : const Color(0xFFFEF2F2);
    final border = isDark
        ? const Color(0xFFDC2626).withValues(alpha: 0.45)
        : const Color(0xFFFECACA);

    return OutlinedButton(
      onPressed: enabled ? onPressed : null,
      style: OutlinedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        side: BorderSide(color: border, width: 1.2),
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      child: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.close_rounded, size: 17),
            SizedBox(width: 5),
            Text(
              'Từ chối',
              maxLines: 1,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
