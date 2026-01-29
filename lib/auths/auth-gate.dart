// lib/auth/auth_gate.dart
// Role-aware AuthGate for Flutter Web + Firebase.
// - If signed out  → SignInPage
// - If unverified  → VerifyEmailPage
// - If verified:
//     • Loads role from Firestore: users/{uid}.role
//     • If role ∈ allowedRoles → AdminPanel
//     • else → NoAccessPage

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fms_iot_admin/auths/signin-page.dart';
import 'package:fms_iot_admin/auths/verify-email.dart';
import '../screens/admin-screen.dart';


enum AppRole { admin, fisherman, caretaker, owner, unknown }

AppRole parseRole(String? raw) {
  final v = (raw ?? '').trim().toLowerCase();
  switch (v) {
    case 'admin':
      return AppRole.admin;
    case 'fisherman':
      return AppRole.fisherman;
    case 'caretaker':
      return AppRole.caretaker;
    case 'owner':
      return AppRole.owner;
    default:
      return AppRole.unknown;
  }
}

class AuthGate extends StatelessWidget {
  /// Which roles can pass through to the protected panel.
  final Set<AppRole> allowedRoles;

  /// The widget to show when a verified user lacks the required role.
  final Widget? noAccess;

  const AuthGate({
    super.key,
    this.allowedRoles = const {AppRole.admin}, // default: admin-only
    this.noAccess,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnap) {
        final user = authSnap.data;

        // 1) Not signed in
        if (user == null) {
          return const SignInPage();
        }

        // 2) Not verified
        if (!(user.emailVerified)) {
          return const VerifyEmailPage();
        }

        // 3) Verified → load role from Firestore
        final uid = user.uid;
        final ref = FirebaseFirestore.instance.collection('users').doc(uid);

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: ref.snapshots(),
          builder: (context, docSnap) {
            if (docSnap.hasError) {
              return _BlockingCard(
                title: 'Can’t load your role',
                message:
                'Firestore error: ${docSnap.error}\nPlease try again or contact the admin.',
                actions: [
                  TextButton(
                    onPressed: () => FirebaseAuth.instance.signOut(),
                    child: const Text('Sign out'),
                  ),
                ],
              );
            }

            if (!docSnap.hasData) {
              return const _FullSplash(message: 'Loading your access…');
            }

            final data = docSnap.data!.data();
            final role = parseRole(data?['role'] as String?);

            // 4) Allow/deny
            if (allowedRoles.contains(role)) {
              // ✅ has access
              return const AdminPanel();
            }

            // ❌ Verified but not allowed → No access
            return noAccess ?? NoAccessPage(currentRole: role);
          },
        );
      },
    );
  }
}

/* ---------------- No-Access UI (clean + minimal) ---------------- */

class NoAccessPage extends StatelessWidget {
  final AppRole currentRole;
  const NoAccessPage({super.key, required this.currentRole});

  String get roleLabel {
    switch (currentRole) {
      case AppRole.admin:
        return 'Admin';
      case AppRole.fisherman:
        return 'Fisherman';
      case AppRole.caretaker:
        return 'Caretaker';
      case AppRole.owner:
        return 'Owner';
      default:
        return 'Unknown';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            elevation: 0.8,
            color: Color.lerp(cs.surface, cs.surfaceVariant, .10),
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
                        child: Icon(Icons.lock_person_rounded,
                            size: 28, color: cs.onPrimaryContainer),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('No access',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          Text('Your role: $roleLabel',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'This section is restricted. If you think this is a mistake, ask an admin to update your role.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => FirebaseAuth.instance.signOut(),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Sign out'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            behavior: SnackBarBehavior.floating,
                            content: Text('Contact your admin to request access.'),
                          ),
                        ),
                        icon: const Icon(Icons.support_agent_rounded, size: 18),
                        label: const Text('Request access'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/* ---------------- Simple blocking / splash helpers ---------------- */

class _FullSplash extends StatelessWidget {
  final String message;
  const _FullSplash({required this.message});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const SizedBox(
              width: 18, height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            Text(message),
          ],
        ),
      ),
    );
  }
}

class _BlockingCard extends StatelessWidget {
  final String title;
  final String message;
  final List<Widget> actions;
  const _BlockingCard({required this.title, required this.message, required this.actions});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            elevation: 0.8,
            color: Color.lerp(cs.surface, cs.surfaceVariant, .10),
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
                        child: Icon(Icons.error_outline_rounded,
                            size: 28, color: cs.onPrimaryContainer),
                      ),
                      const SizedBox(width: 10),
                      Text(title,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(message, style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 12),
                  Row(children: actions),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
