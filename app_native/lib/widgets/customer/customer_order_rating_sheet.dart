import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../theme/app_colors.dart';
import '../../utils/api_client.dart';
import '../../utils/auth_provider.dart';

class CustomerOrderRatingSheet extends StatefulWidget {
  const CustomerOrderRatingSheet({
    super.key,
    required this.orderCode,
    required this.deviceModel,
    this.existingRating,
    this.imagePicker,
  });

  final String orderCode;
  final String deviceModel;
  final Map<String, dynamic>? existingRating;
  final ImagePicker? imagePicker;

  @override
  State<CustomerOrderRatingSheet> createState() =>
      _CustomerOrderRatingSheetState();
}

class _CustomerOrderRatingSheetState extends State<CustomerOrderRatingSheet> {
  static const List<String> _positiveTags = [
    'Sửa chữa nhanh chóng',
    'Máy chạy rất êm & ổn định',
    'Kỹ thuật nhiệt tình',
    'Báo giá minh bạch',
    'Đóng gói & giao nhận chu đáo',
    'Tư vấn kỹ thuật chuẩn xác',
  ];

  static const List<String> _improvementTags = [
    'Thời gian sửa hơi lâu',
    'Cần cập nhật tiến độ thường xuyên hơn',
    'Cần tư vấn kỹ thuật chi tiết hơn',
    'Chi phí chưa tối ưu',
    'Cần kiểm tra lại vận hành',
  ];

  late final ImagePicker _imagePicker = widget.imagePicker ?? ImagePicker();
  final TextEditingController _commentController = TextEditingController();
  final Set<String> _selectedTags = {};
  final List<XFile> _images = [];

  int _rating = 5;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isViewMode => widget.existingRating != null;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String _ratingLabel(int rating) {
    switch (rating) {
      case 5:
        return 'Xuất sắc! Rất hài lòng';
      case 4:
        return 'Hài lòng, chất lượng tốt';
      case 3:
        return 'Bình thường / Tạm ổn';
      case 2:
        return 'Chưa đạt kỳ vọng';
      case 1:
        return 'Rất không hài lòng';
      default:
        return 'Hài lòng';
    }
  }

  Color _ratingColor(int rating) {
    if (rating >= 4) return AppColors.success;
    if (rating == 3) return const Color(0xFFD97706);
    return AppColors.error;
  }

  List<String> get _availableTags =>
      _rating >= 4 ? _positiveTags : _improvementTags;

  Future<void> _pickImage(ImageSource source) async {
    if (_images.length >= 3) return;
    try {
      final img = await _imagePicker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (img != null && mounted) {
        setState(() => _images.add(img));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Không thể chọn ảnh: $e');
      }
    }
  }

  Future<void> _submitRating() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final api = context.read<AuthProvider>().api;
    final comment = _commentController.text.trim();
    final content = comment.isNotEmpty
        ? comment
        : (_selectedTags.isNotEmpty
            ? _selectedTags.join(', ')
            : 'Đánh giá $_rating/5 sao — ${_ratingLabel(_rating)}');

