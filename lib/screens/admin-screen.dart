// lib/screens/admin_panel.dart
// Fishpond Hybrid DSS — Admin (Flutter Web)
// Appearance-only refresh: frosted cards, softer bg, premium KPIs, tidy chips,
// calmer alerts, sharper sparklines. No logic/feature changes.

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:fms_iot_admin/screens/manage-users.dart';
import 'package:fms_iot_admin/screens/ponds-page.dart';
import 'package:fms_iot_admin/screens/sensor-data.dart';
import 'package:fms_iot_admin/screens/settings.dart';

import 'notification-screen.dart';

/*──────────────────────────── Theme tokens ────────────────────────────*/
class _Ui {
  static const double radius = 16;
  static const double tileRadius = 14;
  static const EdgeInsets pagePad = EdgeInsets.fromLTRB(24, 24, 24, 24);
}

class _Brand {
  static const Color railTop = Color(0xFF0F172A);
  static const Color railBottom = Color(0xFF172554);

  static const Color kpiBlue1 = Color(0xFF2563EB);
  static const Color kpiBlue2 = Color(0xFF4F46E5);
  static const Color kpiCyan1 = Color(0xFF0EA5E9);
  static const Color kpiCyan2 = Color(0xFF22D3EE);
  static const Color kpiWarn1 = Color(0xFFFF9A5C);
  static const Color kpiWarn2 = Color(0xFFFFD199);
  static const Color kpiGreen1 = Color(0xFF10B981);
  static const Color kpiGreen2 = Color(0xFF059669);
}

enum AdminTab { dashboard, users, sensors, settings, notifications, ponds }

