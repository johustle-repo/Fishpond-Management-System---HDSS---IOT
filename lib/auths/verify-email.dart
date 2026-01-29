// lib/pages/verify_email_page.dart
// Verify-email screen with reliable sending (ActionCodeSettings) and solid “I’ve verified” flow.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({super.key});

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  bool _sending = false;
  bool _checking = false;
  String? _msg;
  Timer? _autoPoll; // polls for a short time after resend

  @override
  void dispose() {
    _autoPoll?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() {
      _sending = true;
      _msg = null;
    });

    try {
      // Optional: localize the email template
      await FirebaseAuth.instance.setLanguageCode('en');

      // Use current origin so it matches an Authorized Domain for web.
      // Make sure you added this origin in Firebase Console -> Auth -> Settings -> Authorized domains.
      final origin = Uri.base.origin; // e.g. http://localhost:port or https://your-project.web.app
      final action = ActionCodeSettings(
        url: '$origin/',        // Redirect anywhere on your site; AuthGate will handle the rest
        handleCodeInApp: false, // fine for web verify; true also works if you prefer
      );

      await user.sendEmailVerification(action);

      if (!mounted) return;
      _snack('Verification email sent to ${user.email}');
      setState(() {
        _msg = 'Verification email sent to ${user.email}. Check your inbox (and spam).';
      });

      // Start a short auto-poll so the user doesn’t need to keep tapping “Continue”.
      _startAutoPoll();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      // Common issues: auth/invalid-continue-uri, auth/unauthorized-continue-uri
      _snack(e.message ?? e.code, error: true);
      setState(() => _msg = e.message ?? e.code);
    } catch (e) {
      if (!mounted) return;
      _snack('Failed to send email: $e', error: true);
      setState(() => _msg = e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _startAutoPoll() {
    _autoPoll?.cancel();
    // Poll every 8s up to ~1 min (8 * 7 = 56s)
    int hits = 0;
    _autoPoll = Timer.periodic(const Duration(seconds: 8), (t) async {
      hits++;
      final ok = await _checkVerified(silent: true);
      if (ok || hits >= 7) {
        t.cancel();
      }
    });
  }

  Future<void> _continue() async {
    await _checkVerified(silent: false);
  }

  /// Returns true if verified; shows snack / message when !silent.
  Future<bool> _checkVerified({required bool silent}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    setState(() {
      _checking = true;
      if (!silent) _msg = null;
    });

    try {
      // Refresh the user and token.
      await user.reload();
      await FirebaseAuth.instance.currentUser?.getIdToken(true);

      final refreshed = FirebaseAuth.instance.currentUser;
      if (!mounted) return false;

      if (refreshed != null && refreshed.emailVerified) {
        if (!silent) _snack('Email verified. Welcome!');
        // Prefer to pop back to AuthGate; if there is no back stack, pushReplacementNamed.
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        } else {
          Navigator.of(context).pushReplacementNamed('/');
        }
        return true;
      }

      if (!silent) {
        setState(() {
          _msg =
          'Still not verified. Please tap the link in your email, then press Continue.';
        });
      }
      return false;
    } catch (e) {
      if (!mounted) return false;
      if (!silent) _snack('Check failed: $e', error: true);
      return false;
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final email = FirebaseAuth.instance.currentUser?.email ?? '(no email)';

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              elevation: 0.8,
              color: Color.lerp(cs.surface, cs.surfaceVariant, .12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: cs.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: cs.primaryContainer.withOpacity(.9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.mark_email_unread_rounded,
                            size: 28,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Verify your email',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              email,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'We’ve sent a verification link to your email. '
                          'You must verify before accessing the admin panel.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),

                    if (_msg != null)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cs.secondaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _msg!,
                          style: TextStyle(
                            color: cs.onSecondaryContainer,
                            fontSize: 13,
                          ),
                        ),
                      ),

                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _sending ? null : _resend,
                          icon: _sending
                              ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                              : const Icon(Icons.refresh_rounded),
                          label: const Text('Resend email'),
                        ),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: _checking ? null : _continue,
                          icon: _checking
                              ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                              : const Icon(Icons.check_circle_rounded),
                          label: const Text('I’ve verified — Continue'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () async {
                        await FirebaseAuth.instance.signOut();
                      },
                      child: const Text('Sign out'),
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

  void _snack(String msg, {bool error = false}) {
    final color = error ? const Color(0xFFDC2626) : const Color(0xFF16A34A);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
        content: Text(msg),
      ),
    );
  }
}
