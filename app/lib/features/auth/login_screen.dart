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
    final screenWidth = MediaQuery.of(context).size.width;
    final isNarrow = screenWidth < 680;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F6FA),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: isNarrow ? _buildNarrowCard(auth) : _buildWideCard(auth),
          ),
        ),
      ),
    );
  }

  Widget _buildWideCard(AuthController auth) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(18), blurRadius: 32, offset: const Offset(0, 8)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildHeroPanel()),
              Expanded(child: _buildFormPanel(auth)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNarrowCard(AuthController auth) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(18), blurRadius: 24, offset: const Offset(0, 6)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(children: [
          _buildHeroPanel(compact: true),
          _buildFormPanel(auth),
        ]),
      ),
    );
  }

  Widget _buildHeroPanel({bool compact = false}) {
    return Container(
      padding: EdgeInsets.all(compact ? 28 : 40),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, Color(0xFF27A69A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(children: [
            const Icon(Icons.find_in_page, color: Colors.white, size: 36),
            const SizedBox(width: 12),
            const Flexible(
              child: Text('Rwanda\nLost & Found', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.2)),
            ),
          ]),
          const SizedBox(height: 20),
          Text(
            'Staff workflows, admin or supervisor approvals, and public claims all in one secure system.',
            style: TextStyle(color: Colors.white.withAlpha(210), fontSize: 15, height: 1.5),
          ),
          const SizedBox(height: 32),
          _featureBadge(Icons.badge, 'Secure OTP-Verified Claims'),
          const SizedBox(height: 10),
          _featureBadge(Icons.location_city, 'All 30 Rwanda Districts'),
          const SizedBox(height: 10),
          _featureBadge(Icons.public, 'Public + Staff + Admin/Supervisor Portal'),
          if (!compact) ...[
            const SizedBox(height: 40),
            TextButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.public, color: Colors.white70, size: 18),
              label: const Text('Open Public Portal', style: TextStyle(color: Colors.white70)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _featureBadge(IconData icon, String text) {
    return Row(children: [
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
      const SizedBox(width: 12),
      Flexible(child: Text(text, style: TextStyle(color: Colors.white.withAlpha(230), fontSize: 13))),
    ]);
  }

  Widget _buildFormPanel(AuthController auth) {
    return Container(
      padding: const EdgeInsets.all(40),
      color: Colors.white,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Welcome back', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.primary.withAlpha(220))),
            const SizedBox(height: 6),
            Text('Sign in to your account to continue.', style: TextStyle(fontSize: 14, color: Colors.grey[600])),
            const SizedBox(height: 32),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email address',
                prefixIcon: const Icon(Icons.email_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                filled: true,
                fillColor: const Color(0xFFF5F9FB),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Email is required' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                filled: true,
                fillColor: const Color(0xFFF5F9FB),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Password is required' : null,
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: auth.isBusy ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                child: auth.isBusy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Sign in', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 20),
            const Row(children: [
              Expanded(child: Divider()),
              Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('Quick Demo', style: TextStyle(color: Colors.grey, fontSize: 12))),
              Expanded(child: Divider()),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _demoChip(Icons.manage_accounts, 'Admin/Supervisor', () => _fillDemo('admin@lostfound.rw')),
              _demoChip(Icons.badge, 'Staff', () => _fillDemo('staff@lostfound.rw')),
            ]),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () => context.go('/public'),
              icon: const Icon(Icons.public, size: 18),
              label: const Text('Open Public Portal'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _demoChip(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.lightBlueFill,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.primary.withAlpha(40)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}
