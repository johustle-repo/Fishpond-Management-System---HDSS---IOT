// lib/screens/settings.dart
// Fishpond Admin — Settings (Account → Notifications → Sensor ranges)
// Polished layout, responsive grid, role gating, Firestore-backed.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _form = GlobalKey<FormState>();

  // Threshold controllers
  final tMin = TextEditingController();
  final tMax = TextEditingController();
  final phMin = TextEditingController();
  final phMax = TextEditingController();
  final doMin = TextEditingController();
  final tdsMax = TextEditingController();
  final envTMin = TextEditingController();
  final envTMax = TextEditingController();
  final humMin = TextEditingController();
  final humMax = TextEditingController();
  final nh3Max = TextEditingController();

  // Alert prefs
  bool sendEmail = true;
  bool sendPush = true;
  bool aggAlerts = true;
  final aggWindow = TextEditingController(text: '10');

  // Account
  final displayName = TextEditingController();

  // UI/State
  bool _saving = false;
  bool _hydrated = false;
  bool _canEdit = false;
  String _roleLabel = '—';

  DocumentReference<Map<String, dynamic>> get _ref =>
      FirebaseFirestore.instance.collection('settings').doc('app');

  @override
  void initState() {
    super.initState();
    final u = FirebaseAuth.instance.currentUser;
    displayName.text = u?.displayName ?? '';
    _resolveRole();
  }

  @override
  void dispose() {
    for (final c in [
      tMin,
      tMax,
      phMin,
      phMax,
      doMin,
      tdsMax,
      envTMin,
      envTMax,
      humMin,
      humMax,
      nh3Max,
      aggWindow,
      displayName,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /* ───────────────────── Role / permission ───────────────────── */

  Future<void> _resolveRole() async {
    final user = FirebaseAuth.instance.currentUser;
    String role = '';

    // Prefer Firestore role
    try {
      if (user != null) {
        final snap =
        await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        role = (snap.data()?['role'] ?? '').toString().trim().toLowerCase();
      }
    } catch (_) {}

    // Fallback to custom claims
    if (role.isEmpty) {
      try {
        final token = await user?.getIdTokenResult(true);
        final claim =
        (token?.claims?['role'] ?? token?.claims?['user_role'] ?? '').toString();
        role = claim.trim().toLowerCase();
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _roleLabel = role.isEmpty ? '—' : role[0].toUpperCase() + role.substring(1);
      _canEdit = role == 'admin' || role == 'owner';
    });
  }

  /* ───────────────────── Defaults / hydrate ───────────────────── */

  Map<String, dynamic> _defaults() => {
    'thresholds': {
      'tempMin': 22.0,
      'tempMax': 30.0,
      'phMin': 7.0,
      'phMax': 9.0,
      'doMin': 5.0,
      'tdsMax': 1000.0,
      'envTempMin': 20.0,
      'envTempMax': 35.0,
      'humidityMin': 40.0,
      'humidityMax': 75.0,
      'nh3Max': 1.0,
    },
    'alerts': {
      'sendEmail': true,
      'sendPush': true,
      'aggregate': true,
      'windowMin': 10,
    },
    'updatedAt': FieldValue.serverTimestamp(),
  };

  void _hydrateOnce(Map<String, dynamic> m) {
    if (_hydrated) return;
    final th = (m['thresholds'] as Map?) ?? {};
    tMin.text = _fmt(th['tempMin']);
    tMax.text = _fmt(th['tempMax']);
    phMin.text = _fmt(th['phMin']);
    phMax.text = _fmt(th['phMax']);
    doMin.text = _fmt(th['doMin']);
    tdsMax.text = _fmt(th['tdsMax'], f: 0);
    envTMin.text = _fmt(th['envTempMin']);
    envTMax.text = _fmt(th['envTempMax']);
    humMin.text = _fmt(th['humidityMin'], f: 0);
    humMax.text = _fmt(th['humidityMax'], f: 0);
    nh3Max.text = _fmt(th['nh3Max']);

    final al = (m['alerts'] as Map?) ?? {};
    sendEmail = (al['sendEmail'] ?? true) == true;
    sendPush = (al['sendPush'] ?? true) == true;
    aggAlerts = (al['aggregate'] ?? true) == true;
    aggWindow.text = ((al['windowMin'] ?? 10)).toString();

    _hydrated = true;
  }

  /* ───────────────────── Actions / helpers ───────────────────── */

  String _fmt(num? v, {int f = 2}) => v == null ? '' : v.toStringAsFixed(f);
  double? _num(TextEditingController c) => double.tryParse(c.text.trim());

  void _toast(String msg, {bool err = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: err ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
        content: Text(msg),
      ),
    );
  }

  Future<void> _save() async {
    if (!_canEdit) return;
    if (!_form.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      await _ref.set({
        'thresholds': {
          'tempMin': _num(tMin),
          'tempMax': _num(tMax),
          'phMin': _num(phMin),
          'phMax': _num(phMax),
          'doMin': _num(doMin),
          'tdsMax': _num(tdsMax),
          'envTempMin': _num(envTMin),
          'envTempMax': _num(envTMax),
          'humidityMin': _num(humMin),
          'humidityMax': _num(humMax),
          'nh3Max': _num(nh3Max),
        },
        'alerts': {
          'sendEmail': sendEmail,
          'sendPush': sendPush,
          'aggregate': aggAlerts,
          'windowMin': int.tryParse(aggWindow.text.trim()) ?? 10,
        },
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': FirebaseAuth.instance.currentUser?.uid,
      }, SetOptions(merge: true));
      _toast('Settings saved');
    } catch (e) {
      _toast('Save failed: $e', err: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetDefaults() async {
    if (!_canEdit) return;
    try {
      await _ref.set(_defaults(), SetOptions(merge: true));
      _hydrated = false;
      _toast('Defaults restored');
    } catch (e) {
      _toast('Reset failed: $e', err: true);
    }
  }

  Future<void> _testAlert() async {
    try {
      await FirebaseFirestore.instance.collection('notifications').add({
        'name': 'Fishpond CRITICAL Alert (test)',
        'description': 'Demo alert generated from Settings.',
        'status': 'CRITICAL',
        'timestamp': FieldValue.serverTimestamp(),
      });
      _toast('Test alert queued to /notifications');
    } catch (e) {
      _toast('Test alert failed: $e', err: true);
    }
  }

  Future<void> _saveDisplayName() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final name = displayName.text.trim();
    try {
      await user.updateDisplayName(name);
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'fullName': name}, SetOptions(merge: true));
      _toast('Display name updated');
      setState(() {});
    } catch (e) {
      _toast('Update failed: $e', err: true);
    }
  }

  /* ───────────────────── UI ───────────────────── */

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
      children: [
        // HERO BAND
        _HeroBand(
          title: 'Settings',
          subtitle: 'Manage your profile, alerts & safe operating ranges',
          rightChild: FilledButton.icon(
            onPressed: _canEdit && !_saving ? _save : null,
            icon: _saving
                ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
                : const Icon(Icons.save_rounded),
            label: const Text('Save'),
          ),
          roleChip: _roleChip(_roleLabel),
        ),
        const SizedBox(height: 14),

        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _ref.snapshots(),
          builder: (context, snap) {
            if (snap.hasError) {
              return _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Failed to load settings: ${snap.error}',
                      style: const TextStyle(color: Colors.red)),
                ),
              );
            }
            if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
              return _GlassCard(
                child: SizedBox(
                  height: 120,
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        CircularProgressIndicator(),
                        SizedBox(width: 12),
                        Text('Loading…'),
                      ],
                    ),
                  ),
                ),
              );
            }

            final data = snap.data?.data() ?? _defaults();
            _hydrateOnce(data);
            final updatedAt = _asWhen(data['updatedAt']);

            return Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1) ACCOUNT (TOP)
                  _GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionHeader(
                          icon: Icons.verified_user_rounded,
                          title: 'Your account',
                          subtitle: 'Profile & session',
                          trailing: Text('Last updated $updatedAt',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: Colors.black54)),
                        ),
                        const SizedBox(height: 12),
                        _AccountRow(),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: displayName,
                                decoration: const InputDecoration(
                                  labelText: 'Display name',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: _saveDisplayName,
                              icon: const Icon(Icons.save_as_rounded),
                              label: const Text('Update'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 2) ALERTS & NOTIFICATIONS (MIDDLE)
                  _GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionHeader(
                          icon: Icons.campaign_rounded,
                          title: 'Alert & notification preferences',
                          subtitle:
                          'Choose how notifications are delivered and deduplicated.',
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _toggle('Email alerts', sendEmail, (v) {
                              setState(() => sendEmail = v);
                            }, enabled: _canEdit),
                            _toggle('In-app (push) alerts', sendPush, (v) {
                              setState(() => sendPush = v);
                            }, enabled: _canEdit),
                            _toggle('Aggregate similar alerts', aggAlerts, (v) {
                              setState(() => aggAlerts = v);
                            }, enabled: _canEdit),
                            SizedBox(
                              width: 170,
                              child: _numField('Window', 'min', aggWindow,
                                  decimals: 0, enabled: _canEdit),
                            ),
                            OutlinedButton.icon(
                              onPressed: _testAlert,
                              icon: const Icon(Icons.sms_failed_outlined),
                              label: const Text('Send test alert'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 3) SAFE RANGES (BOTTOM)
                  _GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionHeader(
                          icon: Icons.tune_rounded,
                          title: 'Safe ranges',
                          subtitle:
                          'Acceptable bands used by the DSS and alerting logic.',
                        ),
                        const SizedBox(height: 10),
                        _ResponsiveGrid(children: [
                          _numField('Water temp min', '°C', tMin, enabled: _canEdit),
                          _numField('Water temp max', '°C', tMax, enabled: _canEdit),
                          _numField('pH min', '', phMin, enabled: _canEdit),
                          _numField('pH max', '', phMax, enabled: _canEdit),
                          _numField('DO min', 'mg/L', doMin, enabled: _canEdit),
                          _numField('TDS max', 'ppm', tdsMax,
                              decimals: 0, enabled: _canEdit),
                          _numField('Env temp min', '°C', envTMin, enabled: _canEdit),
                          _numField('Env temp max', '°C', envTMax, enabled: _canEdit),
                          _numField('Humidity min', '%', humMin,
                              decimals: 0, enabled: _canEdit),
                          _numField('Humidity max', '%', humMax,
                              decimals: 0, enabled: _canEdit),
                          _numField('NH₃ max', 'ppm', nh3Max, enabled: _canEdit),
                        ]),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: _canEdit ? _resetDefaults : null,
                              icon: const Icon(Icons.restore_rounded),
                              label: const Text('Reset defaults'),
                            ),
                            const Spacer(),
                            Text('Doc: /settings/app',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  /* ─────────── Field widgets ─────────── */

  Widget _numField(String label, String unit, TextEditingController c,
      {bool enabled = true, int decimals = 2}) {
    String? validator(String? v) {
      if (v == null || v.trim().isEmpty) return 'Required';
      if (double.tryParse(v.trim()) == null) return 'Enter a number';
      return null;
    }

    return TextFormField(
      controller: c,
      enabled: enabled,
      validator: validator,
      keyboardType:
      const TextInputType.numberWithOptions(decimal: true, signed: false),
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit.isEmpty ? null : unit,
        isDense: true,
        prefixIcon: const Icon(Icons.tune_rounded),
      ),
    );
  }

  Widget _toggle(
      String label,
      bool value,
      ValueChanged<bool> onChanged, {
        bool enabled = true,
      }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8E0F5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch(value: value, onChanged: enabled ? onChanged : null),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _roleChip(String role) {
    final r = role.isEmpty ? '—' : role;
    final c = (r.toLowerCase() == 'admin' || r.toLowerCase() == 'owner')
        ? const Color(0xFF16A34A)
        : const Color(0xFF64748B);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withOpacity(.45)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.admin_panel_settings, size: 16, color: c),
        const SizedBox(width: 6),
        Text(r, style: TextStyle(color: c, fontWeight: FontWeight.w800)),
      ]),
    );
  }

  String _asWhen(dynamic ts) {
    if (ts is Timestamp) {
      final t = ts.toDate();
      final d = DateTime.now().difference(t);
      if (d.inMinutes < 1) return 'just now';
      if (d.inMinutes < 60) return '${d.inMinutes}m ago';
      if (d.inHours < 24) return '${d.inHours}h ago';
      return '${d.inDays}d ago';
    }
    return '—';
  }
}