/*──────────────────────────── Root panel ─────────────────────────────*/
class AdminPanel extends StatefulWidget {
  const AdminPanel({super.key});
  @override
  State<AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<AdminPanel> {
  AdminTab _tab = AdminTab.dashboard;
  bool _collapsed = false;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final scheme = base.colorScheme.copyWith(
      primary: const Color(0xFF3558D6),
      onPrimary: Colors.white,
      secondary: const Color(0xFF37B7C3),
      onSecondary: Colors.white,
      surface: const Color(0xFFF6F8FF),
      surfaceVariant: const Color(0xFFE7ECFA),
      outlineVariant: const Color(0xFFD3DAEE),
    );

    return Theme(
      data: base.copyWith(
        colorScheme: scheme,
        useMaterial3: true,
        textTheme: base.textTheme.apply(
          bodyColor: Colors.black87,
          displayColor: Colors.black87,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < 980;

          return Scaffold(
            drawer: narrow
                ? Drawer(
              child: _SidebarContent(
                expanded: true,
                tab: _tab,
                onSelect: (t) {
                  Navigator.pop(context);
                  setState(() => _tab = t);
                },
                onToggle: () {},
              ),
            )
                : null,
            body: Stack(
              children: [
                const _Background(),
                Row(
                  children: [
                    if (!narrow)
                      _CollapsibleSidebar(
                        collapsed: _collapsed,
                        child: _SidebarContent(
                          expanded: !_collapsed,
                          tab: _tab,
                          onSelect: (t) => setState(() => _tab = t),
                          onToggle: () => setState(() => _collapsed = !_collapsed),
                        ),
                      ),
                    if (!narrow) const VerticalDivider(width: 1),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1360),
                          child: Padding(
                            padding: _Ui.pagePad,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeInOut,
                              switchOutCurve: Curves.easeInOut,
                              child: _buildTab(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTab() {
    switch (_tab) {
      case AdminTab.dashboard:
        return const _DashboardPage();
      case AdminTab.users:
        return ManageUsersPage();
      case AdminTab.sensors:
        return SensorDataPage();
      case AdminTab.ponds:
        return ManagePondsPage();
      case AdminTab.notifications:
        return NotificationScreen();
      case AdminTab.settings:
        return SettingsScreen();
    }
  }
}

/*──────────────────────────── Sidebar ─────────────────────────────*/
class _CollapsibleSidebar extends StatelessWidget {
  final bool collapsed;
  final Widget child;
  const _CollapsibleSidebar({required this.collapsed, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: collapsed ? 88 : 264,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_Brand.railTop, _Brand.railBottom],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: child,
    );
  }
}

class _SidebarContent extends StatelessWidget {
  final bool expanded;
  final AdminTab tab;
  final ValueChanged<AdminTab> onSelect;
  final VoidCallback onToggle;

  const _SidebarContent({
    required this.expanded,
    required this.tab,
    required this.onSelect,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    Widget brand() {
      final cs = Theme.of(context).colorScheme;
      final logo = Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: cs.secondary,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: Icon(Icons.water_rounded, color: cs.onSecondary),
      );

      if (expanded) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 10, 10),
          child: Row(
            children: [
              logo,
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Fishpond Admin',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
              _SmallIconBtn(
                tooltip: 'Collapse',
                icon: Icons.chevron_left_rounded,
                onTap: onToggle,
              ),
            ],
          ),
        );
      } else {
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              logo,
              const SizedBox(height: 8),
              _SmallIconBtn(
                tooltip: 'Expand',
                icon: Icons.chevron_right_rounded,
                onTap: onToggle,
              ),
            ],
          ),
        );
      }
    }

    Widget item(AdminTab t, IconData ic, String label) {
      final selected = t == tab;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Material(
          color: selected ? Colors.white.withOpacity(.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(t),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: selected ? Colors.white : Colors.white.withOpacity(.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(ic, size: 18, color: selected ? _Brand.railBottom : Colors.white),
                  ),
                  if (expanded) ...[
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget signOutBtn() => Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        crossAxisAlignment: expanded ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
        children: [
          expanded
              ? OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFF334155)),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Sign out'),
          )
              : _SmallIconBtn(
            tooltip: 'Sign out',
            icon: Icons.logout_rounded,
            onTap: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
    );

    return SafeArea(
      right: false,
      child: Column(
        children: [
          brand(),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  item(AdminTab.dashboard, Icons.dashboard_rounded, 'Dashboard'),
                  item(AdminTab.users, Icons.people_alt_rounded, 'Manage Users'),
                  item(AdminTab.sensors, Icons.sensors_rounded, 'Sensor Data'),
                  item(AdminTab.ponds, Icons.water_sharp, 'Manage Ponds'),
                  item(AdminTab.notifications, Icons.notifications, 'Notifications'),
                  item(AdminTab.settings, Icons.settings_rounded, 'Settings'),
                ],
              ),
            ),
          ),
          const Divider(color: Color(0xFF334155), height: 1),
          signOutBtn(),
        ],
      ),
    );
  }
}

class _SmallIconBtn extends StatelessWidget {
  final String? tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  const _SmallIconBtn({this.tooltip, required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, size: 20, color: const Color(0xFFCBD5E1)),
      padding: EdgeInsets.zero,
      splashRadius: 18,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
    );
  }
}

/*──────────────────────────── Background / Section shell ─────────────*/
class _Background extends StatelessWidget {
  const _Background();
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFF9FBFF), Color(0xFFEEF3FF)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
        Positioned(top: -120, right: -80, child: _ring(420, const Color(0xFF6B8BFF).withOpacity(.10))),
        Positioned(bottom: -160, left: -120, child: _ring(520, const Color(0xFFA7E5F1).withOpacity(.11))),
      ],
    );
  }

  Widget _ring(double size, Color color) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, Colors.transparent]),
      ),
    ),
  );
}

class _SectionScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const _SectionScaffold({super.key, required this.title, required this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      key: key,
      children: [
        _TopBar(title: title, subtitle: subtitle),
        const SizedBox(height: 14),
        child,
        const SizedBox(height: 30),
        Text(
          '© ${DateTime.now().year} Fishpond DSS',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  final String title;
  final String subtitle;
  const _TopBar({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final badge = const _UserBadge();
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth > 720;
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54)),
          ],
        );

        if (wide) {
          return Row(children: [Expanded(child: heading), const SizedBox(width: 12), badge]);
        } else {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [heading, const SizedBox(height: 10), badge]);
        }
      },
    );
  }
}