    try {
      final uploadedImageUrls = <String>[];
      for (final img in _images) {
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last.toLowerCase();
        final contentType = ext == 'png'
            ? 'image/png'
            : ext == 'webp'
                ? 'image/webp'
                : 'image/jpeg';
        final uploadRes = await api.postMultipart(
          '/api/v1/customer/feedbacks/upload-image',
          fields: {},
          filename: img.name,
          bytes: bytes,
          contentType: contentType,
        );
        final dataObj = uploadRes is Map<String, dynamic>
            ? (uploadRes['data'] is Map<String, dynamic>
                ? uploadRes['data'] as Map<String, dynamic>
                : uploadRes)
            : null;
        final url = dataObj?['imageUrl']?.toString();
        if (url != null && url.isNotEmpty) {
          uploadedImageUrls.add(url);
        }
      }

      final payload = <String, dynamic>{
        'orderCode': widget.orderCode,
        'deviceModel': widget.deviceModel.isNotEmpty ? widget.deviceModel : null,
        'rating': _rating,
        'type': 'SERVICE_QUALITY',
        'typeName': 'Đánh giá chất lượng',
        'tags': _selectedTags.toList(),
        'content': content,
        'images': uploadedImageUrls,
        'isUrgent': false,
      };

      final res = await api.post('/api/v1/customer/feedbacks', body: payload);

      Map<String, dynamic> created;
      if (res is Map<String, dynamic>) {
        if (res['data'] is Map<String, dynamic>) {
          created = Map<String, dynamic>.from(res['data'] as Map<String, dynamic>);
        } else {
          created = Map<String, dynamic>.from(res);
        }
      } else {
        created = {
          ...payload,
          'status': 'PENDING',
          'statusName': 'Đã ghi nhận',
          'createdAt': DateTime.now().toIso8601String(),
        };
      }

      if (mounted) {
        Navigator.of(context).pop(created);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Không thể gửi đánh giá lúc này. Vui lòng thử lại.';
      });
    }
  }

  Widget _buildViewModeBody({
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
    required Color fieldBg,
    required Color border,
  }) {
    final existing = widget.existingRating!;
    final rawRating = existing['rating'];
    final rating = rawRating is num
        ? rawRating.toInt().clamp(1, 5)
        : int.tryParse(rawRating?.toString() ?? '')?.clamp(1, 5) ?? 5;
    final content = (existing['content'] ?? '').toString().trim();
    final reply = (existing['reply'] ?? '').toString().trim();
    final repliedBy = (existing['repliedBy'] ?? '').toString().trim();
    final rawTags = existing['tags'];
    final List<String> tags = rawTags is List
        ? rawTags
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : (rawTags is String && rawTags.trim().isNotEmpty
            ? rawTags
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList()
            : const []);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: fieldBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final filled = i < rating;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        filled ? Icons.star_rounded : Icons.star_outline_rounded,
                        size: 32,
                        color: filled
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFFCBD5E1),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                Text(
                  '$rating/5 sao — ${_ratingLabel(rating)}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _ratingColor(rating),
                  ),
                ),
              ],
            ),
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'Tiêu chí đã chọn',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: tags.map((tag) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.brandNavy.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: AppColors.brandNavy.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Text(
                    tag,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.brandCyan : AppColors.brandNavy,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          if (content.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'Nhận xét của bạn',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: fieldBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Text(
                content,
                style: TextStyle(
                  fontSize: 13,
                  color: textPrimary,
                  height: 1.45,
                ),
              ),
            ),
          ],
          if (reply.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.badgeCheck,
                        size: 14,
                        color: Color(0xFF059669),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          repliedBy.isNotEmpty
                              ? 'Phản hồi từ $repliedBy'
                              : 'Phản hồi từ LikeNew',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF065F46),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    reply,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF064E3B),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandNavy,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Đóng',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final fieldBg =
        isDark ? AppColors.backgroundDark : const Color(0xFFF8FAFC);
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        key: const ValueKey('customer_order_rating_sheet'),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.star_rounded,
                      size: 22,
                      color: Color(0xFFF59E0B),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isViewMode
                              ? 'Đánh giá đơn ${widget.orderCode}'
                              : 'Đánh giá đơn hàng',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.deviceModel.isNotEmpty
                              ? '${widget.orderCode} • ${widget.deviceModel}'
                              : widget.orderCode,
                          style: TextStyle(
                            fontSize: 12,
                            color: textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _isSubmitting ? null : () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, size: 20, color: textSecondary),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: border),
            Flexible(
              child: _isViewMode
                  ? _buildViewModeBody(
                      isDark: isDark,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      fieldBg: fieldBg,
                      border: border,
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Text(
                              'Mức độ hài lòng của bạn về đơn sửa chữa này?',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(5, (idx) {
                              final starValue = idx + 1;
                              final isFilled = starValue <= _rating;
                              return IconButton(
                                key: ValueKey('order_rating_star_$starValue'),
                                onPressed: _isSubmitting
                                    ? null
                                    : () {
                                        setState(() {
                                          final prevPositive = _rating >= 4;
                                          _rating = starValue;
                                          if (prevPositive != (_rating >= 4)) {
                                            _selectedTags.clear();
                                          }
                                        });
                                      },
                                iconSize: 36,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                constraints: const BoxConstraints(),
                                icon: Icon(
                                  isFilled
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: isFilled
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFFCBD5E1),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 6),
                          Center(
                            child: Text(
                              _ratingLabel(_rating),
                              key: const ValueKey('order_rating_sentiment_label'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _ratingColor(_rating),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Đánh giá nhanh',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _availableTags.map((tag) {
                              final selected = _selectedTags.contains(tag);
                              return FilterChip(
                                label: Text(
                                  tag,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        selected ? Colors.white : textPrimary,
                                  ),
                                ),
                                selected: selected,
                                selectedColor: isDark
                                    ? AppColors.brandBlue
                                    : AppColors.brandNavy,
                                backgroundColor: fieldBg,
                                checkmarkColor: Colors.white,
                                side: BorderSide(
                                  color: selected
                                      ? (isDark
                                          ? AppColors.brandBlue
                                          : AppColors.brandNavy)
                                      : border,
                                ),
                                onSelected: _isSubmitting
                                    ? null
                                    : (val) {
                                        setState(() {
                                          if (val) {
                                            _selectedTags.add(tag);
                                          } else {
                                            _selectedTags.remove(tag);
                                          }
                                        });
                                      },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Nhận xét thêm (tuỳ chọn)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            key: const ValueKey('order_rating_comment_input'),
                            controller: _commentController,
                            maxLines: 3,
                            style: TextStyle(color: textPrimary, fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText:
                                  'Chia sẻ thêm trải nghiệm của bạn về chất lượng sửa chữa, tiến độ hoặc thái độ kỹ thuật viên...',
                              hintStyle: TextStyle(
                                color: textSecondary,
                                fontSize: 12.5,
                              ),
                              filled: true,
                              fillColor: fieldBg,
                              contentPadding: const EdgeInsets.all(12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppColors.brandBlue,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isDark
                                      ? AppColors.brandCyan
                                      : AppColors.brandNavy,
                                  side: BorderSide(color: border),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: _isSubmitting || _images.length >= 3
                                    ? null
                                    : () => _pickImage(ImageSource.gallery),
                                icon: const Icon(LucideIcons.imagePlus, size: 15),
                                label: Text(
                                  _images.isEmpty
                                      ? 'Thêm ảnh (tối đa 3)'
                                      : 'Đã chọn ${_images.length}/3 ảnh',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (_images.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => setState(() => _images.clear()),
                                  child: const Text(
                                    'Xoá ảnh',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ],
                          ),
                            if (_errorMessage != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.error.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color:
                                        AppColors.error.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      LucideIcons.alertCircle,
                                      size: 16,
                                      color: AppColors.error,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _errorMessage!,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.error,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
            ),
            if (!_isViewMode)
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: BoxDecoration(
                  color: surface,
                  border: Border(top: BorderSide(color: border)),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      key: const ValueKey('order_rating_submit_btn'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark
                            ? AppColors.brandBlue
                            : AppColors.brandNavy,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isSubmitting ? null : _submitRating,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(LucideIcons.send, size: 16),
                      label: Text(
                        _isSubmitting
                            ? 'Đang gửi đánh giá...'
                            : 'Gửi đánh giá ($_rating ★)',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
