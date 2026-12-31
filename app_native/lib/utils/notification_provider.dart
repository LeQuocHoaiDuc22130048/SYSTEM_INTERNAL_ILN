import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

import '../models/app_notification.dart';
import '../models/app_permission.dart';
import 'api_client.dart';
import 'auth_provider.dart';

class NotificationProvider extends ChangeNotifier {
  final ApiClient api;

  NotificationProvider({required this.api});

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  List<AppNotification> notifications = [];
  int unreadCount = 0;
  bool isLoading = false;
  bool firebaseReady = false;
  String? error;

  AuthProvider? _auth;
  Timer? _pollTimer;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSub;
  StreamSubscription<String>? _tokenRefreshSub;
  StompClient? _stompClient;
  bool _localNotificationsReady = false;
  String? _lastUploadedToken;
  bool _firebaseInitializing = false;
  bool _deviceTokenSyncing = false;
  bool _suppressTokenUpload = false;
  String? _lastSyncToken;

  AppNotification? _updateNotification;
  AppNotification? pendingNotificationClick;

  final StreamController<Map<String, dynamic>> _messageStreamController =
      StreamController<Map<String, dynamic>>.broadcast();

  final StreamController<AppNotification> _clickStreamController =
      StreamController<AppNotification>.broadcast();

  Stream<Map<String, dynamic>> get messageStream =>
      _messageStreamController.stream;

  final _conversationEvents =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get conversationEventStream =>
      _conversationEvents.stream;
  String? _watchedConversationId;
  StompUnsubscribe? _unsubscribeConversation;

  void watchConversationEvents(String? id) {
    if (_watchedConversationId == id) return;
    _unsubscribeConversation?.call();
    _unsubscribeConversation = null;
    _watchedConversationId = id;
    _subscribeConversationEvents();
  }

  void _subscribeConversationEvents() {
    final id = _watchedConversationId;
    if (id == null || _stompClient?.connected != true) return;
    _unsubscribeConversation = _stompClient!.subscribe(
      destination: '/topic/conversation/$id/events',
      callback: (frame) {
        if (!apiHasToken ||
            _suppressTokenUpload ||
            _watchedConversationId != id) {
          return;
        }
        try {
          final decoded = jsonDecode(frame.body ?? '');
          if (decoded is Map<String, dynamic>) _conversationEvents.add(decoded);
        } catch (e) {
          _log('Conversation event parse failed: $e');
        }
      },
    );
  }

  Stream<AppNotification> get notificationClickStream =>
      _clickStreamController.stream;

  void clickNotification(AppNotification notification) {
    _log(
      'Notification clicked: id=${notification.id}, type=${notification.type}',
    );
    pendingNotificationClick = notification;
    _clickStreamController.add(notification);
    notifyListeners();
  }

  AppNotification _parseNotificationFromPayload(
    Map<String, dynamic> data, {
    String? defaultTitle,
    String? defaultBody,
  }) {
    return AppNotification(
      id: data['notificationId']?.toString() ?? data['id']?.toString() ?? '',
      recipientId: data['recipientId']?.toString() ?? '',
      type: data['type']?.toString() ?? '',
      title: data['title']?.toString() ?? defaultTitle ?? '',
      body: data['body']?.toString() ?? defaultBody ?? '',
      refType: data['refType']?.toString(),
      refId: data['refId']?.toString(),
      isRead: false,
    );
  }

  Future<void> initializeFirebase() async {
    if (_firebaseInitializing || firebaseReady) return;
    _firebaseInitializing = true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp().timeout(const Duration(seconds: 5));
      }