class _UserBadge extends StatelessWidget {
  const _UserBadge({super.key});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? '—';
    final initial = (email.isNotEmpty ? email[0] : '?').toUpperCase();

    Future<String> _role() async {
      try {
        // Prefer custom claims if present
        final res = await user?.getIdTokenResult(true);
        final claims = res?.claims ?? {};
        final v = claims['role'] ?? claims['user_role'] ?? claims['custom:role'];
        if (v is String && v.trim().isNotEmpty) return v;
      } catch (_) {}

      // Fallback: read Firestore user doc
      try {
        if (user != null) {
          final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
          final r = (doc.data()?['role'] ?? '').toString().trim();
          if (r.isNotEmpty) return r;
        }
      } catch (_) {}

      // Final fallback
      return 'Caretaker';
    }

    return FutureBuilder<String>(
      future: _role(),
      builder: (context, snap) {
        final role = snap.data ?? 'Caretaker';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.70),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: cs.outlineVariant),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(.06), blurRadius: 14, offset: const Offset(0, 8))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
                radius: 12,
                backgroundColor: cs.primary,
                child: Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(email, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                Text(role, style: TextStyle(fontSize: 11, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(.7))),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

/*──────────────────────────── Dashboard ─────────*/
class _DashboardPage extends StatelessWidget {
  const _DashboardPage();

  // Streams
  Stream<int> _activePonds() =>
      FirebaseFirestore.instance.collection('ponds').snapshots().map((s) => s.size);

  Stream<int> _userCount() =>
      FirebaseFirestore.instance.collection('users').snapshots().map((s) => s.size);

  // Roles: Owner, Caretaker, Fishermen, Admin
  Stream<Map<String, int>> _userRoles() =>
      FirebaseFirestore.instance.collection('users').snapshots().map((s) {
        final map = <String, int>{
          'Owner': 0,
          'Caretaker': 0,
          'Fishermen': 0,
          'Admin': 0,
        };

        for (final d in s.docs) {
          final roleRaw = (d.data()['role'] ?? '').toString().trim().toLowerCase();

          // normalize various spellings
          final key = switch (roleRaw) {
            'owner' => 'Owner',
            'caretaker' => 'Caretaker',
            'fisher' || 'fisherman' || 'fishermen' => 'Fishermen',
            'admin' => 'Admin',
            _ => null,
          };

          if (key != null) {
            map[key] = (map[key] ?? 0) + 1;
          }
        }
        return map;
      });

  Stream<int> _telemetryCount() =>
      FirebaseDatabase.instance.ref('fishpond-mgmt-sensor-reading').onValue.map((e) => e.snapshot.children.length);

  Stream<Map<String, dynamic>?> _latest() =>
      FirebaseDatabase.instance.ref('fishpond-latest_data').onValue.map((e) {
        final v = e.snapshot.value;
        if (v is Map) return v.map((k, v) => MapEntry(k.toString(), v));
        return null;
      });

  Stream<List<Map<String, dynamic>>> _recentReadings({int limit = 120}) =>
      FirebaseDatabase.instance.ref('fishpond-mgmt-sensor-reading').limitToLast(limit).onValue.map((e) {
        final out = <Map<String, dynamic>>[];
        for (final c in e.snapshot.children) {
          final v = c.value;
          if (v is Map) out.add(v.map((k, v) => MapEntry(k.toString(), v)));
        }
        out.sort((a, b) {
          final ta = _parseTs(a['timestamp'])?.millisecondsSinceEpoch ?? 0;
          final tb = _parseTs(b['timestamp'])?.millisecondsSinceEpoch ?? 0;
          return ta.compareTo(tb);
        });
        return out;
      });

  // helpers
  static DateTime? _parseTs(dynamic ts) {
    DateTime? t;
    if (ts is int) t = DateTime.fromMillisecondsSinceEpoch(ts);
    if (ts is String) {
      t = DateTime.tryParse(ts);
      if (t == null && ts.contains(' ')) {
        final p = ts.split(' ');
        if (p.length == 2) {
          final d = p[0].split('-'), h = p[1].split(':');
          if (d.length >= 3 && h.length >= 2) {
            t = DateTime.tryParse('${d[0]}-${d[1]}-${d[2]}T${h[0]}:${h[1]}:${h.length > 2 ? h[2] : '00'}');
          }
        }
      }
    }
    return t;
  }

  String _since(dynamic ts) {
    final t = _parseTs(ts);
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 60) return '${d.inSeconds}s ago';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }

  String _asNum(dynamic v, {int frac = 2}) {
    final d = double.tryParse('${v ?? ''}');
    return d == null ? '—' : d.toStringAsFixed(frac);
  }

  String _fmtBig(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final rem = s.length - i;
      b.write(s[i]);
      if (rem > 1 && rem % 3 == 1) b.write(',');
    }
    return b.toString();
  }

  String _titleCase(String s) {
    if (s.isEmpty) return '—';
    final low = s.toLowerCase();
    return low[0].toUpperCase() + low.substring(1);
  }

  (Color, Color, IconData) _statusStyle(String s) {
    final k = s.toUpperCase();
    if (k.contains('ALERT')) {
      return (const Color(0xFFFF6B6B), const Color(0xFFFF8D8D), Icons.error_rounded);
    } else if (k.contains('WARN')) {
      return (const Color(0xFFFFA43A), const Color(0xFFFFC073), Icons.warning_amber_rounded);
    } else if (k.contains('SAFE') || k == 'OK') {
      return (const Color(0xFF22C55E), const Color(0xFF86EFAC), Icons.verified_rounded);
    }
    return (const Color(0xFF94A3B8), const Color(0xFFCBD5E1), Icons.help_rounded);
  }

  List<double> _smooth(List<double> v, {int window = 5}) {
    if (v.length <= 2) return v;
    final out = <double>[];
    for (int i = 0; i < v.length; i++) {
      final a = (i - window + 1).clamp(0, i);
      final b = i;
      double sum = 0;
      int n = 0;
      for (int j = a; j <= b; j++) {
        sum += v[j];
        n++;
      }
      out.add(sum / n);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final latestStream = _latest();

    return _SectionScaffold(
      title: 'Dashboard',
      subtitle: 'KPIs, users, and live telemetry',
      child: Column(
        children: [
          // KPI GRID
          LayoutBuilder(
            builder: (context, c) {
              final count = c.maxWidth >= 1200 ? 4 : c.maxWidth >= 720 ? 2 : 1;
              return GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: count,
                  mainAxisExtent: 96,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                ),
                children: [
                  _KpiTile(
                    icon: Icons.pool_rounded,
                    grad: const [_Brand.kpiBlue1, _Brand.kpiBlue2],
                    label: 'Active ponds',
                    value: StreamBuilder<int>(
                      stream: _activePonds(),
                      builder: (context, fs) {
                        return StreamBuilder<Map<String, dynamic>?>(
                          stream: latestStream,
                          builder: (context, latest) {
                            final n = (fs.data) ?? (latest.data != null ? 1 : 0);
                            return _AnimatedCount(end: n);
                          },
                        );
                      },
                    ),
                  ),
                  _KpiTile(
                    icon: Icons.timeline_rounded,
                    grad: const [_Brand.kpiCyan1, _Brand.kpiCyan2],
                    label: 'Readings',
                    value: StreamBuilder<int>(
                      stream: _telemetryCount(),
                      builder: (_, s) => Text(_fmtBig(s.data ?? 0)),
                    ),
                  ),
                  _KpiTile(
                    icon: Icons.warning_amber_rounded,
                    grad: const [_Brand.kpiWarn1, _Brand.kpiWarn2],
                    label: 'Current risk',
                    value: StreamBuilder<Map<String, dynamic>?>(
                      stream: latestStream,
                      builder: (_, snap) {
                        final r = _titleCase('${snap.data?['dss_status'] ?? ''}');
                        return Text(r.isEmpty ? '—' : r);
                      },
                    ),
                  ),
                  _KpiTile(
                    icon: Icons.people_alt_rounded,
                    grad: const [_Brand.kpiGreen1, _Brand.kpiGreen2],
                    label: 'Users',
                    value: StreamBuilder<int>(
                      stream: _userCount(),
                      builder: (_, s) => Text(_fmtBig(s.data ?? 0)),
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          // Live telemetry
          _HoverCard(
            child: StreamBuilder<Map<String, dynamic>?>(
              stream: latestStream,
              builder: (context, snap) {
                final m = snap.data;

                final header = Row(
                  children: [
                    Text('Live telemetry',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(width: 12),
                    const RtdbConnectionDot(),
                    const Spacer(),
                    if (m != null)
                      Text('Updated ${_since(m['timestamp'])}',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.black54)),
                  ],
                );

                if (m == null) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      header,
                      const SizedBox(height: 12),
                      const _Skeleton(height: 160),
                    ],
                  );
                }

                final temp = _asNum(m['temperature'] ?? m['water_temp']);
                final ph = _asNum(m['pHValue'] ?? m['phValue']);
                final doVal = _asNum(m['doValue']);
                final tds = _asNum(m['tdsValue']);
                final envTemp = _asNum(m['env_temp']);
                final envHum = _asNum(m['env_hum']);
                final nh3 = _asNum(m['ammoniaPPM'], frac: 0);
                final statusRaw = '${m['dss_status'] ?? ''}';
                final status = _titleCase(statusRaw);
                final warn = (m['warning_message'] ?? '').toString();
                final (w1, w2, _) = _statusStyle(statusRaw);

                Widget chip(String label, String value, IconData ic) =>
                    _MetricChip(label: label, value: value, icon: ic);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    header,
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        chip('Water °C', temp, Icons.thermostat_rounded),
                        chip('pH', ph, Icons.science_rounded),
                        chip('DO', doVal, Icons.bubble_chart_rounded),
                        chip('TDS', tds, Icons.waves_rounded),
                        chip('Env °C', envTemp, Icons.device_thermostat_rounded),
                        chip('Humidity', envHum, Icons.air_rounded),
                        chip('NH₃ (ppm)', nh3, Icons.coronavirus_rounded),
                        _StatusPill(status: status, c1: w1, c2: w2),
                      ],
                    ),
                    if (warn.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: status.toUpperCase() == 'ALERT' ? const Color(0xFFFFF0ED) : const Color(0xFFFFF8EA),
                          border: Border.all(
                              color: status.toUpperCase() == 'ALERT'
                                  ? const Color(0xFFFFC7BC)
                                  : const Color(0xFFFFDFB6)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.campaign_rounded, color: Colors.black54),
                                SizedBox(width: 8),
                                Text('Fishpond alert', style: TextStyle(fontWeight: FontWeight.w900)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(warn, style: const TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: [
                                TextButton.icon(
                                  onPressed: () => _toast(context, 'Alert acknowledged'),
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text('Acknowledge'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _toast(context, 'Open logs (wire to your logs screen)'),
                                  icon: const Icon(Icons.list_alt_rounded),
                                  label: const Text('View logs'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _toast(context, 'Muted for 2 hours'),
                                  icon: const Icon(Icons.notifications_off_outlined),
                                  label: const Text('Mute 2h'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // Charts
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _recentReadings(limit: 120),
            builder: (context, snap) {
              final rows = snap.data ?? const [];
              final temps = <double>[];
              final dos = <double>[];
              for (final r in rows) {
                final t = double.tryParse('${r['temperature'] ?? r['water_temp'] ?? ''}');
                final d = double.tryParse('${r['doValue'] ?? ''}');
                if (t != null) temps.add(t);
                if (d != null) dos.add(d);
              }
              return LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth >= 1100 ? (c.maxWidth - 14) / 2 : c.maxWidth;
                  return Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      SizedBox(
                        width: w,
                        child: _ChartCard(
                          title: 'Water temperature (°C)',
                          series: temps,
                          smoothSeries: _smooth(temps),
                          color: const Color(0xFF2563EB),
                          unit: '°C',
                          safeMin: 22,
                          safeMax: 30,
                        ),
                      ),
                      SizedBox(
                        width: w,
                        child: _ChartCard(
                          title: 'Dissolved Oxygen',
                          series: dos,
                          smoothSeries: _smooth(dos),
                          color: const Color(0xFF0EA5E9),
                          unit: '',
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),

          const SizedBox(height: 16),

          // Users by role
          StreamBuilder<Map<String, int>>(
            stream: _userRoles(),
            builder: (context, snap) => _RoleBreakdownCard(data: snap.data ?? const {}),
          ),
        ],
      ),
    );
  }
}

/*──────────────────────────── Reusable bits ───────────────────────*/
class _EmptyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String caption;
  const _EmptyCard({required this.icon, required this.title, required this.caption});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _HoverCard(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.primary,
              borderRadius: BorderRadius.circular(_Ui.tileRadius),
              boxShadow: [BoxShadow(color: cs.primary.withOpacity(.25), blurRadius: 18)],
            ),
            child: Icon(icon, color: cs.onPrimary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(caption, style: const TextStyle(color: Colors.black54)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Frosted “glass” with subtle hover lift.
class _HoverCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  const _HoverCard({required this.child, this.padding});
  @override
  State<_HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<_HoverCard> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_Ui.radius),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          transform: Matrix4.identity()..translate(0.0, _hover ? -1.0 : 0.0),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.70),
            borderRadius: BorderRadius.circular(_Ui.radius),
            border: Border.all(color: cs.outlineVariant),
            boxShadow: _hover
                ? [BoxShadow(color: Colors.black.withOpacity(.12), blurRadius: 22, offset: const Offset(0, 12))]
                : [BoxShadow(color: Colors.black.withOpacity(.06), blurRadius: 14, offset: const Offset(0, 8))],
          ),
          padding: widget.padding ?? const EdgeInsets.all(16),
          child: widget.child,
        ),
      ),
    );
  }
}

class _Skeleton extends StatefulWidget {
  final double height;
  const _Skeleton({this.height = 160});
  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _ac,
      builder: (_, __) {
        final g = LinearGradient(
          colors: [cs.outlineVariant.withOpacity(.25), Colors.white, cs.outlineVariant.withOpacity(.25)],
          stops: [0, (_ac.value * 0.6) + .2, 1],
        );
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(height: widget.height, decoration: BoxDecoration(gradient: g)),
        );
      },
    );
  }
}

class _AnimatedCount extends StatelessWidget {
  final int end;
  const _AnimatedCount({required this.end});
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: end.toDouble()),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutQuart,
      builder: (_, v, __) => Text(v.round().toString()),
    );
  }
}

