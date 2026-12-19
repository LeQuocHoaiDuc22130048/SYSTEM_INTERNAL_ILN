import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;

  ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

enum TokenRefreshResult { success, rejected, unavailable }

class ApiClient {
  Map<String, String> Function()? attendanceHeaders;
  String? attendanceAccountId;
  Map<String, String> _tabletHeaders(String path) =>
      path.startsWith('/api/v1/attendance/')
      ? attendanceHeaders?.call() ?? {}
      : {};

  Map<String, String> _boundHeaders(
    String path,
    String? account,
    Map<String, String> tablet,
  ) {
    if (account != null && path.startsWith('/api/v1/attendance/')) {
      final current = _tabletHeaders(path);
      if (account != attendanceAccountId || !mapEquals(current, tablet)) {
        throw ApiException(401, 'DEVICE_SESSION_CHANGED');
      }
    }
    return {..._headers(), ...tablet};
  }

  final http.Client _client;
  final FlutterSecureStorage? _secureStorage;
  final String? _customBaseUrl;
  VoidCallback? onSessionExpired;
  VoidCallback? onForbidden;
  void Function(Map<String, dynamic> userInfo)? onUserInfoRefreshed;

  ApiClient({
    http.Client? client,
    this.onSessionExpired,
    this.onForbidden,
    this.onUserInfoRefreshed,
    FlutterSecureStorage? secureStorage,
    String? baseUrl,
  }) : _client = client ?? http.Client(),
       _secureStorage = secureStorage,
       _customBaseUrl = baseUrl;