      firebaseReady = true;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await FirebaseMessaging.instance
            .setForegroundNotificationPresentationOptions(
              alert: true,
              badge: true,
              sound: true,
            );
      }
      await _initializeLocalNotifications();
      _foregroundSub ??= FirebaseMessaging.onMessage.listen(
        _handleForegroundMessage,
      );
      _onMessageOpenedAppSub ??= FirebaseMessaging.onMessageOpenedApp.listen((
        RemoteMessage message,
      ) {
        if (!apiHasToken) return;
        _log('FCM onMessageOpenedApp triggered');
        final notification = _parseNotificationFromPayload(
          message.data,
          defaultTitle: message.notification?.title,
          defaultBody: message.notification?.body,
        );
        clickNotification(notification);
      });

      final initialMessage = await FirebaseMessaging.instance
          .getInitialMessage();
      if (initialMessage != null && apiHasToken) {
        _log('FCM getInitialMessage triggered');
        final notification = _parseNotificationFromPayload(
          initialMessage.data,
          defaultTitle: initialMessage.notification?.title,
          defaultBody: initialMessage.notification?.body,
        );
        clickNotification(notification);
      }

      _tokenRefreshSub ??= FirebaseMessaging.instance.onTokenRefresh.listen(
        (token) => _uploadDeviceToken(token),
      );
    } catch (e) {
      firebaseReady = false;
      _log('Firebase init skipped or timed out: $e');
    } finally {
      _firebaseInitializing = false;
    }
  }

  Future<void> showLocalNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_localNotificationsReady || kIsWeb) return;
    try {
      await _localNotifications.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'system_inverter_notifications',
            'System Inverter Notifications',
            channelDescription: 'In-app and push notifications',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: payload,
      );
    } catch (e) {
      _log('Failed to show local notification: $e');
    }
  }

  void setUpdateNotification({
    required String latestVersion,
    required String changelog,
  }) {
    _updateNotification = AppNotification(
      id: 'app_update_notification',
      recipientId: '',
      type: 'APP_UPDATE',
      title: 'Có bản cập nhật mới (v$latestVersion)',
      body: changelog.isNotEmpty
          ? changelog.replaceAll('\\n', '\n')
          : 'Sửa lỗi và cải thiện hiệu năng.',
      isRead: false,
      createdAt: DateTime.now(),
    );
    // Insert or update in list
    notifications.removeWhere((n) => n.id == 'app_update_notification');
    notifications.insert(0, _updateNotification!);
    unreadCount = notifications.where((item) => !item.isRead).length;
    notifyListeners();
  }

  void clearUpdateNotification() {
    if (_updateNotification != null) {
      _updateNotification = null;
      notifications.removeWhere((n) => n.id == 'app_update_notification');
      unreadCount = notifications.where((item) => !item.isRead).length;
      notifyListeners();
    }
  }

  void bindAuth(AuthProvider auth) {
    _auth = auth;
    Future.microtask(_syncForAuthState);
  }

  Future<void> loadNotifications({bool notify = true}) async {
    if (!apiHasToken) return;
    isLoading = true;
    error = null;
    if (notify) notifyListeners();

    try {
      final data = await api.get(
        '/api/v1/notifications',
        queryParameters: {'size': 50},
      );
      notifications = _content(data).map(AppNotification.fromJson).toList();
      if (_updateNotification != null) {
        notifications.removeWhere((n) => n.id == 'app_update_notification');
        notifications.insert(0, _updateNotification!);
      }
      unreadCount = notifications.where((item) => !item.isRead).length;
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Không thể tải thông báo.';
    } finally {
      isLoading = false;
      if (notify) notifyListeners();
    }
  }

  Future<void> loadUnreadCount({bool notify = true}) async {
    if (!apiHasToken) return;

    try {
      final data = await api.get('/api/v1/notifications/unread-count');
      if (data is Map<String, dynamic>) {
        unreadCount = int.tryParse(data['unreadCount']?.toString() ?? '') ?? 0;
        if (notify) notifyListeners();
      }
    } catch (_) {
      // Badge refresh failure should not disturb the rest of the app.
    }
  }

  Future<void> markAsRead(AppNotification notification) async {
    if (notification.isRead) return;

    if (notification.id == 'app_update_notification') {
      if (_updateNotification != null) {
        _updateNotification = _updateNotification!.copyWith(isRead: true);
        notifications = notifications
            .map(
              (item) => item.id == notification.id
                  ? item.copyWith(isRead: true)
                  : item,
            )
            .toList();
        unreadCount = notifications.where((item) => !item.isRead).length;
        notifyListeners();
      }
      return;
    }

    if (!apiHasToken) return;

    await api.put('/api/v1/notifications/${notification.id}/read');
    notifications = notifications
        .map(
          (item) =>
              item.id == notification.id ? item.copyWith(isRead: true) : item,
        )
        .toList();
    unreadCount = notifications.where((item) => !item.isRead).length;
    notifyListeners();
  }

  Future<void> markAllAsRead() async {
    if (unreadCount == 0) return;

    if (apiHasToken) {
      await api.put('/api/v1/notifications/read-all');
    }

    if (_updateNotification != null) {
      _updateNotification = _updateNotification!.copyWith(isRead: true);
    }

    notifications = notifications
        .map((item) => item.copyWith(isRead: true))
        .toList();
    unreadCount = 0;
    notifyListeners();
  }

  bool get apiHasToken => api.accessToken != null;

  void _syncForAuthState() {
    final token = api.accessToken;
    if (_auth?.isAuthenticated == true && token != null) {
      if (token == _lastSyncToken) return;
      _lastSyncToken = token;
      _suppressTokenUpload = false;

      Future.delayed(const Duration(milliseconds: 1500), () {
        if (_auth?.isAuthenticated == true && apiHasToken) {
          initializeFirebase().then((_) => _syncDeviceToken());
        }
      });
      loadUnreadCount();
      loadNotifications(notify: false).then((_) => notifyListeners());
      _connectRealtime();
      _pollTimer ??= Timer.periodic(
        const Duration(seconds: 30),
        (_) => loadUnreadCount(),
      );
    } else {
      _lastSyncToken = null;
      _disconnectRealtime();
      _pollTimer?.cancel();
      _pollTimer = null;
      _lastUploadedToken = null;
      notifications = [];
      unreadCount = 0;
      error = null;
      notifyListeners();
    }
  }

  Future<void> prepareForLogout() async {
    _suppressTokenUpload = true;
    _disconnectRealtime();
    _pollTimer?.cancel();
    _pollTimer = null;

    if (apiHasToken) {
      try {
        await api.delete('/api/v1/notifications/device-token');
      } catch (e) {
        _log('Device token unregister failed: $e');
      }
    }

    if (firebaseReady && !kIsWeb) {
      try {
        await FirebaseMessaging.instance.deleteToken();
      } catch (e) {
        _log('Firebase token delete failed: $e');
      }
    }

    _lastUploadedToken = null;
    notifications = [];
    unreadCount = 0;
    error = null;
    notifyListeners();
  }

  bool get _canSubscribeNotifications {
    final auth = _auth;
    if (auth == null || !auth.isAuthenticated) return false;
    return auth.isCustomer || auth.can(AppPermission.viewNotifications);
  }

  bool get _canSubscribeMessages {
    final auth = _auth;
    if (auth == null || !auth.isAuthenticated) return false;
    return auth.isCustomer || auth.can(AppPermission.useMessages);
  }

  void _connectRealtime() {
    if (!apiHasToken || _stompClient != null) return;
    if (!_canSubscribeNotifications && !_canSubscribeMessages) return;

    final token = api.accessToken;
    if (token == null) return;

    final headers = {'Authorization': 'Bearer $token'};
    final url = '${api.activeBaseUrl}/ws';

    _stompClient = StompClient(
      config: StompConfig.sockJS(
        url: url,
        stompConnectHeaders: headers,
        webSocketConnectHeaders: headers,
        reconnectDelay: const Duration(seconds: 5),
        onConnect: _onRealtimeConnected,
        onWebSocketError: (error) => _log('WebSocket error: $error'),
        onStompError: (frame) => _log('STOMP error: ${frame.body}'),
      ),
    )..activate();
  }

  void _onRealtimeConnected(StompFrame frame) {
    _unsubscribeConversation = null;
    if (_canSubscribeMessages) {
      _subscribeConversationEvents();
    }
    if (_canSubscribeNotifications) {
      _stompClient?.subscribe(
        destination: '/user/queue/notifications',
        callback: (frame) {
          if (!apiHasToken || _suppressTokenUpload) return;
          final body = frame.body;
          if (body == null || body.isEmpty) return;

          try {
            final decoded = jsonDecode(body);
            if (decoded is! Map<String, dynamic>) return;

            final notification = AppNotification.fromJson(decoded);
            notifications = [
              notification,
              ...notifications.where((item) => item.id != notification.id),
            ];
            unreadCount = notifications.where((item) => !item.isRead).length;
            notifyListeners();
          } catch (e) {
            _log('Realtime notification parse failed: $e');
          }
        },
      );
    }

    if (_canSubscribeMessages) {
      _stompClient?.subscribe(
        destination: '/user/queue/messages',
        callback: (frame) {
          if (!apiHasToken || _suppressTokenUpload) return;
          final body = frame.body;
          if (body == null || body.isEmpty) return;

          try {
            final decoded = jsonDecode(body);
            if (decoded is Map<String, dynamic>) {
              _messageStreamController.add(decoded);
            }
          } catch (e) {
            _log('Realtime message parse failed: $e');
          }
        },
      );
    }
  }

  void _disconnectRealtime() {
    _unsubscribeConversation = null;
    _stompClient?.deactivate();
    _stompClient = null;
  }

  Future<void> _syncDeviceToken() async {
    if (!firebaseReady ||
        !apiHasToken ||
        kIsWeb ||
        _deviceTokenSyncing ||
        _suppressTokenUpload) {
      return;
    }
    _deviceTokenSyncing = true;
    try {
      final settings = await FirebaseMessaging.instance
          .requestPermission(
            alert: true,
            badge: true,
            sound: true,
            provisional: false,
          )
          .timeout(const Duration(seconds: 5));
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        String? apnsToken = await FirebaseMessaging.instance.getAPNSToken();
        if (apnsToken == null) {
          await Future.delayed(const Duration(milliseconds: 1500));
          apnsToken = await FirebaseMessaging.instance.getAPNSToken();
        }
        if (apnsToken == null) {
          _log('APNs token is not ready yet; token sync will retry later');
          return;
        }
      }

      final token = await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 5),
      );
      if (token != null) await _uploadDeviceToken(token);
    } catch (e) {
      _log('Device token sync failed or timed out: $e');
    } finally {
      _deviceTokenSyncing = false;
    }
  }

  Future<void> _uploadDeviceToken(String token, {int retryCount = 0}) async {
    if (!apiHasToken || _suppressTokenUpload || token == _lastUploadedToken) {
      return;
    }

    try {
      await api.put(
        '/api/v1/notifications/device-token',
        body: {'deviceToken': token},
        timeout: const Duration(seconds: 20),
      );
      _lastUploadedToken = token;
      _log('Device token uploaded successfully');
    } catch (e) {
      _log('Device token upload failed (attempt ${retryCount + 1}): $e');
      if (retryCount < 2 && apiHasToken && !_suppressTokenUpload) {
        Future.delayed(Duration(seconds: 3 * (retryCount + 1)), () {
          if (token != _lastUploadedToken &&
              apiHasToken &&
              !_suppressTokenUpload) {
            _uploadDeviceToken(token, retryCount: retryCount + 1);
          }
        });
      }
    }
  }

  Future<void> _initializeLocalNotifications() async {
    if (_localNotificationsReady || kIsWeb) return;

    try {
      const android = AndroidInitializationSettings('@mipmap/launcher_icon');
      const darwin = DarwinInitializationSettings();
      const settings = InitializationSettings(android: android, iOS: darwin);
      await _localNotifications
          .initialize(
            settings,
            onDidReceiveNotificationResponse: (response) {
              final payload = response.payload;
              if (payload != null && payload.isNotEmpty) {
                try {
                  final Map<String, dynamic> data = jsonDecode(payload);
                  final notification = _parseNotificationFromPayload(data);
                  clickNotification(notification);
                } catch (e) {
                  _log('Failed to parse local notification payload: $e');
                }
              }
            },
          )
          .timeout(const Duration(seconds: 4));

      const channel = AndroidNotificationChannel(
        'system_inverter_notifications',
        'System Inverter Notifications',
        description: 'In-app and push notifications',
        importance: Importance.high,
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel)
          .timeout(const Duration(seconds: 4));

      _localNotificationsReady = true;
    } catch (e) {
      _log('Local notifications init failed or timed out: $e');
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (!apiHasToken) return;

    final notification = message.notification;
    if (notification != null && _localNotificationsReady && !kIsWeb) {
      await _localNotifications.show(
        notification.hashCode,
        notification.title,
        notification.body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'system_inverter_notifications',
            'System Inverter Notifications',
            channelDescription: 'In-app and push notifications',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: jsonEncode(message.data),
      );
    }

    await loadNotifications();
  }

  List<Map<String, dynamic>> _content(dynamic data) {
    if (data is Map<String, dynamic>) {
      final content = data['content'];
      if (content is List) {
        return content.whereType<Map<String, dynamic>>().toList();
      }
    }
    if (data is List) return data.whereType<Map<String, dynamic>>().toList();
    return const [];
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('[NOTIFICATION] $message');
  }

  @override
  void dispose() {
    _disconnectRealtime();
    _pollTimer?.cancel();
    _foregroundSub?.cancel();
    _onMessageOpenedAppSub?.cancel();
    _tokenRefreshSub?.cancel();
    _messageStreamController.close();
    _conversationEvents.close();
    _clickStreamController.close();
    super.dispose();
  }
}