/*──────── KPIs / Chips / Status ────────*/
class _KpiTile extends StatelessWidget {
  final IconData icon;
  final List<Color> grad;
  final String label;
  final Widget value;
  const _KpiTile({required this.icon, required this.grad, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return _HoverCard(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: grad),
              borderRadius: BorderRadius.circular(_Ui.tileRadius),
              boxShadow: [BoxShadow(color: grad.last.withOpacity(.28), blurRadius: 18)],
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DefaultTextStyle(
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1.02),
                  child: value,
                ),
                const SizedBox(height: 4),
                Text(label, style: TextStyle(color: Colors.black.withOpacity(.55), fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _MetricChip({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD8E0F5)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: Colors.black54),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
        const SizedBox(width: 6),
        const Text('·', style: TextStyle(color: Colors.black26)),
        const SizedBox(width: 6),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w900)),
      ]),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String status;
  final Color c1;
  final Color c2;
  const _StatusPill({required this.status, required this.c1, required this.c2});

  @override
  Widget build(BuildContext context) {
    final s = status.isEmpty ? '—' : status;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [c1.withOpacity(.16), c2.withOpacity(.16)]),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c2.withOpacity(.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.shield_rounded, size: 18),
          const SizedBox(width: 8),
          const Text('Status: ', style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
          Text(s, style: const TextStyle(fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

/*──────────────────────────── Charts ───────────────────────────────*/
class _ChartCard extends StatelessWidget {
  final String title;
  final List<double> series;
  final List<double>? smoothSeries;
  final Color color;
  final String unit;
  final double? safeMin;
  final double? safeMax;

  const _ChartCard({
    required this.title,
    required this.series,
    required this.color,
    required this.unit,
    this.smoothSeries,
    this.safeMin,
    this.safeMax,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final has = series.isNotEmpty;
    final min = has ? series.reduce((a, b) => a < b ? a : b) : 0;
    final max = has ? series.reduce((a, b) => a > b ? a : b) : 0;
    final avg = has ? (series.reduce((a, b) => a + b) / series.length) : 0;

    return _HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),

          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 180,
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  colors: [Colors.white, Colors.white.withOpacity(.92)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: has
                  ? _SparklineChart(
                values: series,
                smooth: smoothSeries,
                stroke: color,
                bandMin: safeMin,
                bandMax: safeMax,
              )
                  : const Center(child: Text('No data')),
            ),
          ),

          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              _StatMini(label: 'min', value: '${min.toStringAsFixed(2)}$unit'),
              _StatMini(label: 'avg', value: '${avg.toStringAsFixed(2)}$unit'),
              _StatMini(label: 'max', value: '${max.toStringAsFixed(2)}$unit'),
              if (safeMin != null && safeMax != null)
                _StatMini(label: 'safe', value: '${safeMin!.toStringAsFixed(0)}–${safeMax!.toStringAsFixed(0)}$unit'),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  final String label;
  final String value;
  const _StatMini({required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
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
          Text('$label: ', style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _SparklineChart extends StatelessWidget {
  final List<double> values;
  final List<double>? smooth;
  final Color stroke;
  final double? bandMin;
  final double? bandMax;

  const _SparklineChart({
    required this.values,
    required this.stroke,
    this.smooth,
    this.bandMin,
    this.bandMax,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SparkPainter(
        values: values,
        smooth: smooth,
        color: stroke,
        safeMin: bandMin,
        safeMax: bandMax,
      ),
      size: Size.infinite,
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> values;
  final List<double>? smooth;
  final Color color;
  final double? safeMin;
  final double? safeMax;

  _SparkPainter({
    required this.values,
    required this.color,
    this.smooth,
    this.safeMin,
    this.safeMax,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;

    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final range = (max - min) == 0 ? 1.0 : (max - min);
    final h = size.height;

    // light grid
    final grid = Paint()..color = const Color(0xFFE6ECFF)..strokeWidth = 1;
    for (int i = 1; i <= 3; i++) {
      final y = h * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // safe band
    if (safeMin != null && safeMax != null) {
      final yMin = h - ((safeMin!.clamp(min, max) - min) / range) * (h * .9);
      final yMax = h - ((safeMax!.clamp(min, max) - min) / range) * (h * .9);
      final top = yMax < yMin ? yMax : yMin;
      final bottom = yMax < yMin ? yMin : yMax;
      final rect = Rect.fromLTRB(0, top, size.width, bottom);
      final band = Paint()..color = const Color(0xFF10B981).withOpacity(.10);
      canvas.drawRect(rect, band);
    }

    // main line
    final path = Path();
    final step = size.width / (values.length - 1);
    for (int i = 0; i < values.length; i++) {
      final x = i * step;
      final y = h - ((values[i] - min) / range) * (h * .9);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..isAntiAlias = true;
    canvas.drawPath(path, stroke);

    // fill gradient
    final fillPath = Path.from(path)..lineTo(size.width, h)..lineTo(0, h)..close();
    final fill = Paint()
      ..shader = LinearGradient(
        colors: [color.withOpacity(.22), color.withOpacity(.04)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fill);

    // smooth overlay
    if (smooth != null && smooth!.length == values.length) {
      final p2 = Path();
      for (int i = 0; i < smooth!.length; i++) {
        final x = i * step;
        final y = h - ((smooth![i] - min) / range) * (h * .9);
        if (i == 0) {
          p2.moveTo(x, y);
        } else {
          p2.lineTo(x, y);
        }
      }
      final sPaint = Paint()
        ..color = color.withOpacity(.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..isAntiAlias = true;
      canvas.drawPath(p2, sPaint);
    }

    // end dot + value tag
    final lastX = (values.length - 1) * step;
    final lastY = h - ((values.last - min) / range) * (h * .9);
    final dot = Paint()..color = color..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(lastX, lastY), 3, dot);

    final tp = TextPainter(
      text: TextSpan(
        text: values.last.toStringAsFixed(2),
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = (lastX + 6 + tp.width > size.width) ? lastX - 6 - tp.width : lastX + 6;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(dx - 4, lastY - 9, tp.width + 8, 16), const Radius.circular(6)),
      Paint()..color = Colors.white.withOpacity(.9),
    );
    tp.paint(canvas, Offset(dx, lastY - 7.5));
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      old.values != values ||
          old.color != color ||
          old.safeMin != safeMin ||
          old.safeMax != safeMax ||
          old.smooth != smooth;
}

/*──────────────────────────── Users by role card ───────────────────*/
class _RoleBreakdownCard extends StatelessWidget {
  final Map<String, int> data;
  const _RoleBreakdownCard({required this.data});

  @override
  Widget build(BuildContext context) {
    // Fixed order + colors
    final rows = [
      ('Owner', const Color(0xFF6366F1)),
      ('Caretaker', const Color(0xFF10B981)),
      ('Fishermen', const Color(0xFF06B6D4)),
      ('Admin', const Color(0xFF4F46E5)),
    ];

    // total only from defined roles
    final total = rows.fold<int>(0, (sum, r) => sum + (data[r.$1] ?? 0));

    return _HoverCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Users by role',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Column(
            children: rows.map((r) {
              final label = r.$1;
              final c = r.$2;
              final v = data[label] ?? 0;
              final pct = total == 0 ? 0.0 : v / total;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(width: 110, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
                    Expanded(
                      child: Container(
                        height: 12,
                        decoration: BoxDecoration(
                          color: c.withOpacity(.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: pct.clamp(0, 1),
                          child: Container(
                            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(999)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 48,
                      child: Text('$v', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Text('Total: $total', style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

/*──────────────────────────── Badges / Status pills ─────────────────*/

/// Shows unread count from `users/{uid}/notifications` where `read=false`.
class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();

    final q = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('read', isEqualTo: false);

    return StreamBuilder<QuerySnapshot>(
      stream: q.snapshots(),
      builder: (context, s) {
        final n = s.data?.size ?? 0;
        if (n == 0) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFEF4444),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text('$n',
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
        );
      },
    );
  }
}

/// Shows RTDB connectivity using `.info/connected`.
class RtdbConnectionDot extends StatelessWidget {
  const RtdbConnectionDot({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DatabaseEvent>(
      stream: FirebaseDatabase.instance.ref('.info/connected').onValue,
      builder: (context, snap) {
        final connected = snap.data?.snapshot.value == true;
        final c = connected ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
        final label = connected ? 'Live' : 'Offline';
        return Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10, vertical: 6),
          decoration: BoxDecoration(
            color: c.withOpacity(.10),
            border: Border.all(color: c.withOpacity(.55)),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.circle, size: 8, color: c),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w800)),
          ]),
        );
      },
    );
  }
}

/*──────────────────────────── Utils ────────────────────────────────*/
void _toast(BuildContext ctx, String msg) {
  ScaffoldMessenger.of(ctx).showSnackBar(
    SnackBar(content: Text(msg), duration: const Duration(milliseconds: 1200)),
  );
}
