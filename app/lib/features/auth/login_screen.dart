import 'package:app/core/auth/auth_controller.dart';
import 'package:app/core/constants/app_colors.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthController>();
    final ok = await auth.login(email: _emailCtrl.text.trim(), password: _passwordCtrl.text);
    if (!mounted) return;
    if (ok) {
      context.go(auth.homeRoute);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(auth.error ?? 'Login failed')));
  }

  void _fillDemo(String email) {
    setState(() {
      _emailCtrl.text = email;
      _passwordCtrl.text = 'Passw0rd!';
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final size = MediaQuery.of(context).size;
    
    // Check if we are on a very small device (e.g., iPhone SE or small Android)
    final bool isSmall = size.width < 380;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F6FA),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isSmall ? 16 : 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isSmall ? 20 : 32, 
                  vertical: isSmall ? 30 : 40
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  // Shadow boxes removed as requested
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.find_in_page,
                        color: AppColors.primary,
                        size: isSmall ? 40 : 50,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Rwanda Lost & Found',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: isSmall ? 20 : 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary.withAlpha(220),
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Sign in to your account',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: isSmall ? 13 : 14, 
                          color: Colors.grey[600]
                        ),
                      ),
                      const SizedBox(height: 32),
                      
                      _buildTextField(
                        controller: _emailCtrl,
                        label: 'Email address',
                        icon: Icons.email_outlined,
                        isSmall: isSmall,
                      ),
                      const SizedBox(height: 16),
                      
                      _buildTextField(
                        controller: _passwordCtrl,
                        label: 'Password',
                        icon: Icons.lock_outline,
                        isSmall: isSmall,
                        obscure: _obscure,
                        suffix: IconButton(
                          icon: Icon(
                            _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: isSmall ? 20 : 24,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      SizedBox(
                        height: isSmall ? 45 : 50,
                        child: ElevatedButton(
                          onPressed: auth.isBusy ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                          child: auth.isBusy
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : Text(
                                  'Sign in', 
                                  style: TextStyle(fontSize: isSmall ? 15 : 16, fontWeight: FontWeight.bold)
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: auth.isBusy
                              ? null
                              : () async {
                                  await showDialog<void>(
                                    context: context,
                                    builder: (_) => _AdminForgotPasswordDialog(
                                      initialEmail: _emailCtrl.text.trim(),
                                    ),
                                  );
                                },
                          child: const Text('Admin forgot password?'),
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      const Row(children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('DEMO', style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold)),
                        ),
                        Expanded(child: Divider()),
                      ]),
                      const SizedBox(height: 16),
                      
                      // Auto-adjusting demo chips
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          _demoChip(Icons.manage_accounts, 'Admin', () => _fillDemo('admin@lostfound.rw'), isSmall),
                          _demoChip(Icons.badge, 'Staff', () => _fillDemo('staff@lostfound.rw'), isSmall),
                        ],
                      ),
                      const SizedBox(height: 20),
                      
                      TextButton(
                        onPressed: () => context.go('/public'),
                        style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                        child: Text(
                          'Open Public Portal',
                          style: TextStyle(
                            fontSize: isSmall ? 13 : 14,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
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
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isSmall,
    bool obscure = false,
    Widget? suffix,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      style: TextStyle(fontSize: isSmall ? 14 : 16),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontSize: isSmall ? 13 : 14),
        prefixIcon: Icon(icon, size: isSmall ? 20 : 24),
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        filled: true,
        fillColor: const Color(0xFFF5F9FB),
      ),
      validator: (v) => (v == null || v.isEmpty) ? '$label is required' : null,
    );
  }

  Widget _demoChip(IconData icon, String label, VoidCallback onTap, bool isSmall) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isSmall ? 10 : 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFE3F2FD),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.primary.withAlpha(40)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: isSmall ? 14 : 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(
              label, 
              style: TextStyle(
                fontSize: isSmall ? 12 : 13, 
                color: AppColors.primary, 
                fontWeight: FontWeight.w600
              )
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminForgotPasswordDialog extends StatefulWidget {
  const _AdminForgotPasswordDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_AdminForgotPasswordDialog> createState() =>
      _AdminForgotPasswordDialogState();
}

class _AdminForgotPasswordDialogState extends State<_AdminForgotPasswordDialog> {
  final _emailCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  int _step = 0;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _resetToken;
  String? _expiresAt;

  @override
  void initState() {
    super.initState();
    _emailCtrl.text = widget.initialEmail;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  String? _extractApiError(DioException exception) {
    final data = exception.response?.data;
    if (data is Map<String, dynamic>) {
      return data['message'] as String?;
    }
    return null;
  }

  String _formatExpiry(String? raw) {
    if (raw == null || raw.isEmpty) return '5 minutes';
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return '5 minutes';
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    final ss = parsed.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _sendCode() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      _showMessage('Email is required.');
      return;
    }

    setState(() => _busy = true);
    try {
      final api = context.read<AuthController>().apiService.client;
      final response = await api.post<Map<String, dynamic>>(
        '/auth/admin-password-reset/request',
        data: {'email': email},
      );
      if (!mounted) return;
      setState(() {
        _step = 1;
        _expiresAt = response.data?['expires_at']?.toString();
        _codeCtrl.clear();
        _resetToken = null;
      });
      _showMessage('Reset code sent. Check your admin email.');
    } on DioException catch (e) {
      if (!mounted) return;
      _showMessage(_extractApiError(e) ?? 'Failed to send reset code.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _verifyCode() async {
    final email = _emailCtrl.text.trim();
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length != 12) {
      _showMessage('Enter the exact 12-character code.');
      return;
    }

    setState(() => _busy = true);
    try {
      final api = context.read<AuthController>().apiService.client;
      final response = await api.post<Map<String, dynamic>>(
        '/auth/admin-password-reset/verify',
        data: {'email': email, 'code': code},
      );
      if (!mounted) return;
      setState(() {
        _step = 2;
        _resetToken = response.data?['reset_token']?.toString();
        _expiresAt = response.data?['expires_at']?.toString();
      });
      _showMessage('Code verified. Set a new password now.');
    } on DioException catch (e) {
      if (!mounted) return;
      _showMessage(_extractApiError(e) ?? 'Failed to verify reset code.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final confirm = _confirmCtrl.text;
    if (password != confirm) {
      _showMessage('Password confirmation does not match.');
      return;
    }
    if (password.length < 8 ||
        !RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      _showMessage('Use at least 8 characters and include letters and numbers.');
      return;
    }
    if ((_resetToken ?? '').isEmpty) {
      _showMessage('Reset session is missing. Verify the code again.');
      return;
    }

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final api = context.read<AuthController>().apiService.client;
      final response = await api.post<Map<String, dynamic>>(
        '/auth/admin-password-reset/complete',
        data: {
          'email': email,
          'reset_token': _resetToken,
          'new_password': password,
        },
      );
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            response.data?['message']?.toString() ??
                'Password reset successful.',
          ),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      _showMessage(_extractApiError(e) ?? 'Failed to reset password.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Admin Password Reset'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _step == 0
                    ? 'Enter the admin email address used for this account.'
                    : _step == 1
                    ? 'Enter the exact 12-character code sent to your email. It expires at ${_formatExpiry(_expiresAt)}.'
                    : 'Choose a new password for this admin account.',
                style: TextStyle(color: Colors.grey[700], height: 1.4),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailCtrl,
                readOnly: _step > 0,
                decoration: const InputDecoration(
                  labelText: 'Admin email',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_step >= 1) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _codeCtrl,
                  readOnly: _step > 1,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Reset code',
                    hintText: '12-character code',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              if (_step >= 2) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'New password',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmCtrl,
                  obscureText: _obscureConfirm,
                  decoration: InputDecoration(
                    labelText: 'Confirm new password',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() => _obscureConfirm = !_obscureConfirm);
                      },
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                ),
              ],
              if (_step > 0) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () {
                            setState(() {
                              _step = 0;
                              _resetToken = null;
                              _codeCtrl.clear();
                              _passwordCtrl.clear();
                              _confirmCtrl.clear();
                            });
                          },
                    child: const Text('Use a different email'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        if (_step == 0)
          ElevatedButton(
            onPressed: _busy ? null : _sendCode,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Send Code'),
          ),
        if (_step == 1) ...[
          TextButton(
            onPressed: _busy ? null : _sendCode,
            child: const Text('Resend Code'),
          ),
          ElevatedButton(
            onPressed: _busy ? null : _verifyCode,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Verify Code'),
          ),
        ],
        if (_step == 2)
          ElevatedButton(
            onPressed: _busy ? null : _resetPassword,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Reset Password'),
          ),
      ],
    );
  }
}
