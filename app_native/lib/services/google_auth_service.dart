import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleAuthCancelledException implements Exception {
  const GoogleAuthCancelledException();
}

/// Bao bọc luồng Google Sign-In trên Android & iOS để lấy Google ID Token
/// gửi về Backend xác thực (`POST /api/v1/auth/google`, `/auth/google/link`, `/auth/me`).
class GoogleAuthService {
  GoogleAuthService({GoogleSignIn? googleSignIn})
    : _googleSignIn = googleSignIn ?? _createDefaultClient();

  static const String webServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '589453753269-ppp17j2ftb0anma4v1evr3a5m0hn0dcj.apps.googleusercontent.com',
  );

  static const String iosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue:
        '589453753269-go7cpr62eaoivj90o4jnd56pc2gqbff6.apps.googleusercontent.com',
  );

  static GoogleSignIn _createDefaultClient() {
    final isIos = !kIsWeb && Platform.isIOS;
    return GoogleSignIn(
      scopes: const ['email', 'profile'],
      clientId: isIos ? iosClientId : null,
      serverClientId: webServerClientId,
    );
  }

  final GoogleSignIn _googleSignIn;

  /// Mở hộp thoại chọn tài khoản Google và trả về Google ID Token.
  /// Nếu người dùng hủy, ném [GoogleAuthCancelledException].
  Future<String> obtainIdToken({bool forceAccountPicker = true}) async {
    if (forceAccountPicker) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {
        // Bỏ qua lỗi signOut nếu trước đó chưa có phiên Google cục bộ
      }
    }

    final account = await _googleSignIn.signIn();
    if (account == null) {
      throw const GoogleAuthCancelledException();
    }

    final auth = await account.authentication;
    final idToken = auth.idToken?.trim();
    if (idToken == null || idToken.isEmpty) {
      throw StateError(
        'Không nhận được mã xác thực (ID Token) từ Google. Vui lòng kiểm tra cấu hình OAuth.',
      );
    }
    return idToken;
  }

  Future<void> signOutQuietly() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
  }
}
