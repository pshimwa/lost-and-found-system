import 'package:app/core/constants/app_colors.dart';
import 'package:app/core/network/api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:math' as math;

class ClientAuthController extends ChangeNotifier {
  ClientAuthController(this._api);

  final ApiService _api;

  Map<String, dynamic>? _clientUser;
  String? _clientToken;

  Map<String, dynamic>? get clientUser => _clientUser;
  String? get clientToken => _clientToken;
  bool get isLoggedIn => _clientToken != null;

  Future<bool> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
  }) async {
    try {
      final res = await _api.client.post<Map<String, dynamic>>(
        '/client/auth/register',
        data: {
          'full_name': fullName.trim(),
          'phone': phone.trim(),
          'email': email.trim(),
          'password': password,
        },
      );
      _clientToken = res.data?['token'] as String?;
      _clientUser = res.data?['user'] as Map<String, dynamic>?;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> login({required String identifier, required String password}) async {
    try {
      final res = await _api.client.post<Map<String, dynamic>>(
        '/client/auth/login',
        data: {'identifier': identifier.trim(), 'password': password},
      );
      _clientToken = res.data?['token'] as String?;
      _clientUser = res.data?['user'] as Map<String, dynamic>?;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void setSession(String token, Map<String, dynamic> user) {
    _clientToken = token;
    _clientUser = user;
    notifyListeners();
  }

  void logout() {
    _clientToken = null;
    _clientUser = null;
    notifyListeners();
  }
}

ClientAuthController? _globalClientAuth;

ClientAuthController getClientAuth(ApiService api) {
  _globalClientAuth ??= ClientAuthController(api);
  return _globalClientAuth!;
}

class ClientAuthScreen extends StatefulWidget {
  final VoidCallback? onSuccess;
  final String? successMessage;
  const ClientAuthScreen({super.key, this.onSuccess, this.successMessage});

  @override
  State<ClientAuthScreen> createState() => _ClientAuthScreenState();
}

class _ClientAuthScreenState extends State<ClientAuthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _busy = false;
  String? _error;
  String? _info;
  bool _obscureLoginPass = true;
  bool _obscureRegisterPass = true;

  final _loginIdentifierCtrl = TextEditingController();
  final _loginPassCtrl = TextEditingController();
  final _regNameCtrl = TextEditingController();
  final _regPhoneCtrl = TextEditingController();
  final _regEmailCtrl = TextEditingController();
  final _regPassCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _loginIdentifierCtrl.dispose();
    _loginPassCtrl.dispose();
    _regNameCtrl.dispose();
    _regPhoneCtrl.dispose();
    _regEmailCtrl.dispose();
    _regPassCtrl.dispose();
    super.dispose();
  }

  bool _looksLikeEmail(String value) {
    final trimmed = value.trim();
    return trimmed.contains('@') && trimmed.contains('.');
  }

  Future<void> _login() async {
    final identifier = _loginIdentifierCtrl.text.trim();
    final pass = _loginPassCtrl.text;
    if (identifier.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Email or phone number and password are required.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      final api = context.read<ApiService>();
      final res = await api.client.post<Map<String, dynamic>>(
        '/client/auth/login',
        data: {'identifier': identifier, 'password': pass},
      );
      final token = res.data?['token'] as String?;
      final user = res.data?['user'] as Map<String, dynamic>?;
      if (token != null && user != null) {
        getClientAuth(api).setSession(token, user);
        if (!mounted) return;
        widget.onSuccess?.call();
        if (widget.onSuccess == null) {
          Navigator.of(context).pop(true);
        }
      }
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? e.response!.data['message'] ?? 'Login failed'
          : 'Login failed';
      if (mounted) {
        setState(() => _error = msg.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _register() async {
    final name = _regNameCtrl.text.trim();
    final phone = _regPhoneCtrl.text.trim();
    final email = _regEmailCtrl.text.trim();
    final pass = _regPassCtrl.text;

    if (name.isEmpty || phone.isEmpty || email.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Name, phone, email, and password are required.');
      return;
    }
    if (!_looksLikeEmail(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (pass.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      final api = context.read<ApiService>();
      final res = await api.client.post<Map<String, dynamic>>(
        '/client/auth/register',
        data: {
          'full_name': name,
          'phone': phone,
          'email': email,
          'password': pass,
        },
      );
      final token = res.data?['token'] as String?;
      final user = res.data?['user'] as Map<String, dynamic>?;
      if (token != null && user != null) {
        getClientAuth(api).setSession(token, user);
        if (!mounted) return;
        widget.onSuccess?.call();
        if (widget.onSuccess == null) {
          Navigator.of(context).pop(true);
        }
      }
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? e.response!.data['message'] ?? 'Registration failed'
          : 'Registration failed';
      if (mounted) {
        setState(() => _error = msg.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _showPasswordResetDialog() async {
    final api = context.read<ApiService>();
    final emailCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    var busy = false;
    var stage = 0;
    var message = 'Enter your citizen account email to receive a reset code.';
    String? error;
    String? resetToken;
    var obscureNewPass = true;
    var obscureConfirmPass = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: !busy,
      builder: (dialogContext) {
        Future<void> requestCode(StateSetter setModalState) async {
          final email = emailCtrl.text.trim();
          if (email.isEmpty) {
            setModalState(() => error = 'Email is required.');
            return;
          }
          if (!_looksLikeEmail(email)) {
            setModalState(() => error = 'Enter a valid email address.');
            return;
          }

          setModalState(() {
            busy = true;
            error = null;
          });

          try {
            final res = await api.client.post<Map<String, dynamic>>(
              '/client/auth/password-reset/request',
              data: {'email': email},
            );
            if (!dialogContext.mounted) return;
            setModalState(() {
              stage = 1;
              message = res.data?['message']?.toString() ?? 'Reset code sent to your email.';
            });
          } on DioException catch (e) {
            final msg = e.response?.data is Map
                ? e.response!.data['message'] ?? 'Failed to send reset code'
                : 'Failed to send reset code';
            if (!dialogContext.mounted) return;
            setModalState(() => error = msg.toString());
          } finally {
            if (dialogContext.mounted) {
              setModalState(() => busy = false);
            }
          }
        }

        Future<void> verifyCode(StateSetter setModalState) async {
          final email = emailCtrl.text.trim();
          final code = codeCtrl.text.trim();
          if (email.isEmpty || code.isEmpty) {
            setModalState(() => error = 'Email and reset code are required.');
            return;
          }

          setModalState(() {
            busy = true;
            error = null;
          });

          try {
            final res = await api.client.post<Map<String, dynamic>>(
              '/client/auth/password-reset/verify',
              data: {'email': email, 'code': code},
            );
            if (!dialogContext.mounted) return;
            setModalState(() {
              stage = 2;
              resetToken = res.data?['reset_token']?.toString();
              message = 'Code verified. Enter your new password.';
            });
          } on DioException catch (e) {
            final msg = e.response?.data is Map
                ? e.response!.data['message'] ?? 'Failed to verify reset code'
                : 'Failed to verify reset code';
            if (!dialogContext.mounted) return;
            setModalState(() => error = msg.toString());
          } finally {
            if (dialogContext.mounted) {
              setModalState(() => busy = false);
            }
          }
        }

        Future<void> completeReset(StateSetter setModalState) async {
          final email = emailCtrl.text.trim();
          final nextPassword = newPassCtrl.text;
          final confirmPassword = confirmPassCtrl.text;
          if (email.isEmpty || (resetToken ?? '').isEmpty) {
            setModalState(() => error = 'Reset verification is missing. Request a new code.');
            return;
          }
          if (nextPassword.length < 6) {
            setModalState(() => error = 'Password must be at least 6 characters.');
            return;
          }
          if (nextPassword != confirmPassword) {
            setModalState(() => error = 'Passwords do not match.');
            return;
          }

          setModalState(() {
            busy = true;
            error = null;
          });

          try {
            await api.client.post<Map<String, dynamic>>(
              '/client/auth/password-reset/complete',
              data: {
                'email': email,
                'reset_token': resetToken,
                'new_password': nextPassword,
              },
            );
            if (!dialogContext.mounted) return;
            Navigator.of(dialogContext).pop();
            if (!mounted) return;
            setState(() {
              _tabs.index = 0;
              _loginIdentifierCtrl.text = email;
              _loginPassCtrl.clear();
              _error = null;
              _info = 'Password reset successful. Log in with your new password.';
            });
          } on DioException catch (e) {
            final msg = e.response?.data is Map
                ? e.response!.data['message'] ?? 'Failed to reset password'
                : 'Failed to reset password';
            if (!dialogContext.mounted) return;
            setModalState(() => error = msg.toString());
          } finally {
            if (dialogContext.mounted) {
              setModalState(() => busy = false);
            }
          }
        }

        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420, maxHeight: 620),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Reset Citizen Password',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: busy ? null : () => Navigator.of(modalContext).pop(),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.lightBlueFill,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          message,
                          style: const TextStyle(fontSize: 13, color: AppColors.primary),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _field(
                        emailCtrl,
                        'Email Address',
                        Icons.email,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      if (stage >= 1) ...[
                        const SizedBox(height: 12),
                        _field(
                          codeCtrl,
                          'Enter Email OTP Code',
                          Icons.verified_user,
                          keyboardType: TextInputType.number,
                        ),
                      ],
                      if (stage >= 2) ...[
                        const SizedBox(height: 12),
                        _field(
                          newPassCtrl,
                          'New Password',
                          Icons.lock_reset,
                          obscure: obscureNewPass,
                          suffix: IconButton(
                            icon: Icon(
                              obscureNewPass ? Icons.visibility_off : Icons.visibility,
                              size: 20,
                            ),
                            onPressed: () {
                              setModalState(() => obscureNewPass = !obscureNewPass);
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        _field(
                          confirmPassCtrl,
                          'Confirm New Password',
                          Icons.lock_outline,
                          obscure: obscureConfirmPass,
                          suffix: IconButton(
                            icon: Icon(
                              obscureConfirmPass ? Icons.visibility_off : Icons.visibility,
                              size: 20,
                            ),
                            onPressed: () {
                              setModalState(() => obscureConfirmPass = !obscureConfirmPass);
                            },
                          ),
                        ),
                      ],
                      if (error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withAlpha(15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.danger.withAlpha(80)),
                          ),
                          child: Text(
                            error!,
                            style: const TextStyle(color: AppColors.danger, fontSize: 13),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: busy
                            ? null
                            : () {
                                if (stage == 0) {
                                  requestCode(setModalState);
                                  return;
                                }
                                if (stage == 1) {
                                  verifyCode(setModalState);
                                  return;
                                }
                                completeReset(setModalState);
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                stage == 0
                                    ? 'Send OTP Code'
                                    : stage == 1
                                        ? 'Verify Code'
                                        : 'Reset Password',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

  }

  @override
  Widget build(BuildContext context) {
    final viewportHeight = MediaQuery.of(context).size.height;
    final tabHeight = math.min(320.0, math.max(240.0, viewportHeight * 0.36));
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: math.min(680, viewportHeight - 40),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.account_circle, color: AppColors.primary, size: 28),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Citizen Account',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              if (widget.successMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlueFill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.successMessage!,
                    style: const TextStyle(fontSize: 13, color: AppColors.primary),
                  ),
                ),
              ],
              if (_info != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlueFill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _info!,
                    style: const TextStyle(fontSize: 13, color: AppColors.primary),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TabBar(
                controller: _tabs,
                labelColor: AppColors.primary,
                unselectedLabelColor: Colors.grey,
                indicatorColor: AppColors.primary,
                tabs: const [
                  Tab(text: 'Log In'),
                  Tab(text: 'Create Account'),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: tabHeight,
                child: TabBarView(
                  controller: _tabs,
                  children: [_buildLoginTab(), _buildRegisterTab()],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withAlpha(15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.danger.withAlpha(80)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.danger, fontSize: 13),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _busy
                    ? null
                    : () => _tabs.index == 0 ? _login() : _register(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        _tabs.index == 0 ? 'Log In' : 'Create Account',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoginTab() {
    return SingleChildScrollView(
      child: Column(
        children: [
          _field(
            _loginIdentifierCtrl,
            'Email or Phone Number',
            Icons.person_outline,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          _field(
            _loginPassCtrl,
            'Password',
            Icons.lock,
            obscure: _obscureLoginPass,
            suffix: IconButton(
              icon: Icon(_obscureLoginPass ? Icons.visibility_off : Icons.visibility, size: 20),
              onPressed: () => setState(() => _obscureLoginPass = !_obscureLoginPass),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _busy ? null : _showPasswordResetDialog,
              child: const Text('Forgot password?'),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.lightBlueFill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Use your email or phone number with your password. Password reset codes are sent to your citizen account email.',
              style: TextStyle(fontSize: 12.5, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterTab() {
    return SingleChildScrollView(
      child: Column(
        children: [
          _field(_regNameCtrl, 'Full Name', Icons.person),
          const SizedBox(height: 12),
          _field(
            _regPhoneCtrl,
            'Phone Number (+250...)',
            Icons.phone,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          _field(
            _regEmailCtrl,
            'Email Address',
            Icons.email,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          _field(
            _regPassCtrl,
            'Password (min 6 chars)',
            Icons.lock,
            obscure: _obscureRegisterPass,
            suffix: IconButton(
              icon: Icon(_obscureRegisterPass ? Icons.visibility_off : Icons.visibility, size: 20),
              onPressed: () => setState(() => _obscureRegisterPass = !_obscureRegisterPass),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.lightBlueFill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Email is required because reset codes and account recovery are sent there.',
              style: TextStyle(fontSize: 12.5, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String hint,
    IconData icon, {
    bool obscure = false,
    TextInputType? keyboardType,
    Widget? suffix,
  }) {
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, size: 20, color: AppColors.primary),
        suffixIcon: suffix,
        filled: true,
        fillColor: AppColors.lightBlueFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        isDense: true,
        hintStyle: const TextStyle(fontSize: 13),
      ),
    );
  }
}

Future<bool> showClientAuthDialog(
  BuildContext context, {
  String? message,
  VoidCallback? onSuccess,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ClientAuthScreen(
      successMessage: message,
      onSuccess: onSuccess,
    ),
  );
  return result ?? false;
}
