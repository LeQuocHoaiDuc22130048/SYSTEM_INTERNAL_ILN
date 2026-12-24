import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../app/app_routes.dart';
import '../services/google_auth_service.dart';
import '../theme/app_motion.dart';
import '../theme/app_typography.dart';
import '../utils/api_client.dart';
import '../utils/auth_provider.dart';
import '../utils/backend_data_provider.dart';
import '../utils/network_provider.dart';
import 'privacy_policy_page.dart';

/// Quản lý đường dẫn và hàm precache ảnh cho màn hình Đăng nhập.
class LoginAssets {
  const LoginAssets._();

  static const String logo = 'assets/images/app_logo.png';
  static const String heroScene = 'assets/images/login_hero_bg.png';
  static const String googleIcon = 'assets/icons/google.svg';

  static const List<String> all = [
    logo,
    heroScene,
  ];

  static Future<void> precache(BuildContext context) async {
    await Future.wait(
      all.map(
        (path) => precacheImage(
          AssetImage(path),
          context,
          onError: (_, _) {},
        ),
      ),
    );
  }
}

enum _AuthViewMode { welcome, login, register }

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    this.initialAuthMode,
    this.allowBackToExplore = false,
  });

  /// 'login' hoặc 'register' khi mở trực tiếp vào biểu mẫu từ màn hình Khám phá.
  /// Khi `null`, hiển thị màn hình chào mừng với 2 lựa chọn Đăng nhập / Đăng ký khách hàng.
  final String? initialAuthMode;

  /// Cho phép đóng modal để quay lại chế độ Khám phá.
  final bool allowBackToExplore;

  static const Key backgroundLayerKey = ValueKey('login_layer_gradient');
  static const Key heroSceneKey = ValueKey('login_hero_scene');
  static const Key welcomeLoginButtonKey = Key('btn-welcome-login');
  static const Key welcomeRegisterButtonKey = Key('btn-welcome-register');
  static const Key authBackButtonKey = Key('btn-auth-back');

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  bool _showPassword = false;
  late _AuthViewMode _viewMode;
  String _error = '';
  bool _loading = false;
  bool _googleLoading = false;
  bool _precached = false;

  bool get _isBusy => _loading || _googleLoading;

  bool get _isLogin => _viewMode == _AuthViewMode.login;
  bool get _isOpenedDirectlyToForm => widget.initialAuthMode != null;

  @override
  void initState() {
    super.initState();
    if (widget.initialAuthMode == 'register') {
      _viewMode = _AuthViewMode.register;
    } else if (widget.initialAuthMode == 'login') {
      _viewMode = _AuthViewMode.login;
    } else {
      _viewMode = _AuthViewMode.welcome;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      LoginAssets.precache(context);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _closeAuthModal() {
    FocusScope.of(context).unfocus();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacementNamed(AppRoutes.explore);
  }

  void _switchViewMode(_AuthViewMode nextMode) {
    FocusScope.of(context).unfocus();
    setState(() {
      _viewMode = nextMode;
      _error = '';
    });
  }

  void _handleFormBack() {
    if (_isOpenedDirectlyToForm) {
      _closeAuthModal();
      return;
    }
    _switchViewMode(_AuthViewMode.welcome);
  }

  Future<void> _handleRegister() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    setState(() {
      _error = '';
    });

    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    final fullName = _fullNameController.text.trim();
    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();

    if (username.isEmpty ||
        password.isEmpty ||
        fullName.isEmpty ||
        phone.isEmpty ||
        address.isEmpty) {
      setState(() {
        _error =
            'Vui lòng điền đầy đủ Họ và tên, Tên đăng nhập, Số điện thoại, Địa chỉ và Mật khẩu.';
      });
      return;
    }

    if (!RegExp(r'^[0-9]{10,11}$').hasMatch(phone)) {
      setState(() {
        _error = 'Số điện thoại phải gồm 10–11 chữ số.';
      });
      return;
    }

    final strongPassword = RegExp(
      r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).{8,}$',
    ).hasMatch(password);
    if (!strongPassword) {
      setState(() {
        _error =
            'Mật khẩu cần tối thiểu 8 ký tự, có chữ hoa, chữ thường và số.';
      });
      return;
    }

    final hasInternet = await Provider.of<NetworkProvider>(
      context,
      listen: false,
    ).checkNow();
    if (!hasInternet) {
      setState(() {
        _error = 'Thiết bị đang mất kết nối internet. Vui lòng kiểm tra mạng.';
      });
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      await auth.register(
        username: username,
        password: password,
        fullName: fullName,
        phone: phone,
        address: address,
      );

      // Tự động đăng nhập ngay sau khi đăng ký (tài khoản khách hàng kích hoạt ngay)
      await auth.login(username: username, password: password);

      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đăng ký tài khoản thành công! Chào mừng Quý khách đến với Inverter Like New.',
          ),
        ),
      );
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.home,
        (route) => false,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (error) {
      debugPrint('[AUTH] Register unexpected error: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = kDebugMode
            ? error.toString()
            : 'Không thể đăng ký. Vui lòng thử lại.';
      });
    }
  }

  Future<void> _handleLogin() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    setState(() {
      _error = '';
    });

    if (_usernameController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() {
        _error = 'Vui lòng điền đầy đủ thông tin.';
      });
      return;
    }

    final hasInternet = await Provider.of<NetworkProvider>(
      context,
      listen: false,
    ).checkNow();
    if (!hasInternet) {
      setState(() {
        _error = 'Thiết bị đang mất kết nối internet. Vui lòng kiểm tra mạng.';
      });
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      await auth.login(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;
      setState(() => _loading = false);
      if (!auth.isAttendanceAccount && !auth.isCustomer) {
        context.read<BackendDataProvider>().loadAll(
              isManagerOrAbove: auth.isManagerOrAbove,
            );
      }
      final targetRoute =
          auth.isAttendanceAccount ? AppRoutes.dashboard : AppRoutes.home;
      Navigator.of(context).pushNamedAndRemoveUntil(
        targetRoute,
        (route) => false,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (error) {
      debugPrint('[AUTH] Login unexpected error: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = kDebugMode
            ? error.toString()
            : 'Không thể đăng nhập. Vui lòng thử lại.';
      });
    }
  }

  Future<void> _handleGoogleSignIn() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    setState(() {
      _error = '';
    });

    final hasInternet = await Provider.of<NetworkProvider>(
      context,
      listen: false,
    ).checkNow();
    if (!hasInternet) {
      setState(() {
        _error = 'Thiết bị đang mất kết nối internet. Vui lòng kiểm tra mạng.';
      });
      return;
    }

    setState(() {
      _googleLoading = true;
    });

    try {
      await auth.loginWithGoogle();
      if (!mounted) return;
      setState(() {
        _googleLoading = false;
        _error = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đăng nhập Google thành công! Chào mừng ${auth.currentUser?.name ?? 'Quý khách'}.',
          ),
        ),
      );
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.home,
        (route) => false,
      );
    } on GoogleAuthCancelledException {
      if (!mounted) return;
      setState(() {
        _googleLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _googleLoading = false;
        _error = error.message;
      });
    } catch (error) {
      debugPrint('[AUTH] Google sign-in unexpected error: $error');
      if (!mounted) return;
      setState(() {
        _googleLoading = false;
        _error = kDebugMode
            ? error.toString()
            : 'Không thể đăng nhập bằng Google. Vui lòng thử lại.';
      });
    }
  }

  Future<String?> _resetPassword({
    required String username,
    required String phone,
    required String otp,
    required String newPassword,
    required String confirmPassword,
  }) async {
    try {
      await Provider.of<AuthProvider>(context, listen: false).forgotPassword(
        username: username,
        phone: phone,
        otp: otp,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Không thể đặt lại mật khẩu. Vui lòng thử lại.';
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final pageContext = context;
    final usernameController = TextEditingController(
      text: _usernameController.text,
    );
    final phoneController = TextEditingController();
    final otpController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool showNewPassword = false;
    bool showConfirmPassword = false;
    bool loading = false;
    bool otpRequested = false;
    String error = '';

    await showDialog<void>(
      context: context,
      barrierDismissible: !loading,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (_, setDialogState) {
            Future<void> submit() async {
              final dialogNavigator = Navigator.of(dialogContext);
              final messenger = ScaffoldMessenger.of(pageContext);
              final auth = Provider.of<AuthProvider>(
                dialogContext,
                listen: false,
              );

              setDialogState(() => error = '');

              if (usernameController.text.trim().isEmpty ||
                  phoneController.text.trim().isEmpty) {
                setDialogState(() {
                  error = 'Vui lòng điền đầy đủ thông tin.';
                });
                return;
              }

              final hasInternet = await Provider.of<NetworkProvider>(
                dialogContext,
                listen: false,
              ).checkNow();
              if (!hasInternet) {
                setDialogState(() {
                  error =
                      'Thiết bị đang mất kết nối internet. Vui lòng kiểm tra mạng.';
                });
                return;
              }

              if (!otpRequested) {
                setDialogState(() => loading = true);
                try {
                  await auth.requestPasswordResetOtp(
                    username: usernameController.text.trim(),
                    phone: phoneController.text.trim(),
                  );
                  setDialogState(() {
                    loading = false;
                    otpRequested = true;
                  });
                } on ApiException catch (requestError) {
                  setDialogState(() {
                    loading = false;
                    error = requestError.message;
                  });
                } catch (_) {
                  setDialogState(() {
                    loading = false;
                    error = 'Không thể gửi mã OTP. Vui lòng thử lại.';
                  });
                }
                return;
              }

              if (otpController.text.trim().isEmpty ||
                  newPasswordController.text.isEmpty ||
                  confirmPasswordController.text.isEmpty) {
                setDialogState(() {
                  error = 'Vui lòng nhập mã OTP và mật khẩu mới.';
                });
                return;
              }

              if (newPasswordController.text !=
                  confirmPasswordController.text) {
                setDialogState(() {
                  error = 'Mật khẩu xác nhận không khớp.';
                });
                return;
              }

              if (newPasswordController.text.length < 8) {
                setDialogState(() {
                  error = 'Mật khẩu mới phải có ít nhất 8 ký tự.';
                });
                return;
              }

              final strongPassword = RegExp(
                r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).{8,}$',
              ).hasMatch(newPasswordController.text);
              if (!strongPassword) {
                setDialogState(() {
                  error = 'Mật khẩu mới cần có chữ hoa, chữ thường và số.';
                });
                return;
              }

              setDialogState(() => loading = true);
              final resetError = await _resetPassword(
                username: usernameController.text.trim(),
                phone: phoneController.text.trim(),
                otp: otpController.text.trim(),
                newPassword: newPasswordController.text,
                confirmPassword: confirmPasswordController.text,
              );
              setDialogState(() => loading = false);

              if (!mounted) return;
              if (resetError != null) {
                setDialogState(() => error = resetError);
                return;
              }

              dialogNavigator.pop();
              messenger.showSnackBar(
                const SnackBar(
                  content: Text(
                    'Đặt lại mật khẩu thành công. Vui lòng đăng nhập.',
                  ),
                ),
              );
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: const BorderSide(color: Color(0xFFE2EBF8)),
              ),
              title: Text(
                'Quên mật khẩu',
                style: AppTypography.primary(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF132668),
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildInputField(
                      label: 'Tên đăng nhập',
                      hint: 'Nhập username...',
                      controller: usernameController,
                      icon: LucideIcons.user,
                    ),
                    const SizedBox(height: 14),
                    _buildInputField(
                      label: 'Số điện thoại đã đăng ký',
                      hint: 'Nhập số điện thoại...',
                      controller: phoneController,
                      icon: LucideIcons.phone,
                      keyboardType: TextInputType.phone,
                    ),
                    if (otpRequested) ...[
                      const SizedBox(height: 14),
                      _buildInputField(
                        label: 'Mã OTP',
                        hint: 'Nhập mã OTP...',
                        controller: otpController,
                        icon: LucideIcons.shieldCheck,
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 14),
                      _buildInputField(
                        label: 'Mật khẩu mới',
                        hint: 'Nhập mật khẩu mới...',
                        controller: newPasswordController,
                        icon: LucideIcons.lock,
                        isPassword: true,
                        obscurePassword: !showNewPassword,
                        onTogglePassword: () => setDialogState(
                          () => showNewPassword = !showNewPassword,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildInputField(
                        label: 'Xác nhận mật khẩu',
                        hint: 'Nhập lại mật khẩu mới...',
                        controller: confirmPasswordController,
                        icon: LucideIcons.lockKeyhole,
                        isPassword: true,
                        obscurePassword: !showConfirmPassword,
                        onTogglePassword: () => setDialogState(
                          () => showConfirmPassword = !showConfirmPassword,
                        ),
                      ),
                    ],
                    if (error.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Text(
                          error,
                          style: AppTypography.primary(
                            color: const Color(0xFFDC2626),
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: loading
                      ? null
                      : () {
                          FocusScope.of(dialogContext).unfocus();
                          Navigator.of(dialogContext).pop();
                        },
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF5A6B8C),
                  ),
                  child: Text(
                    'Hủy',
                    style: AppTypography.primary(fontWeight: FontWeight.w600),
                  ),
                ),
                ElevatedButton(
                  onPressed: loading ? null : submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E6EE6),
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                  ),
                  child: loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : Text(
                          otpRequested ? 'Đặt lại mật khẩu' : 'Gửi mã OTP',
                          style: AppTypography.primary(
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    );

    // Delay controller disposal to prevent text fields from accessing disposed controllers during transition
    Future.delayed(const Duration(milliseconds: 500), () {
      usernameController.dispose();
      phoneController.dispose();
      otpController.dispose();
      newPasswordController.dispose();
      confirmPasswordController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final canPopNormally =
        _isOpenedDirectlyToForm || _viewMode == _AuthViewMode.welcome;

    return PopScope(
      canPop: canPopNormally,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isOpenedDirectlyToForm) {
          _switchViewMode(_AuthViewMode.welcome);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: const Color(0xFFF5F8FE),
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: const Color(0xFFEAF2FE),
          resizeToAvoidBottomInset: false,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const LoginBackground(),
              Scaffold(
                backgroundColor: Colors.transparent,
                resizeToAvoidBottomInset: _viewMode != _AuthViewMode.welcome,
                body: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final height = constraints.maxHeight;

                    if (width >= 960) {
                      return _buildDesktopLayout(
                        maxWidth: width,
                        maxHeight: height,
                      );
                    }

                    if (_viewMode == _AuthViewMode.welcome) {
                      return _buildMobileWelcomeLayout(
                        maxWidth: width,
                        maxHeight: height,
                      );
                    }

                    return _buildMobileAuthFormLayout(
                      maxWidth: width,
                      maxHeight: height,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Logo + tên thương hiệu `Inverter / Like New` căn ngang ở đỉnh màn hình.
  Widget _buildBrandLockup({
    required double logoHeight,
    required double fontSize,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Image.asset(
          LoginAssets.logo,
          height: logoHeight,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          semanticLabel: 'Logo Inverter Like New',
        ),
        SizedBox(width: (logoHeight * 0.14).clamp(8.0, 12.0)),
        Padding(
          padding: EdgeInsets.only(top: logoHeight * 0.12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Inverter',
                style: AppTypography.primary(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1E63D4),
                  height: 1.06,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'Like New',
                style: AppTypography.primary(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1E63D4),
                  height: 1.08,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Màn hình chào mừng đăng nhập chuẩn theo mockup:
  /// - Trên (~64%): Nền trời sáng nhẹ + Logo `Inverter Like New` + tiêu đề chào mừng
  ///   + mô tả nền tảng + minh họa tòa nhà & tấm pin năng lượng mặt trời (`assets/splash/login.png`)
  /// - Dưới (~36%): Thẻ sáng bo góc trên (`Radius 20`) với 2 nút bo tròn (`Radius 16`)
  ///   `Đăng nhập`, `Đăng ký tài khoản khách hàng` và ghi chú dành cho nhân viên công ty.
  Widget _buildMobileWelcomeLayout({
    required double maxWidth,
    required double maxHeight,
  }) {
    final isCompactHeight = maxHeight < 660;
    final isVeryShort = maxHeight < 480;
    final horizontalPad = (maxWidth * 0.062).clamp(20.0, 36.0);

    final contentHeight = isVeryShort ? math.max(maxHeight, 560.0) : maxHeight;
    final bottomCardMinHeight = isCompactHeight
        ? (contentHeight * 0.38).clamp(220.0, 290.0)
        : (contentHeight * 0.36).clamp(270.0, 340.0);

    final logoHeight = isCompactHeight
        ? 50.0
        : (contentHeight * 0.082).clamp(58.0, 72.0);
    final lockupFontSize = isCompactHeight
        ? 17.5
        : (maxWidth * 0.052).clamp(19.0, 22.0);
    final headingLine1Size = isCompactHeight
        ? (maxWidth * 0.054).clamp(19.0, 22.0)
        : (maxWidth * 0.058).clamp(21.0, 25.0);
    final headingLine2Size = isCompactHeight
        ? (maxWidth * 0.064).clamp(22.0, 26.0)
        : (maxWidth * 0.070).clamp(25.0, 30.0);
    final subtitleSize = isCompactHeight
        ? (maxWidth * 0.033).clamp(12.0, 13.5)
        : (maxWidth * 0.035).clamp(13.0, 14.5);
    final buttonHeight = isCompactHeight ? 48.0 : 54.0;
    const heroBottomOverlap = 20.0;

    final pageBody = SizedBox(
      width: maxWidth,
      height: contentHeight,
      child: Column(
        children: [
          // Phần trên (~64%): Thương hiệu + Chào mừng + Minh họa thành phố & pin mặt trời
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                // Ảnh nền minh họa từ assets/splash/login.png căn sát mép thẻ dưới
                Positioned.fill(
                  bottom: -heroBottomOverlap,
                  child: IgnorePointer(
                    child: Image.asset(
                      LoginAssets.heroScene,
                      key: LoginPage.heroSceneKey,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.fitWidth,
                      alignment: Alignment.bottomCenter,
                      gaplessPlayback: true,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),

                // Lớp sương sáng dịu phía trên giúp chữ nổi bật và tòa nhà hòa mềm vào bầu trời
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.36, 0.56, 0.76],
                          colors: [
                            const Color(0xFFECF3FE).withValues(alpha: 0.85),
                            const Color(0xFFEDF4FE).withValues(alpha: 0.65),
                            const Color(0xFFEAF2FE).withValues(alpha: 0.22),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Nội dung thương hiệu + tiêu đề căn giữa phía trên
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                    child: Column(
                      children: [
                        SizedBox(
                          height: isCompactHeight
                              ? 16
                              : (contentHeight * 0.062).clamp(32.0, 56.0),
                        ),
                        _buildBrandLockup(
                          logoHeight: logoHeight,
                          fontSize: lockupFontSize,
                        ),
                        SizedBox(
                          height: isCompactHeight
                              ? 18
                              : (contentHeight * 0.040).clamp(24.0, 38.0),
                        ),
                        Text(
                          'Chào mừng đến với',
                          textAlign: TextAlign.center,
                          style: AppTypography.primary(
                            fontSize: headingLine1Size,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1A2D66),
                            height: 1.24,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Inverter Like New',
                          textAlign: TextAlign.center,
                          style: AppTypography.primary(
                            fontSize: headingLine2Size,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF142760),
                            height: 1.18,
                            letterSpacing: -0.5,
                          ),
                        ),
                        SizedBox(height: isCompactHeight ? 8 : 12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: Text(
                            'Nền tảng dịch vụ và quản lý thiết bị biến tần.',
                            textAlign: TextAlign.center,
                            style: AppTypography.primary(
                              fontSize: subtitleSize,
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF42527A),
                              height: 1.4,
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

          // Phần dưới (~36%): Thẻ trắng dịu bo góc trên chứa 2 nút & ghi chú nhân viên
          Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: bottomCardMinHeight),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F8FE),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF15429E).withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  isCompactHeight ? 24 : 34,
                  horizontalPad,
                  isCompactHeight ? 20 : 28,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _PrimaryPillButton(
                          key: LoginPage.welcomeLoginButtonKey,
                          label: 'Đăng nhập',
                          height: buttonHeight,
                          borderRadius: 22,
                          onPressed: () =>
                              _switchViewMode(_AuthViewMode.login),
                        ),
                        SizedBox(height: isCompactHeight ? 12 : 16),
                        _SecondaryOutlinedPillButton(
                          key: LoginPage.welcomeRegisterButtonKey,
                          label: 'Đăng ký tài khoản khách hàng',
                          height: buttonHeight,
                          borderRadius: 22,
                          onPressed: () =>
                              _switchViewMode(_AuthViewMode.register),
                        ),
                        SizedBox(height: isCompactHeight ? 22 : 34)
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (isVeryShort) {
      return SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: pageBody,
      );
    }

    return pageBody;
  }

  /// Màn hình nhập thông tin Đăng nhập / Đăng ký khách hàng trên di động (thiết kế tối giản sáng sạch theo mockup).
  Widget _buildMobileAuthFormLayout({
    required double maxWidth,
    required double maxHeight,
  }) {
    final isCompactHeight = maxHeight < 640;

    return ColoredBox(
      color: const Color(0xFFFAFBFD),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewportConstraints) {
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                24,
                isCompactHeight ? 8 : 14,
                24,
                isCompactHeight ? 16 : 24,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(
                    0.0,
                    viewportConstraints.maxHeight -
                        (isCompactHeight ? 24 : 38),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Thanh điều hướng trên cùng: nút quay lại bên trái / nút đóng bên phải
                    SizedBox(
                      height: 40,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (!_isOpenedDirectlyToForm)
                            InkWell(
                              key: LoginPage.authBackButtonKey,
                              onTap: _isBusy ? null : _handleFormBack,
                              borderRadius: BorderRadius.circular(20),
                              child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Icon(
                                    LucideIcons.chevronLeft,
                                    size: 24,
                                    color: Color(0xFF162B65),
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 40),
                          if (_isOpenedDirectlyToForm)
                            InkWell(
                              key: const Key('btn-auth-close'),
                              onTap: _closeAuthModal,
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF1F5FC),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  LucideIcons.x,
                                  size: 18,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 40),
                        ],
                      ),
                    ),

                    // Nội dung chính căn giữa
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(height: isCompactHeight ? 4 : 10),
                            _buildBrandLockup(
                              logoHeight: isCompactHeight ? 38 : 48,
                              fontSize: isCompactHeight ? 16 : 19,
                            ),
                            SizedBox(height: isCompactHeight ? 16 : 24),
                            _buildAuthFormContent(isDesktop: false),
                          ],
                        ),
                      ),
                    ),

                    // Giữ khoảng cân đối dưới cùng
                    SizedBox(height: isCompactHeight ? 4 : 12),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Bố cục 2 cột trên màn hình rộng (Desktop / Tablet ngang).
  Widget _buildDesktopLayout({
    required double maxWidth,
    required double maxHeight,
  }) {
    return SafeArea(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: maxHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 11,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildBrandLockup(logoHeight: 54, fontSize: 22),
                          const SizedBox(height: 24),
                          Text(
                            'Chào mừng đến với',
                            style: AppTypography.primary(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF162B65),
                              height: 1.25,
                              letterSpacing: -0.4,
                            ),
                          ),
                          Text(
                            'Inverter Like New',
                            style: AppTypography.primary(
                              fontSize: 36,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF132668),
                              height: 1.15,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Nền tảng dịch vụ và quản lý thiết bị biến tần.',
                            style: AppTypography.primary(
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF4B5B85),
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 26),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: AspectRatio(
                              aspectRatio: 16 / 10,
                              child: Image.asset(
                                LoginAssets.heroScene,
                                key: LoginPage.heroSceneKey,
                                fit: BoxFit.cover,
                                alignment: Alignment.bottomCenter,
                                gaplessPlayback: true,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 56),
                    Expanded(
                      flex: 9,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 450),
                          child: Container(
                            padding: const EdgeInsets.all(34),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: const Color(0xFFE1ECFA),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF15429E)
                                      .withValues(alpha: 0.10),
                                  blurRadius: 36,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: _viewMode == _AuthViewMode.welcome
                                ? _buildDesktopWelcomeCard()
                                : _buildAuthFormContent(isDesktop: true),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopWelcomeCard() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Bắt đầu sử dụng',
          textAlign: TextAlign.center,
          style: AppTypography.primary(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF132668),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Chọn phương thức truy cập phù hợp với vai trò của bạn.',
          textAlign: TextAlign.center,
          style: AppTypography.primary(
            fontSize: 13.5,
            color: const Color(0xFF5A6B8C),
            height: 1.45,
          ),
        ),
        const SizedBox(height: 28),
        _PrimaryPillButton(
          key: LoginPage.welcomeLoginButtonKey,
          label: 'Đăng nhập',
          height: 54,
          onPressed: () => _switchViewMode(_AuthViewMode.login),
        ),
        const SizedBox(height: 14),
        _SecondaryOutlinedPillButton(
          key: LoginPage.welcomeRegisterButtonKey,
          label: 'Đăng ký tài khoản khách hàng',
          height: 54,
          onPressed: () => _switchViewMode(_AuthViewMode.register),
        ),
        const SizedBox(height: 24)
      ],
    );
  }

  Widget _buildAuthFormContent({required bool isDesktop}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isDesktop && (!_isOpenedDirectlyToForm || _isOpenedDirectlyToForm)) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (!_isOpenedDirectlyToForm)
                InkWell(
                  key: LoginPage.authBackButtonKey,
                  onTap: _isBusy ? null : _handleFormBack,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5FC),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.chevronLeft,
                      size: 18,
                      color: Color(0xFF162B65),
                    ),
                  ),
                )
              else
                const SizedBox(width: 36),
              if (_isOpenedDirectlyToForm)
                InkWell(
                  key: const Key('btn-auth-close'),
                  onTap: _closeAuthModal,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5FC),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.x,
                      size: 18,
                      color: Color(0xFF475569),
                    ),
                  ),
                )
              else
                const SizedBox(width: 36),
            ],
          ),
          const SizedBox(height: 6),
        ],

        // Tiêu đề & phụ đề căn giữa theo mockup
        Text(
          _isLogin ? 'Đăng nhập' : 'Đăng ký tài khoản khách hàng',
          textAlign: TextAlign.center,
          style: AppTypography.primary(
            fontSize: _isLogin ? 24 : 21,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF132668),
            letterSpacing: -0.3,
            height: 1.22,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isLogin
              ? 'Vui lòng nhập thông tin tài khoản'
              : 'Tạo tài khoản để theo dõi sửa chữa & bảo hành',
          textAlign: TextAlign.center,
          style: AppTypography.primary(
            fontSize: 13.8,
            color: const Color(0xFF5A6B8C),
          ),
        ),
        const SizedBox(height: 26),

        AnimatedSize(
          duration: AppMotion.resolveDuration(context, AppMotion.normal),
          curve: AppMotion.easeStandard,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_isLogin) ...[
                _buildInputField(
                  label: 'Họ và tên',
                  hint: 'Họ và tên',
                  controller: _fullNameController,
                  icon: LucideIcons.userCheck,
                  showTopLabel: false,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 13),
                _buildInputField(
                  label: 'Số điện thoại',
                  hint: 'Số điện thoại',
                  controller: _phoneController,
                  icon: LucideIcons.phone,
                  showTopLabel: false,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 13),
                _buildInputField(
                  label: 'Địa chỉ',
                  hint: 'Địa chỉ',
                  controller: _addressController,
                  icon: LucideIcons.mapPin,
                  showTopLabel: false,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 13),
              ],
              _buildInputField(
                label: 'Tên đăng nhập',
                hint: 'Tên đăng nhập',
                controller: _usernameController,
                icon: LucideIcons.user,
                showTopLabel: false,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 13),
              _buildInputField(
                label: 'Mật khẩu',
                hint: 'Mật khẩu',
                controller: _passwordController,
                icon: LucideIcons.lock,
                showTopLabel: false,
                isPassword: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  if (!_isBusy) {
                    if (_isLogin) {
                      _handleLogin();
                    } else {
                      _handleRegister();
                    }
                  }
                },
              ),
            ],
          ),
        ),

        if (_isLogin) ...[
          const SizedBox(height: 6),
          _buildForgotPasswordButton(),
        ] else ...[
          const SizedBox(height: 20),
        ],

        // Thông báo lỗi
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFFFCA5A5),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.circleAlert,
                  size: 18,
                  color: Color(0xFFDC2626),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _error,
                    style: AppTypography.primary(
                      color: const Color(0xFFDC2626),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ).animate(
            target: 1,
            effects: AppMotion.isReduced(context)
                ? const []
                : [
                    FadeEffect(
                      duration: AppMotion.fast,
                      curve: AppMotion.easeEnter,
                    ),
                    MoveEffect(
                      begin: const Offset(-AppMotion.distanceXs, 0),
                      end: Offset.zero,
                      duration: AppMotion.fast,
                      curve: AppMotion.easeEnter,
                    ),
                  ],
          ),
          const SizedBox(height: 14),
        ] else if (_isLogin) ...[
          const SizedBox(height: 12),
        ],

        _buildSubmitButton(),
        const SizedBox(height: 24),
        _buildSocialGoogleSection(),
        const SizedBox(height: 24),
        _buildToggleModeButton(),
      ],
    );
  }

  Widget _buildInputField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    bool showTopLabel = true,
    bool isPassword = false,
    bool? obscurePassword,
    VoidCallback? onTogglePassword,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTopLabel) ...[
          Text(
            label,
            style: AppTypography.primary(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF283A63),
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(height: 6),
        ],
        TextField(
          controller: controller,
          obscureText: isPassword && (obscurePassword ?? !_showPassword),
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          style: AppTypography.primary(
            color: const Color(0xFF0F172A),
            fontSize: 15,
          ),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 14, right: 10),
              child: Icon(
                icon,
                size: 19,
                color: const Color(0xFF334770),
              ),
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 44,
            ),
            suffixIcon: isPassword
                ? IconButton(
                    icon: Icon(
                      (obscurePassword ?? !_showPassword)
                          ? LucideIcons.eye
                          : LucideIcons.eyeOff,
                      size: 19,
                      color: const Color(0xFF334770),
                    ),
                    onPressed: onTogglePassword ??
                        () => setState(() => _showPassword = !_showPassword),
                  )
                : null,
            hintStyle: AppTypography.primary(
              color: const Color(0xFF8C9BB2),
              fontSize: 14.5,
            ),
            filled: true,
            fillColor: const Color(0xFFF3F6FB),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFFE3EAF4),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFFE3EAF4),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFF1A6EE5),
                width: 1.6,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForgotPasswordButton() {
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: _isBusy ? null : _showForgotPasswordDialog,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          'Quên mật khẩu?',
          style: AppTypography.primary(
            color: const Color(0xFF1A6EE5),
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return _PrimaryPillButton(
      key: const Key('btn-auth-submit'),
      label: _isLogin ? 'Đăng nhập' : 'Đăng ký',
      height: 52,
      borderRadius: 14,
      loading: _loading,
      onPressed: _isBusy ? null : (_isLogin ? _handleLogin : _handleRegister),
    );
  }

  /// Phần "Hoặc đăng nhập với" + duy nhất 1 nút tròn icon Google từ `assets/icons/google.svg`.
  Widget _buildSocialGoogleSection() {
    return Column(
      children: [
        Row(
          children: [
            const Expanded(
              child: Divider(color: Color(0xFFE4EBF5), thickness: 1),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                _isLogin ? 'Hoặc đăng nhập với' : 'Hoặc đăng ký với',
                style: AppTypography.primary(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF64748B),
                ),
              ),
            ),
            const Expanded(
              child: Divider(color: Color(0xFFE4EBF5), thickness: 1),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Center(
          child: Tooltip(
            message: 'Tiếp tục với Google (Khách hàng)',
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 0,
              child: InkWell(
                key: const Key('btn-google-auth'),
                onTap: _isBusy ? null : _handleGoogleSignIn,
                customBorder: const CircleBorder(),
                child: Ink(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFE2E9F4),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF15429E).withValues(alpha: 0.06),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: _googleLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Color(0xFF1A6EE5),
                              ),
                            ),
                          )
                        : SvgPicture.asset(
                            LoginAssets.googleIcon,
                            width: 26,
                            height: 26,
                            semanticsLabel: 'Đăng nhập bằng Google',
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildToggleModeButton() {
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            Text(
              _isLogin ? 'Chưa có tài khoản?' : 'Đã có tài khoản?',
              style: AppTypography.primary(
                fontSize: 13.8,
                color: const Color(0xFF475569),
              ),
            ),
            InkWell(
              onTap: _isBusy
                  ? null
                  : () {
                      _switchViewMode(
                        _isLogin ? _AuthViewMode.register : _AuthViewMode.login,
                      );
                    },
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  _isLogin ? 'Đăng ký ngay' : 'Đăng nhập',
                  style: AppTypography.primary(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1A6EE5),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()),
              );
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Chính sách bảo mật',
              style: AppTypography.primary(
                fontSize: 12,
                color: const Color(0xFF94A3B8),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Nền gradient xanh bầu trời dịu khớp đúng sắc độ mockup và `assets/splash/login.png`.
class LoginBackground extends StatelessWidget {
  const LoginBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.expand(
      key: LoginPage.backgroundLayerKey,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: [0.0, 0.52, 1.0],
            colors: [
              Color(0xFFEEF5FE),
              Color(0xFFE5EFFD),
              Color(0xFFD6E7FD),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrimaryPillButton extends StatelessWidget {
  const _PrimaryPillButton({
    super.key,
    required this.label,
    required this.height,
    required this.onPressed,
    this.loading = false,
    this.borderRadius,
  });

  final String label;
  final double height;
  final VoidCallback? onPressed;
  final bool loading;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? (height / 2);

    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFF2174EB),
            Color(0xFF1966DF),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1966DE).withValues(alpha: 0.24),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: loading ? null : onPressed,
          borderRadius: BorderRadius.circular(radius),
          child: Center(
            child: loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
                    label,
                    style: AppTypography.primary(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.1,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SecondaryOutlinedPillButton extends StatelessWidget {
  const _SecondaryOutlinedPillButton({
    super.key,
    required this.label,
    required this.height,
    required this.onPressed,
    this.borderRadius,
  });

  final String label;
  final double height;
  final VoidCallback? onPressed;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? (height / 2);

    return SizedBox(
      width: double.infinity,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFFFAFCFF),
          foregroundColor: const Color(0xFF1756C2),
          side: const BorderSide(
            color: Color(0xFF2A74E6),
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.primary(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1756C2),
            letterSpacing: 0.1,
          ),
        ),
      ),
    );
  }
}
