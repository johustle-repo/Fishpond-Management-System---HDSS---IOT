// lib/pages/sign_in_page.dart
// Professional admin sign-in — DIMMED palette (Flutter Web, Material 3)

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fms_iot_admin/auths/signup-page.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();

  bool _obscure = true;
  bool _busy = false;
  bool _staySignedIn = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  String? _validateEmail(String? v) {
    if (v == null || v.trim().isEmpty) return 'Email is required';
    final re = RegExp(r'^[^@]+@[^@]+\.[^@]+$');
    if (!re.hasMatch(v.trim())) return 'Enter a valid email';
    return null;
  }

  String? _validatePass(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    if (v.length < 6) return 'Min 6 characters';
    return null;
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (kIsWeb) {
        await FirebaseAuth.instance.setPersistence(
          _staySignedIn ? Persistence.LOCAL : Persistence.SESSION,
        );
      }
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _pass.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Signed in')));
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? e.code);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (_validateEmail(email) != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your email first')),
      );
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reset link sent to $email')),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? e.code)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // Less glare without changing your global theme
    final paneBgLeftA = _darken(cs.primary, .18);
    final paneBgLeftB = _darken(cs.primaryContainer, .34);
    final paneBgRightA = _mix(cs.surface, cs.surfaceVariant, .12);
    final paneBgRightB = _mix(cs.surface, cs.surfaceVariant, .18);
    final cardTint = _mix(cs.surface, cs.surfaceVariant, .14);

    return Scaffold(
      body: Row(
        children: [
          // Left brand pane (kept, but darker)
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [paneBgLeftA, paneBgLeftB],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                      top: -80,
                      left: -60,
                      child: _circle(240, Colors.white.withOpacity(0.05))),
                  Positioned(
                      bottom: -70,
                      right: -50,
                      child: _circle(300, Colors.white.withOpacity(0.05))),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 42),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.water_rounded,
                                size: 56, color: cs.onPrimary),
                            const SizedBox(height: 12),
                            Text(
                              'Fishpond Hybrid DSS',
                              style: Theme.of(context)
                                  .textTheme
                                  .displaySmall
                                  ?.copyWith(
                                color: cs.onPrimary,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Operational insights. Safer ponds. Smarter decisions.',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                  color: cs.onPrimary.withOpacity(0.9)),
                            ),
                            const SizedBox(height: 16),
                            _bullet('Secure admin access', cs),
                            _bullet('Realtime telemetry & overrides', cs),
                            _bullet('Hybrid DSS risk scoring', cs),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Right auth pane (also dimmed)
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [paneBgRightA, paneBgRightB],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Card(
                    elevation: 0.7,
                    color: cardTint,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: cs.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                      child: Form(
                        key: _form,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // header
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: cs.primaryContainer.withOpacity(.85),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(Icons.water_rounded,
                                      size: 36,
                                      color: cs.onPrimaryContainer),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Fishpond Hybrid DSS',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                            fontWeight: FontWeight.w700)),
                                    Text('Admin Console',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                            color:
                                            cs.onSurfaceVariant)),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // error
                            AnimatedSwitcher(
                              duration:
                              const Duration(milliseconds: 200),
                              child: _error == null
                                  ? const SizedBox.shrink()
                                  : Container(
                                key: const ValueKey('err'),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: cs.errorContainer,
                                  borderRadius:
                                  BorderRadius.circular(10),
                                ),
                                child: Text(_error!,
                                    style: TextStyle(
                                        color: cs.onErrorContainer,
                                        fontSize: 13)),
                              ),
                            ),
                            if (_error != null) const SizedBox(height: 8),

                            // fields
                            TextFormField(
                              controller: _email,
                              enabled: !_busy,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [
                                AutofillHints.username,
                                AutofillHints.email
                              ],
                              validator: _validateEmail,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon:
                                Icon(Icons.mail_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _pass,
                              enabled: !_busy,
                              obscureText: _obscure,
                              autofillHints: const [
                                AutofillHints.password
                              ],
                              onFieldSubmitted: (_) => _submit(),
                              validator: _validatePass,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon:
                                const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  tooltip: _obscure
                                      ? 'Show password'
                                      : 'Hide password',
                                  icon: Icon(_obscure
                                      ? Icons.visibility_off
                                      : Icons.visibility),
                                  onPressed: () => setState(
                                          () => _obscure = !_obscure),
                                ),
                              ),
                            ),

                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Checkbox(
                                  value: _staySignedIn,
                                  onChanged: _busy
                                      ? null
                                      : (v) => setState(() =>
                                  _staySignedIn = v ?? true),
                                  materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                                ),
                                const Text('Stay signed in'),
                                const Spacer(),
                                TextButton(
                                  onPressed:
                                  _busy ? null : _resetPassword,
                                  child: const Text('Forgot password?'),
                                ),
                              ],
                            ),

                            const SizedBox(height: 6),
                            FilledButton.icon(
                              onPressed: _busy ? null : _submit,
                              icon: const Icon(Icons.login_rounded),
                              label: Text(_busy
                                  ? 'Signing in…'
                                  : 'Sign In'),
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                _darken(cs.primary, .05),
                              ),
                            ),

                            const Divider(height: 28),
                            Row(
                              children: [
                                const Text('New here?'),
                                const Spacer(),
                                OutlinedButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                      const SignUpPage(),
                                    ),
                                  ),
                                  icon: const Icon(
                                      Icons.person_add_alt_1),
                                  label: const Text('Create account'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.center,
                              child: Text(
                                '© ${DateTime.now().year} Fishpond DSS',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                    color: cs.onSurfaceVariant),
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
          ),
        ],
      ),
    );
  }

  // --- tiny helpers for color tuning ---
  Color _darken(Color c, double amt) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness - amt).clamp(0.0, 1.0))
        .toColor();
  }

  Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  Widget _circle(double size, Color color) => Container(
    width: size,
    height: size,
    decoration:
    BoxDecoration(color: color, shape: BoxShape.circle),
  );

  Widget _bullet(String text, ColorScheme cs) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Icon(Icons.check_circle_outline,
            size: 18, color: cs.onPrimary.withOpacity(.95)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
                color: cs.onPrimary.withOpacity(.95)),
          ),
        ),
      ],
    ),
  );
}
