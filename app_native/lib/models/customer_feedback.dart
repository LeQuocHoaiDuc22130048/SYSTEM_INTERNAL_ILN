class CustomerFeedbackReply {
  final String id;
  final String senderName;
  final String message;
  final List<String> channels;
  final String? emailRecipient;
  final String? emailStatus;
  final String? emailError;
  final String? zaloPhone;
  final String? zaloStatus;
  final String? zaloDeepLink;
  final String? chatStatus;
  final String createdAt;

  CustomerFeedbackReply({
    required this.id,
    required this.senderName,
    required this.message,
    required this.channels,
    this.emailRecipient,
    this.emailStatus,
    this.emailError,
    this.zaloPhone,
    this.zaloStatus,
    this.zaloDeepLink,
    this.chatStatus,
    required this.createdAt,
  });

  factory CustomerFeedbackReply.fromJson(Map<String, dynamic> json) {
    return CustomerFeedbackReply(
      id: json['id']?.toString() ?? '',
      senderName: json['senderName']?.toString() ?? 'CSKH LikeNew',
      message: json['message']?.toString() ?? '',
      channels: (json['channels'] as List?)
              ?.map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
      emailRecipient: json['emailRecipient']?.toString(),
      emailStatus: json['emailStatus']?.toString(),
      emailError: json['emailError']?.toString(),
      zaloPhone: json['zaloPhone']?.toString(),
      zaloStatus: json['zaloStatus']?.toString(),
      zaloDeepLink: json['zaloDeepLink']?.toString(),
      chatStatus: json['chatStatus']?.toString(),
      createdAt: json['createdAt']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'senderName': senderName,
      'message': message,
      'channels': channels,
      'emailRecipient': emailRecipient,
      'emailStatus': emailStatus,
      'emailError': emailError,
      'zaloPhone': zaloPhone,
      'zaloStatus': zaloStatus,
      'zaloDeepLink': zaloDeepLink,
      'chatStatus': chatStatus,
      'createdAt': createdAt,
    };
  }
}

class CustomerFeedback {
  final String id;
  final String? customerId;
  final String orderCode;
  final String customerName;
  final String? customerPhone;
  final String? customerEmail;
  final String? customerCode;
  final String? deviceModel;
  final int rating;
  final String type;
  final String typeName;
  final List<String> tags;
  final String content;
  final String status;
  final String statusName;
  final String createdAt;
  final String? reply;
  final String? replyAt;
  final String? repliedBy;
  final bool isUrgent;
  final String preferredChannel;
  final List<String> lastReplyChannels;
  final List<CustomerFeedbackReply> replies;
  final String? latestZaloDeepLink;
  final String? latestZaloMessage;

  CustomerFeedback({
    required this.id,
    this.customerId,
    required this.orderCode,
    required this.customerName,
    this.customerPhone,
    this.customerEmail,
    this.customerCode,
    this.deviceModel,
    required this.rating,
    required this.type,
    required this.typeName,
    required this.tags,
    required this.content,
    required this.status,
    required this.statusName,
    required this.createdAt,
    this.reply,
    this.replyAt,
    this.repliedBy,
    required this.isUrgent,
    this.preferredChannel = 'IN_APP_CHAT',
    this.lastReplyChannels = const [],
    this.replies = const [],
    this.latestZaloDeepLink,
    this.latestZaloMessage,
  });

  CustomerFeedback copyWith({
    String? status,
    String? statusName,
    String? reply,
    String? replyAt,
    String? repliedBy,
    String? customerEmail,
    String? preferredChannel,
    List<String>? lastReplyChannels,
    List<CustomerFeedbackReply>? replies,
    String? latestZaloDeepLink,
    String? latestZaloMessage,
  }) {
    return CustomerFeedback(
      id: id,
      customerId: customerId,
      orderCode: orderCode,
      customerName: customerName,
      customerPhone: customerPhone,
      customerEmail: customerEmail ?? this.customerEmail,
      customerCode: customerCode,
      deviceModel: deviceModel,
      rating: rating,
      type: type,
      typeName: typeName,
      tags: tags,
      content: content,
      status: status ?? this.status,
      statusName: statusName ?? this.statusName,
      createdAt: createdAt,
      reply: reply ?? this.reply,
      replyAt: replyAt ?? this.replyAt,
      repliedBy: repliedBy ?? this.repliedBy,
      isUrgent: isUrgent,
      preferredChannel: preferredChannel ?? this.preferredChannel,
      lastReplyChannels: lastReplyChannels ?? this.lastReplyChannels,
      replies: replies ?? this.replies,
      latestZaloDeepLink: latestZaloDeepLink ?? this.latestZaloDeepLink,
      latestZaloMessage: latestZaloMessage ?? this.latestZaloMessage,
    );
  }

  factory CustomerFeedback.fromJson(Map<String, dynamic> json) {
    final rawReplies = json['replies'];
    final parsedReplies = rawReplies is List
        ? rawReplies
            .whereType<Map<String, dynamic>>()
            .map(CustomerFeedbackReply.fromJson)
            .toList()
        : const <CustomerFeedbackReply>[];

    return CustomerFeedback(
      id: json['id']?.toString() ?? '',
      customerId: json['customerId']?.toString(),
      orderCode: json['orderCode']?.toString() ?? '',
      customerName: json['customerName']?.toString() ?? '',
      customerPhone: json['customerPhone']?.toString(),
      customerEmail: json['customerEmail']?.toString(),
      customerCode: json['customerCode']?.toString(),
      deviceModel: json['deviceModel']?.toString(),
      rating: json['rating'] is int
          ? json['rating'] as int
          : int.tryParse(json['rating']?.toString() ?? '5') ?? 5,
      type: json['type']?.toString() ?? 'SERVICE_QUALITY',
      typeName: json['typeName']?.toString() ?? 'Đánh giá chất lượng',
      tags: (json['tags'] as List?)?.map((e) => e.toString()).toList() ?? [],
      content: json['content']?.toString() ?? '',
      status: json['status']?.toString() ?? 'PENDING',
      statusName: json['statusName']?.toString() ?? 'Chờ tiếp nhận',
      createdAt: json['createdAt']?.toString() ?? '',
      reply: json['reply']?.toString(),
      replyAt: json['replyAt']?.toString(),
      repliedBy: json['repliedBy']?.toString(),
      isUrgent: json['isUrgent'] == true,
      preferredChannel:
          json['preferredChannel']?.toString().trim().isNotEmpty == true
              ? json['preferredChannel'].toString().trim()
              : 'IN_APP_CHAT',
      lastReplyChannels: (json['lastReplyChannels'] as List?)
              ?.map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
      replies: parsedReplies,
      latestZaloDeepLink: json['latestZaloDeepLink']?.toString(),
      latestZaloMessage: json['latestZaloMessage']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'orderCode': orderCode,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'customerEmail': customerEmail,
      'customerCode': customerCode,
      'deviceModel': deviceModel,
      'rating': rating,
      'type': type,
      'typeName': typeName,
      'tags': tags,
      'content': content,
      'status': status,
      'statusName': statusName,
      'createdAt': createdAt,
      'reply': reply,
      'replyAt': replyAt,
      'repliedBy': repliedBy,
      'isUrgent': isUrgent,
      'preferredChannel': preferredChannel,
      'lastReplyChannels': lastReplyChannels,
      'replies': replies.map((r) => r.toJson()).toList(),
      'latestZaloDeepLink': latestZaloDeepLink,
      'latestZaloMessage': latestZaloMessage,
    };
  }
}
