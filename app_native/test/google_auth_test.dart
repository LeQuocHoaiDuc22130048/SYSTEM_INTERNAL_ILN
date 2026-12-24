import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:system_inverter_likenew/models/user.dart';
import 'package:system_inverter_likenew/services/google_auth_service.dart';
import 'package:system_inverter_likenew/utils/api_client.dart';
import 'package:system_inverter_likenew/utils/auth_provider.dart';

class _FakeGoogleAuthService extends GoogleAuthService {
  _FakeGoogleAuthService({this.tokenToReturn = 'fake-google-id-token'});

  String? tokenToReturn;
  bool signedOut = false;

  @override
  Future<String> obtainIdToken({bool forceAccountPicker = true}) async {
    if (tokenToReturn == null) {
      throw const GoogleAuthCancelledException();
    }
    return tokenToReturn!;
  }

  @override
  Future<void> signOutQuietly() async {
    signedOut = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Map<String, String> mockSecureStorage = {};
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        if (methodCall.method == 'write') {
          mockSecureStorage[methodCall.arguments['key'] as String] =
              methodCall.arguments['value'] as String;
          return null;
        }
        if (methodCall.method == 'read') {
          return mockSecureStorage[methodCall.arguments['key'] as String];
        }
        if (methodCall.method == 'delete') {
          mockSecureStorage.remove(methodCall.arguments['key'] as String);
          return null;
        }
        return null;
      });

  setUp(() {
    mockSecureStorage.clear();
  });

  test('loginWithGoogle stores customer tokens and google flags', () async {
    final fakeGoogle = _FakeGoogleAuthService(tokenToReturn: 'id-token-123');
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/google') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['idToken'], 'id-token-123');
        return http.Response(
          jsonEncode({
            'data': {
              'accessToken': 'gg-access',
              'refreshToken': 'gg-refresh',
              'userInfo': {
                'id': 'u-gg-1',
                'username': 'khachgg',
                'fullName': 'Khach Google',
                'email': 'khachgg@gmail.com',
                'role': 'CUSTOMER',
                'status': 'ACTIVE',
                'hasPassword': false,
                'googleLinked': true,
                'permissions': ['CUSTOMER_PORTAL_VIEW'],
              },
            },
          }),
          200,
        );
      }
      if (request.url.path == '/api/v1/auth/me') {
        return http.Response(
          jsonEncode({
            'data': {
              'id': 'u-gg-1',
              'username': 'khachgg',
              'fullName': 'Khach Google',
              'email': 'khachgg@gmail.com',
              'role': 'CUSTOMER',
              'status': 'ACTIVE',
              'hasPassword': false,
              'googleLinked': true,
              'permissions': ['CUSTOMER_PORTAL_VIEW'],
            },
          }),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    final auth = AuthProvider(
      apiClient: ApiClient(client: mockClient),
      googleAuthService: fakeGoogle,
    );

    await auth.loginWithGoogle();

    expect(auth.isAuthenticated, isTrue);
    expect(auth.isCustomer, isTrue);
    expect(auth.currentUser?.role, UserRole.customer);
    expect(auth.currentUser?.email, 'khachgg@gmail.com');
    expect(auth.currentUser?.hasPassword, isFalse);
    expect(auth.currentUser?.googleLinked, isTrue);
  });

  test('setPassword and deleteAccount with googleIdToken work cleanly', () async {
    final fakeGoogle = _FakeGoogleAuthService(tokenToReturn: 'reauth-token');
    Map<String, dynamic>? deletePayload;
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/google') {
        return http.Response(
          jsonEncode({
            'data': {
              'accessToken': 'gg-access',
              'refreshToken': 'gg-refresh',
              'userInfo': {
                'id': 'u-gg-2',
                'username': 'khachgg2',
                'fullName': 'Khach 2',
                'email': 'khach2@gmail.com',
                'role': 'CUSTOMER',
                'status': 'ACTIVE',
                'hasPassword': false,
                'googleLinked': true,
              },
            },
          }),
          200,
        );
      }
      if (request.url.path == '/api/v1/auth/set-password') {
        return http.Response(jsonEncode({'data': null}), 200);
      }
      if (request.url.path == '/api/v1/auth/me' && request.method == 'DELETE') {
        deletePayload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'data': null}), 200);
      }
      return http.Response('Not found', 404);
    });

    final auth = AuthProvider(
      apiClient: ApiClient(client: mockClient),
      googleAuthService: fakeGoogle,
    );

    await auth.loginWithGoogle();
    expect(auth.currentUser?.hasPassword, isFalse);

    await auth.setPassword(newPassword: 'StrongPass1', confirmPassword: 'StrongPass1');
    expect(auth.currentUser?.hasPassword, isTrue);

    await auth.deleteAccount(googleIdToken: 'reauth-token', reason: 'cleanup');
    expect(deletePayload?['googleIdToken'], 'reauth-token');
    expect(auth.isAuthenticated, isFalse);
    expect(fakeGoogle.signedOut, isTrue);
  });
}
