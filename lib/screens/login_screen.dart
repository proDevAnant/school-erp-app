import 'package:flutter/material.dart';

import '../api.dart';
import '../config.dart';
import '../main.dart';
import '../utils.dart';
import 'homes.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.expired = false});
  final bool expired;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  String _role = 'student';
  bool _hide = true;
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _school;

  static const _roles = {
    'student': ('Student', Icons.school_rounded, 'Apni attendance, homework, result aur fees dekhein'),
    'teacher': ('Teacher', Icons.co_present_rounded, 'Attendance lagayein, homework dein, marks bharein'),
    'admin': ('Admin', Icons.admin_panel_settings_rounded, 'Fees, result, timetable aur poora school'),
  };

  @override
  void initState() {
    super.initState();
    _school = Api.school;
    if (widget.expired) _error = 'Session khatam ho gaya. Dobara login karein.';
    _loadSchool();
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _loadSchool() async {
    try {
      final d = asMap(await Api.get('school_info'));
      await Api.saveSchool(d);
      applySchoolColor();
      if (mounted) setState(() => _school = d);
    } catch (_) {
      // school info na mile to bhi login screen chalegi
    }
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final pass = _pass.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Email aur password dono daalein.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.login(email, pass, _role);
      applySchoolColor();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (route) => false,
      );
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    final name = asStr(_school?['name'], AppConfig.appName);
    final logo = asStr(_school?['logo']);
    final info = _roles[_role]!;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
          children: [
            Center(
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(color: c.withAlpha(22), borderRadius: BorderRadius.circular(26)),
                padding: const EdgeInsets.all(12),
                child: logo.isNotEmpty
                    ? Image.network(logo, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Icon(Icons.school_rounded, size: 54, color: c))
                    : Icon(Icons.school_rounded, size: 54, color: c),
              ),
            ),
            const SizedBox(height: 16),
            Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            if (asStr(_school?['tagline']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(asStr(_school?['tagline']), textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
              ),
            const SizedBox(height: 26),
            const Text('Login type chunein', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final entry in _roles.entries) ...[
                  if (entry.key != 'student') const SizedBox(width: 10),
                  Expanded(child: _roleCard(entry.key, entry.value.$1, entry.value.$2, c)),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(info.$3, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
            const SizedBox(height: 22),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email, AutofillHints.username],
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _pass,
              obscureText: _hide,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _login(),
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
            ),
            if (_error != null)
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(_error!, style: const TextStyle(color: Color(0xFF991B1B))),
              ),
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _busy ? null : _login,
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text('${info.$1} Login'),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Password bhool gaye? School office se sampark karein.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roleCard(String key, String label, IconData icon, Color c) {
    final sel = _role == key;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() {
        _role = key;
        _error = null;
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: sel ? c : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sel ? c : const Color(0xFFD6DCE8), width: 1.4),
        ),
        child: Column(
          children: [
            Icon(icon, color: sel ? Colors.white : c, size: 28),
            const SizedBox(height: 6),
            Text(label, style: TextStyle(color: sel ? Colors.white : Colors.black87, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