  static const Duration _timeout = Duration(seconds: 12);
  static const String _appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.1.25',
  );
  static const String _deviceId = String.fromEnvironment(
    'DEVICE_ID',
    defaultValue: 'flutter-mobile',
  );

  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://inverterlikenew.com',
  );
  static const bool _allowInsecureApiRaw = bool.fromEnvironment(
    'ALLOW_INSECURE_API',
    defaultValue: false,
  );

  static bool get _allowInsecureApi {
    if (kReleaseMode) {
      return false;
    }
    return _allowInsecureApiRaw;
  }

  static String get baseUrl {
    return _baseUrlCandidates.first;
  }

  static List<String> get _baseUrlCandidates {
    if (_configuredBaseUrl.isEmpty) {
      return const ['https://127.0.0.1:8080'];
    }
    final candidates = _configuredBaseUrl
        .split(',')
        .map((url) => url.trim())
        .where((url) => url.isNotEmpty)
        .toList(growable: false);
    for (final candidate in candidates) {
      _assertHttpsBaseUrl(candidate);
    }
    return candidates;
  }

  List<String> get _effectiveBaseUrlCandidates {
    final customUrl = _customBaseUrl;
    if (customUrl != null && customUrl.isNotEmpty) {
      _assertHttpsBaseUrl(customUrl);
      return [customUrl];
    }
    return _baseUrlCandidates;
  }

  String? _accessToken;
  String? _refreshToken;

  String? get accessToken => _accessToken;
  set accessToken(String? value) {
    _accessToken = value;
    _saveToken('access_token', value);
  }

  String? get refreshToken => _refreshToken;
  set refreshToken(String? value) {
    _refreshToken = value;
    _saveToken('refresh_token', value);
  }

  void _saveToken(String key, String? value) {
    final storage = _secureStorage;
    if (storage == null) return;
    if (value == null) {
      storage.delete(key: key).catchError((e) {
        _log('Error deleting $key from secure storage: $e');
      });
    } else {
      storage.write(key: key, value: value).catchError((e) {
        _log('Error writing $key to secure storage: $e');
      });
    }
  }

  Future<void> loadPersistedTokens() async {
    final storage = _secureStorage;
    if (storage == null) return;
    try {
      _accessToken = await storage.read(key: 'access_token');
      _refreshToken = await storage.read(key: 'refresh_token');
      _log(
        'Loaded persisted tokens: access=${_accessToken != null}, refresh=${_refreshToken != null}',
      );
    } catch (e) {
      _log('Error loading persisted tokens: $e');
    }
  }

  Completer<TokenRefreshResult>? _refreshCompleter;
  String? _lastSuccessfulBaseUrl;

  String get activeBaseUrl =>
      _lastSuccessfulBaseUrl ?? (_customBaseUrl ?? baseUrl);

  Uri uri(String path, [Map<String, dynamic>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath').replace(
      queryParameters: queryParameters?.map(
        (key, value) => MapEntry(key, value?.toString()),
      ),
    );
    _assertHttpsUri(uri);
    return uri;
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Duration? timeout,
  }) async {
    final account = attendanceAccountId;
    final tablet = Map<String, String>.from(_tabletHeaders(path));
    return _send(
      method: 'GET',
      path: path,
      queryParameters: queryParameters,
      request: (requestUri) => _client.get(
        requestUri,
        headers: _boundHeaders(path, account, tablet),
      ),
      timeout: timeout ?? _timeout,
    );
  }

  Future<dynamic> post(String path, {Object? body, Duration? timeout}) async {
    final account = attendanceAccountId;
    final tablet = Map<String, String>.from(_tabletHeaders(path));
    return _send(
      method: 'POST',
      path: path,
      request: (requestUri) => _client.post(
        requestUri,
        headers: _boundHeaders(path, account, tablet),
        body: _encode(body),
      ),
      timeout: timeout ?? _timeout,
    );
  }

  Future<dynamic> postMultipart(
    String path, {
    required Map<String, String> fields,
    required String filename,
    required Uint8List bytes,
    String? contentType,
    Duration? timeout,
  }) async {
    return _send(
      method: 'POST',
      path: path,
      request: (requestUri) async {
        final request = http.MultipartRequest('POST', requestUri)
          ..headers.addAll({
            ..._diagnosticHeaders(),
            if (accessToken != null) 'Authorization': 'Bearer $accessToken',
          })
          ..fields.addAll(fields)
          ..files.add(
            http.MultipartFile.fromBytes(
              'file',
              bytes,
              filename: filename,
              contentType: contentType == null
                  ? null
                  : MediaType.parse(contentType),
            ),
          );
        return http.Response.fromStream(await _client.send(request));
      },
      timeout: timeout ?? const Duration(seconds: 60),
    );
  }

  Future<dynamic> patch(String path, {Object? body, Duration? timeout}) async {
    return _send(
      method: 'PATCH',
      path: path,
      request: (requestUri) =>
          _client.patch(requestUri, headers: _headers(), body: _encode(body)),
      timeout: timeout ?? _timeout,
    );
  }

  Future<dynamic> put(String path, {Object? body, Duration? timeout}) async {
    return _send(
      method: 'PUT',
      path: path,
      request: (requestUri) =>
          _client.put(requestUri, headers: _headers(), body: _encode(body)),
      timeout: timeout ?? _timeout,
    );
  }

  Future<dynamic> delete(String path, {Object? body, Duration? timeout}) async {
    return _send(
      method: 'DELETE',
      path: path,
      request: (requestUri) =>
          _client.delete(requestUri, headers: _headers(), body: _encode(body)),
      timeout: timeout ?? _timeout,
    );
  }

  Map<String, String> _headers() {
    return {
      'Content-Type': 'application/json',
      ..._diagnosticHeaders(),
      if (accessToken != null) 'Authorization': 'Bearer $accessToken',
    };
  }

  Map<String, String> _diagnosticHeaders() {
    final requestId =
        '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 32)}';
    return {
      'X-Request-Id': requestId,
      'X-Device-Id': _deviceId,
      'X-App-Version': _appVersion,
      'X-Platform': defaultTargetPlatform.name.toUpperCase(),
    };
  }

  String? _encode(Object? body) {
    if (body == null) return null;
    return jsonEncode(body);
  }

  Future<dynamic> _send({
    required String method,
    required String path,
    Map<String, dynamic>? queryParameters,
    required Future<http.Response> Function(Uri uri) request,
    Duration timeout = _timeout,
  }) async {
    http.Response? response;
    Uri? requestUri;
    Object? lastConnectionError;
    Stopwatch? stopwatch;

    final candidatesList = _effectiveBaseUrlCandidates;
    final candidates = _lastSuccessfulBaseUrl != null
        ? [
            _lastSuccessfulBaseUrl!,
            ...candidatesList.where((u) => u != _lastSuccessfulBaseUrl),
          ]
        : candidatesList;

    for (final candidateBaseUrl in candidates) {
      if (attendanceAccountId != null &&
          path.startsWith('/api/v1/attendance/') &&
          candidateBaseUrl != _effectiveBaseUrlCandidates.first) {
        continue;
      }
      requestUri = uriFor(candidateBaseUrl, path, queryParameters);

      // Khi kết nối bị đứt đột ngột (stale keep-alive socket, NAT timeout, WiFi chập chờn),
      // tự động thử lại 1 lần trên kết nối mới trước khi kết luận lỗi.
      // Không thử lại nếu là TimeoutException (đã chờ hết thời gian cho phép).
      const maxAttempts = 2;
      for (var attempt = 1; attempt <= maxAttempts; attempt++) {
        stopwatch = Stopwatch()..start();
        _log('$method $requestUri${attempt > 1 ? ' (retry #$attempt)' : ''}');

        try {
          response = await request(requestUri).timeout(timeout);
          stopwatch.stop();
          _lastSuccessfulBaseUrl = candidateBaseUrl;
          break;
        } catch (error) {
          stopwatch.stop();
          lastConnectionError = error;
          _log(
            '$method $requestUri -> connection failed on attempt $attempt in '
            '${stopwatch.elapsedMilliseconds}ms: $error',
          );
          if (attempt < maxAttempts && error is! TimeoutException) {
            await Future<void>.delayed(const Duration(milliseconds: 300));
          } else {
            break;
          }
        }
      }

      if (response != null) {
        break;
      }
    }

    if (response == null || requestUri == null || stopwatch == null) {
      _log('$method $path -> all base URLs failed: $lastConnectionError');
      String failureMessage = 'Không thể kết nối đến máy chủ.';
      if (lastConnectionError is TimeoutException) {
        failureMessage =
            'Máy chủ phản hồi quá lâu (timeout). Vui lòng thử lại trong giây lát.';
      }
      throw ApiException(0, failureMessage);
    }

    http.Response finalResponse = response;
    final decoded = _decode(finalResponse.body);
    final message = _messageFrom(decoded);
    _log(
      '$method $requestUri -> ${finalResponse.statusCode} in '
      '${stopwatch.elapsedMilliseconds}ms',
    );

    if (finalResponse.statusCode < 200 || finalResponse.statusCode >= 300) {
      final isExplicitPermissionDenied =
          finalResponse.statusCode == 403 &&
          decoded is Map<String, dynamic> &&
          message != null &&
          message.isNotEmpty;

      if (isExplicitPermissionDenied) {
        onForbidden?.call();
      } else if ((finalResponse.statusCode == 401 ||
              finalResponse.statusCode == 403) &&
          path != '/api/v1/auth/refresh' &&
          refreshToken != null) {
        final refreshResult = await _tryRefreshToken();
        if (refreshResult == TokenRefreshResult.success) {
          try {
            _log('Retrying $method $requestUri after token refresh');
            finalResponse = await request(requestUri).timeout(timeout);
            final decodedRetry = _decode(finalResponse.body);
            _log(
              'Retry $method $requestUri -> ${finalResponse.statusCode} in '
              '${stopwatch.elapsedMilliseconds}ms',
            );
            if (finalResponse.statusCode >= 200 &&
                finalResponse.statusCode < 300) {
              if (decodedRetry is Map<String, dynamic> &&
                  decodedRetry.containsKey('data')) {
                return decodedRetry['data'];
              }
              return decodedRetry;
            }
            if (finalResponse.statusCode == 403) {
              onForbidden?.call();
            }
          } catch (e) {
            _log('Retry failed: $e');
          }
        } else if (refreshResult == TokenRefreshResult.rejected) {
          onSessionExpired?.call();
        }
      }

      _log('$method $requestUri error: ${message ?? finalResponse.body}');
      throw ApiException(
        finalResponse.statusCode,
        message ?? 'Yêu cầu không thành công. Vui lòng thử lại.',
      );
    }

    if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
      return decoded['data'];
    }

    return decoded;
  }

  Future<TokenRefreshResult> _tryRefreshToken() async {
    if (_refreshCompleter != null) {
      _log('Waiting for in-flight token refresh...');
      return _refreshCompleter!.future;
    }
    final completer = Completer<TokenRefreshResult>();
    _refreshCompleter = completer;

    final refreshAccount = attendanceAccountId;
    final originalRefreshToken = refreshToken;
    _log('Attempting to refresh token...');
    try {
      final refreshUri = Uri.parse('$activeBaseUrl/api/v1/auth/refresh');
      _assertHttpsUri(refreshUri);
      final response = await _client
          .post(
            refreshUri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(_timeout);

      if (refreshAccount != attendanceAccountId ||
          originalRefreshToken != refreshToken) {
        completer.complete(TokenRefreshResult.unavailable);
        return TokenRefreshResult.unavailable;
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
          final data = decoded['data'];
          if (data is Map<String, dynamic>) {
            accessToken = data['accessToken']?.toString();
            refreshToken = data['refreshToken']?.toString();
            final userInfo = data['userInfo'];
            if (userInfo is Map<String, dynamic>) {
              onUserInfoRefreshed?.call(userInfo);
            }
            _log('Token refresh successful!');
            completer.complete(TokenRefreshResult.success);
            return TokenRefreshResult.success;
          }
        }
      }
      _log('Token refresh failed: status=${response.statusCode}');
      if (response.statusCode == 401 || response.statusCode == 403) {
        completer.complete(TokenRefreshResult.rejected);
        return TokenRefreshResult.rejected;
      }
      completer.complete(TokenRefreshResult.unavailable);
      return TokenRefreshResult.unavailable;
    } catch (e) {
      _log('Token refresh error: $e');
      completer.complete(TokenRefreshResult.unavailable);
      return TokenRefreshResult.unavailable;
    } finally {
      _refreshCompleter = null;
    }
  }

  Uri uriFor(
    String baseUrl,
    String path, [
    Map<String, dynamic>? queryParameters,
  ]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath').replace(
      queryParameters: queryParameters?.map(
        (key, value) => MapEntry(key, value?.toString()),
      ),
    );
    _assertHttpsUri(uri);
    return uri;
  }

  String resolveUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      _assertHttpsUri(Uri.parse(path));
      return path;
    }
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '$activeBaseUrl$normalizedPath';
  }

  Map<String, String> mediaHeadersFor(String url) {
    final token = accessToken;
    final uri = Uri.tryParse(url);
    if (token == null ||
        token.isEmpty ||
        uri == null ||
        !uri.hasAuthority ||
        !['https', 'http'].contains(uri.scheme)) {
      return const {};
    }
    final backend = Uri.parse(activeBaseUrl);
    final protectedMedia =
        uri.path.startsWith('/api/v1/message-media/') ||
        uri.path.startsWith('/api/v1/repair-media/');
    if (uri.origin != backend.origin ||
        uri.userInfo.isNotEmpty ||
        !protectedMedia) {
      return const {};
    }
    return {'Authorization': 'Bearer $token'};
  }

  static void _assertHttpsBaseUrl(String value) {
    _assertHttpsUri(Uri.parse(value));
  }

  static void _assertHttpsUri(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && !(_allowInsecureApi && scheme == 'http')) {
      throw StateError(
        'Blocked insecure API URL: $uri. HTTPS/TLS is required for biometric data. '
        'For local development only, run with --dart-define=ALLOW_INSECURE_API=true.',
      );
    }
  }

  void _log(String message) {
    if (kDebugMode) {
      debugPrint('[API] $message');
    }
  }

  dynamic _decode(String body) {
    if (body.isEmpty) return null;
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  String? _messageFrom(dynamic decoded) {
    if (decoded is! Map<String, dynamic>) return null;

    final errors = decoded['errors'];
    if (errors is List && errors.isNotEmpty) {
      final messages = <String>[];
      for (final err in errors) {
        if (err is Map<String, dynamic>) {
          final errorMessage = err['message'];
          if (errorMessage is String && errorMessage.isNotEmpty) {
            messages.add(errorMessage);
          }
        }
      }
      if (messages.isNotEmpty) {
        return messages.join('\n');
      }
    }

    final message = decoded['message'];
    if (message is String && message.isNotEmpty) return message;

    return null;
  }
}
