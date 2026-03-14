import 'package:app/core/auth/auth_controller.dart';
import 'package:app/core/constants/app_colors.dart';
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