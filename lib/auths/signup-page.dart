// lib/pages/sign_up_page.dart
// Minimal, professional sign-up (dimmed) — form on LEFT, brand on RIGHT.

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fms_iot_admin/auths/signin-page.dart';
import 'package:fms_iot_admin/auths/verify-email.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();

  bool _busy = false;
  bool _obscure1 = true;
  bool _obscure2 = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validateName(String? v) {
    if (v == null || v.trim().isEmpty) return 'Full name is required';
    if (v.trim().length < 2) return 'Too short';
    return null;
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

  String? _validateConfirm(String? v) {
    if (v == null || v.isEmpty) return 'Confirm your password';
    if (v != _pass.text) return 'Passwords do not match';
    return null;
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });

    try {
      // 1) Create user
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _email.text.trim(),
        password: _pass.text,
      );

      // 2) Update display name
      await cred.user?.updateDisplayName(_name.text.trim());

      // 3) Save profile in Firestore
      final uid = cred.user!.uid;
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'uid': uid,
        'fullName': _name.text.trim(),
        'email': _email.text.trim(),
        'role': 'user', // promote to 'admin' manually if needed
        'provider': 'password',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // 4) Send verification + go to verify screen
      await cred.user?.sendEmailVerification();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const VerifyEmailPage()),
            (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? e.code);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // match the dimmed sign-in style
    final leftPaneA  = _mix(cs.surface, cs.surfaceVariant, .12); // form side bg
    final leftPaneB  = _mix(cs.surface, cs.surfaceVariant, .18);
    final rightPaneA = _darken(cs.primary, .18);                 // brand side bg
    final rightPaneB = _darken(cs.primaryContainer, .34);
    final cardTint   = _mix(cs.surface, cs.surfaceVariant, .12);

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, c) {
          final wide = c.maxWidth >= 960;

          return Row(
            children: [
              // LEFT: Sign-up form (your request)
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [leftPaneA, leftPaneB],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Stack(
                          children: [
                            Card(
                              elevation: 0.7,
                              color: cardTint,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                                side: BorderSide(color: cs.outlineVariant),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                                child: Theme(
                                  data: Theme.of(context).copyWith(
                                    inputDecorationTheme: InputDecorationTheme(
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: cs.outlineVariant),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: cs.outlineVariant),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: cs.primary, width: 1.6),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    ),
                                  ),
                                  child: AutofillGroup(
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
                                                child: Icon(Icons.water_rounded, size: 36, color: cs.onPrimaryContainer),
                                              ),
                                              const SizedBox(width: 12),
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text('Create your account',
                                                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                                                  Text('Fishpond Hybrid DSS • Admin',
                                                      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
                                                ],
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 16),

                                          // error (compact)
                                          AnimatedSwitcher(
                                            duration: const Duration(milliseconds: 200),
                                            child: _error == null
                                                ? const SizedBox.shrink()
                                                : Container(
                                              key: const ValueKey('err'),
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: cs.errorContainer,
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Text(_error!, style: TextStyle(color: cs.onErrorContainer, fontSize: 13)),
                                            ),
                                          ),
                                          if (_error != null) const SizedBox(height: 8),

                                          // fields
                                          TextFormField(
                                            controller: _name,
                                            enabled: !_busy,
                                            textCapitalization: TextCapitalization.words,
                                            autofillHints: const [AutofillHints.name],
                                            validator: _validateName,
                                            decoration: const InputDecoration(
                                              labelText: 'Full name',
                                              prefixIcon: Icon(Icons.person_outline_rounded),
                                            ),
                                          ),
                                          const SizedBox(height: 10),

                                          TextFormField(
                                            controller: _email,
                                            enabled: !_busy,
                                            keyboardType: TextInputType.emailAddress,
                                            autofillHints: const [AutofillHints.username, AutofillHints.email],
                                            validator: _validateEmail,
                                            decoration: const InputDecoration(
                                              labelText: 'Email',
                                              prefixIcon: Icon(Icons.mail_outline_rounded),
                                            ),
                                          ),
                                          const SizedBox(height: 10),

                                          TextFormField(
                                            controller: _pass,
                                            enabled: !_busy,
                                            obscureText: _obscure1,
                                            autofillHints: const [AutofillHints.newPassword],
                                            validator: _validatePass,
                                            decoration: InputDecoration(
                                              labelText: 'Password',
                                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                                              suffixIcon: IconButton(
                                                tooltip: _obscure1 ? 'Show password' : 'Hide password',
                                                icon: Icon(_obscure1 ? Icons.visibility_off : Icons.visibility),
                                                onPressed: () => setState(() => _obscure1 = !_obscure1),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 10),

                                          TextFormField(
                                            controller: _confirm,
                                            enabled: !_busy,
                                            obscureText: _obscure2,
                                            validator: _validateConfirm,
                                            onFieldSubmitted: (_) => _submit(),
                                            decoration: InputDecoration(
                                              labelText: 'Confirm password',
                                              prefixIcon: const Icon(Icons.lock_person_outlined),
                                              suffixIcon: IconButton(
                                                tooltip: _obscure2 ? 'Show password' : 'Hide password',
                                                icon: Icon(_obscure2 ? Icons.visibility_off : Icons.visibility),
                                                onPressed: () => setState(() => _obscure2 = !_obscure2),
                                              ),
                                            ),
                                          ),

                                          const SizedBox(height: 12),
                                          FilledButton.icon(
                                            onPressed: _busy ? null : _submit,
                                            icon: _busy
                                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                                : const Icon(Icons.check_circle_rounded),
                                            label: const Text('Create account'),
                                            style: FilledButton.styleFrom(
                                              minimumSize: const Size.fromHeight(44),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                              backgroundColor: _darken(cs.primary, .06),
                                            ),
                                          ),

                                          const SizedBox(height: 12),
                                          Row(
                                            children: [
                                              const Text('Already have an account?'),
                                              const Spacer(),
                                              TextButton.icon(
                                                onPressed: _busy
                                                    ? null
                                                    : () => Navigator.of(context).pushReplacement(
                                                  MaterialPageRoute(builder: (_) => const SignInPage()),
                                                ),
                                                icon: const Icon(Icons.login_rounded),
                                                label: const Text('Sign in'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // loading veil
                            if (_busy)
                              Positioned.fill(
                                child: AbsorbPointer(
                                  child: AnimatedOpacity(
                                    duration: const Duration(milliseconds: 150),
                                    opacity: 0.5,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: cs.surface.withOpacity(0.6),
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      alignment: Alignment.center,
                                      child: const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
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

              // RIGHT: Brand pane (only on wide screens)
              if (wide)
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [rightPaneA, rightPaneB],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(top: -80, left: -60, child: _circle(240, Colors.white.withOpacity(0.05))),
                        Positioned(bottom: -70, right: -50, child: _circle(300, Colors.white.withOpacity(0.05))),
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 42),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.water_rounded, size: 56, color: cs.onPrimary),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Fishpond Hybrid DSS',
                                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                      color: cs.onPrimary,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Create an admin account to manage telemetry, configuration and alerts.',
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      color: cs.onPrimary.withOpacity(0.9),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _bullet('Realtime telemetry & overrides', cs),
                                  _bullet('Hybrid DSS risk scoring', cs),
                                  _bullet('Granular config per pond', cs),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  // --- helpers for the dimmed palette + bullets ---
  Color _darken(Color c, double amt) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness - amt).clamp(0.0, 1.0)).toColor();
  }

  Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  Widget _circle(double size, Color color) => Container(
    width: size, height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  Widget _bullet(String text, ColorScheme cs) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Icon(Icons.check_circle_outline, size: 18, color: cs.onPrimary.withOpacity(.95)),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: cs.onPrimary.withOpacity(.95)))),
      ],
    ),
  );
}