/* ───────────────────── Pretty sections / cards ───────────────────── */

class _HeroBand extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget rightChild;
  final Widget roleChip;
  const _HeroBand({
    required this.title,
    required this.subtitle,
    required this.rightChild,
    required this.roleChip,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white, cs.surfaceVariant.withOpacity(.55)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withOpacity(.85),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.settings_suggest_rounded,
                  size: 28, color: cs.onPrimaryContainer),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(title,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w900)),
                    const SizedBox(width: 8),
                    roleChip,
                  ]),
                  Text(subtitle,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(color: Colors.black54)),
                ],
              ),
            ),
            rightChild,
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cs.primaryContainer.withOpacity(.85),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: cs.onPrimaryContainer),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w900)),
              Text(subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: Colors.black54)),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant),
          color: Colors.white.withOpacity(.66),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.04),
              blurRadius: 12,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.all(14),
        child: child,
      ),
    );
  }
}

class _ResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  const _ResponsiveGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final cols = w >= 980 ? 3 : w >= 640 ? 2 : 1;
      const gap = 12.0;
      final itemW = (w - (cols - 1) * gap) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: 10,
        children: children.map((e) => SizedBox(width: itemW, child: e)).toList(),
      );
    });
  }
}

/* ───────────────────── Account row ───────────────────── */

class _AccountRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? '—';
    final initial = email.isNotEmpty ? email[0].toUpperCase() : '?';
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, cs.surfaceVariant.withOpacity(.5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8E0F5)),
      ),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cs.primary, cs.secondary],
              ),
              shape: BoxShape.circle,
            ),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.transparent,
              child:
              Text(initial, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(email, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('Signed in', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}
