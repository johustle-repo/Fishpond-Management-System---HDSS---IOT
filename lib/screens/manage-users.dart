// lib/pages/manage_users.dart
// Manage Users — compact type, better paddings, color accents + EDIT NAME.

import 'dart:async';
import 'dart:html' as html; // web-only for CSV & clipboard
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ManageUsersPage extends StatefulWidget {
  const ManageUsersPage({super.key});
  @override
  State<ManageUsersPage> createState() => _ManageUsersPageState();
}

/* ─────────────────── Palette ─────────────────── */
class _Fx {
  static const admin = Color(0xFF4F46E5);
  static const fisherman = Color(0xFF06B6D4);
  static const caretaker = Color(0xFF10B981);
  static const owner = Color(0xFFF59E0B);

  static const password = Color(0xFF64748B);
  static const google = Color(0xFFEA4335);
  static const github = Color(0xFF0F172A);
  static const microsoft = Color(0xFF7C3AED);
  static const phone = Color(0xFF16A34A);
  static const custom = Color(0xFF0891B2);

  static const railTop = Color(0xFFF6F8FF);
  static const railBot = Color(0xFFEFF3FF);
}

class _ManageUsersPageState extends State<ManageUsersPage> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _sortKey = 'createdAt';
  bool _sortAsc = false;
  int _rowsPerPage = 10;
  int _page = 0;

  static const List<String> kRoles = ['admin', 'fisherman', 'caretaker', 'owner'];

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() {
        _search = _searchCtrl.text.trim().toLowerCase();
        _page = 0;
      });
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Query<Map<String, dynamic>> _query() =>
      FirebaseFirestore.instance.collection('users').orderBy(_sortKey, descending: !_sortAsc);

  @override
  Widget build(BuildContext context) {
    // Compact page theme (≈ 0.9x)
    final base = Theme.of(context);
    final compact = base.textTheme.copyWith(
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontSize: 22, height: 1.2),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontSize: 14.5, height: 1.25),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 13.5, height: 1.25),
      bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 12.0, height: 1.2),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 12.5),
      labelMedium: base.textTheme.labelMedium?.copyWith(fontSize: 11.5),
    );

    return Theme(
      data: base.copyWith(textTheme: compact),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
        children: [
          _Top(searchCtrl: _searchCtrl, onExportCsv: _exportCsv),
          const SizedBox(height: 14),
          _Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: _TableHeader(
                      sortKey: _sortKey,
                      asc: _sortAsc,
                      onSort: (key) {
                        setState(() {
                          if (_sortKey == key) {
                            _sortAsc = !_sortAsc;
                          } else {
                            _sortKey = key;
                            _sortAsc = true;
                          }
                          _page = 0;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 4),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _query().snapshots(),
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Error loading users: ${snap.error}',
                              style: const TextStyle(color: Colors.red)),
                        );
                      }
                      final docs = snap.data?.docs ?? const [];
                      final rows = docs.map(_UserRow.fromSnap).toList();

                      final filtered = rows.where((r) {
                        if (_search.isEmpty) return true;
                        final s = _search;
                        return (r.fullName ?? '').toLowerCase().contains(s) ||
                            (r.email ?? '').toLowerCase().contains(s) ||
                            (r.role ?? '').toLowerCase().contains(s);
                      }).toList();

                      filtered.sort((a, b) {
                        int c = 0;
                        switch (_sortKey) {
                          case 'fullName':
                            c = (a.fullName ?? '').toLowerCase().compareTo((b.fullName ?? '').toLowerCase());
                            break;
                          case 'email':
                            c = (a.email ?? '').toLowerCase().compareTo((b.email ?? '').toLowerCase());
                            break;
                          case 'role':
                            c = (a.role ?? '').toLowerCase().compareTo((b.role ?? '').toLowerCase());
                            break;
                          case 'provider':
                            c = (a.provider ?? '').toLowerCase().compareTo((b.provider ?? '').toLowerCase());
                            break;
                          default:
                            final ta = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                            final tb = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                            c = ta.compareTo(tb);
                        }
                        return _sortAsc ? c : -c;
                      });

                      final total = filtered.length;
                      final start = (_page * _rowsPerPage).clamp(0, total);
                      final end = (_page * _rowsPerPage + _rowsPerPage).clamp(0, total);
                      final pageRows = (start < end) ? filtered.sublist(start, end) : <_UserRow>[];

                      if (snap.connectionState == ConnectionState.waiting && docs.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 80),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (filtered.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 80),
                          child: Center(child: Text('No users found')),
                        );
                      }

                      return Column(
                        children: [
                          for (final r in pageRows)
                            _UserRowTile(
                              row: r,
                              allowedRoles: kRoles,
                              onRoleChange: (newRole) => _updateRole(r, newRole),
                              onResetPassword: () => _resetPassword(r.email),
                              onDelete: () => _deleteRow(r),
                              onEditName: () => _editName(r), // <-- NEW
                            ),
                          const Divider(height: 1),
                          _Pager(
                            page: _page,
                            rowsPerPage: _rowsPerPage,
                            total: total,
                            onRowsPerPage: (v) => setState(() => {_rowsPerPage = v, _page = 0}),
                            onPrev: () =>
                                setState(() => _page = (_page - 1).clamp(0, _maxPage(total) - 1)),
                            onNext: () =>
                                setState(() => _page = (_page + 1).clamp(0, _maxPage(total) - 1)),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  int _maxPage(int total) => (total == 0) ? 1 : ((total - 1) ~/ _rowsPerPage) + 1;

  /* actions */
  Future<void> _updateRole(_UserRow row, String newRole) async {
    try {
      await row.ref.update({'role': newRole});
      _snack(context, 'Role updated to ${_title(newRole)}',
          icon: Icons.check_circle_rounded, color: const Color(0xFF16A34A));
    } catch (e) {
      _snack(context, 'Failed to update role: $e',
          icon: Icons.error_outline_rounded, color: const Color(0xFFDC2626));
    }
  }

  Future<void> _resetPassword(String? email) async {
    if (email == null || email.isEmpty) {
      _snack(context, 'No email for this user',
          icon: Icons.info_outline_rounded, color: const Color(0xFF525252));
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _snack(context, 'Reset email sent to $email',
          icon: Icons.mark_email_read_rounded, color: const Color(0xFF2563EB));
    } catch (e) {
      _snack(context, 'Failed to send reset email: $e',
          icon: Icons.error_outline_rounded, color: const Color(0xFFDC2626));
    }
  }

  Future<void> _deleteRow(_UserRow row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete user record?'),
        content: Text(
          'This removes the Firestore document only:\n\n'
              '${row.email ?? row.fullName ?? row.docId}\n\n'
              'Delete the Auth user in Firebase Authentication if needed.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await row.ref.delete();
      _snack(context, 'User record deleted',
          icon: Icons.delete_outline_rounded, color: const Color(0xFF0EA5E9));
    } catch (e) {
      _snack(context, 'Failed to delete: $e',
          icon: Icons.error_outline_rounded, color: const Color(0xFFDC2626));
    }
  }

  // NEW: Edit name flow
  Future<void> _editName(_UserRow row) async {
    final ctrl = TextEditingController(text: row.fullName ?? '');
    final ok = await showDialog<String?>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Edit name'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: TextField(
              controller: ctrl,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Full name',
                hintText: 'Enter full name',
              ),
              onSubmitted: (_) => Navigator.pop(ctx, ctrl.text.trim()),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    final newName = ok?.trim();
    if (newName == null) return; // cancelled
    if (newName.isEmpty) {
      _snack(context, 'Name cannot be empty',
          icon: Icons.info_outline_rounded, color: const Color(0xFF525252));
      return;
    }
    if (newName == (row.fullName ?? '')) {
      _snack(context, 'No changes',
          icon: Icons.info_outline_rounded, color: const Color(0xFF525252));
      return;
    }

    try {
      // Update Firestore document; also set displayName for compatibility.
      await row.ref.update({'fullName': newName, 'displayName': newName});
      _snack(context, 'Name updated',
          icon: Icons.check_circle_rounded, color: const Color(0xFF16A34A));
    } catch (e) {
      _snack(context, 'Failed to update name: $e',
          icon: Icons.error_outline_rounded, color: const Color(0xFFDC2626));
    }
  }

  Future<void> _exportCsv() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('users').get();
      final rows = snap.docs.map(_UserRow.fromSnap).toList()
        ..sort((a, b) {
          final ta = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final tb = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return ta.compareTo(tb);
        });

      final buf = StringBuffer();
      buf.writeln('uid,fullName,email,role,provider,createdAt,path');
      for (final r in rows) {
        final created = r.createdAt?.toIso8601String() ?? '';
        buf.writeln([
          _csv(r.uid),
          _csv(r.fullName),
          _csv(r.email),
          _csv(r.role),
          _csv(r.provider),
          _csv(created),
          _csv(r.ref.path),
        ].join(','));
      }
      final blob = html.Blob([buf.toString()], 'text/csv');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final a = html.AnchorElement(href: url)
        ..setAttribute('download', 'users.csv')
        ..click();
      html.Url.revokeObjectUrl(url);

      _snack(context, 'CSV exported',
          icon: Icons.download_done_rounded, color: const Color(0xFF2563EB));
    } catch (e) {
      _snack(context, 'Export failed: $e',
          icon: Icons.error_outline_rounded, color: const Color(0xFFDC2626));
    }
  }

  static String _csv(String? v) => '"${(v ?? '').replaceAll('"', '""')}"';
  static String _title(String v) => v.isEmpty ? '—' : v[0].toUpperCase() + v.substring(1);
}

/* ─────────── UI Parts ─────────── */

class _Top extends StatelessWidget {
  final TextEditingController searchCtrl;
  final VoidCallback onExportCsv;
  const _Top({required this.searchCtrl, required this.onExportCsv});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > 840;
      final left = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Manage Users',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text('Directory, roles & access control',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54)),
        ],
      );
      final right = Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _SearchField(controller: searchCtrl),
          OutlinedButton.icon(
            onPressed: onExportCsv,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Export CSV'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF1D4ED8),
              side: const BorderSide(color: Color(0xFFBFDBFE)),
              backgroundColor: const Color(0xFFEFF6FF),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              textStyle: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      );
      if (wide) return Row(children: [Expanded(child: left), const SizedBox(width: 10), right]);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        left,
        const SizedBox(height: 10),
        right,
      ]);
    });
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  const _SearchField({required this.controller});
  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints.tightFor(width: 300, height: 40),
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search, size: 18),
          hintText: 'Search name or email…',
          hintStyle: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black45),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(999)),
          enabledBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: Color(0xFFD8E0F5)),
            borderRadius: BorderRadius.circular(999),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          isDense: true,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_Fx.railTop, _Fx.railBot],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          border: Border.all(color: cs.outlineVariant),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(.04), blurRadius: 10, offset: const Offset(0, 6))],
        ),
        child: child,
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  final String sortKey;
  final bool asc;
  final ValueChanged<String> onSort;
  const _TableHeader({required this.sortKey, required this.asc, required this.onSort});

  Widget _th(BuildContext context, String label,
      {String? keyName, double flex = 1, TextAlign align = TextAlign.left}) {
    final isKey = keyName != null && keyName == sortKey;
    final icon = isKey ? (asc ? Icons.arrow_drop_up : Icons.arrow_drop_down) : null;
    final color = isKey ? const Color(0xFF1D4ED8) : Colors.black87;
    return Expanded(
      flex: (flex * 100).round(),
      child: InkWell(
        onTap: keyName != null ? () => onSort(keyName) : null,
        child: Row(
          mainAxisAlignment: align == TextAlign.right ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: color)),
            if (icon != null) Icon(icon, size: 18, color: color),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _th(context, 'Name', keyName: 'fullName', flex: 1.2),
        _th(context, 'Email', keyName: 'email', flex: 1.6),
        _th(context, 'Role', keyName: 'role', flex: 0.9),
        _th(context, 'Provider', keyName: 'provider', flex: 0.9),
        _th(context, 'Created', keyName: 'createdAt', flex: 0.9),
        const Expanded(
          flex: 70,
          child: Align(
            alignment: Alignment.centerRight,
            child: Text('Actions', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
          ),
        ),
      ],
    );
  }
}

class _UserRowTile extends StatefulWidget {
  final _UserRow row;
  final List<String> allowedRoles;
  final ValueChanged<String> onRoleChange;
  final VoidCallback onResetPassword;
  final VoidCallback onDelete;
  final VoidCallback onEditName; // <-- NEW

  const _UserRowTile({
    required this.row,
    required this.allowedRoles,
    required this.onRoleChange,
    required this.onResetPassword,
    required this.onDelete,
    required this.onEditName,
  });

  @override
  State<_UserRowTile> createState() => _UserRowTileState();
}

class _UserRowTileState extends State<_UserRowTile> {
  bool _hover = false;

  Color _roleColor(String role) {
    switch (role) {
      case 'admin':
        return _Fx.admin;
      case 'fisherman':
        return _Fx.fisherman;
      case 'caretaker':
        return _Fx.caretaker;
      case 'owner':
        return _Fx.owner;
      default:
        return const Color(0xFF94A3B8);
    }
  }

  Color _providerColor(String provider) {
    switch (provider) {
      case 'google':
        return _Fx.google;
      case 'github':
        return _Fx.github;
      case 'microsoft':
        return _Fx.microsoft;
      case 'phone':
        return _Fx.phone;
      case 'custom':
        return _Fx.custom;
      default:
        return _Fx.password;
    }
  }

  String? _normalizeRole(String? raw) {
    if (raw == null) return null;
    final v = raw.trim().toLowerCase();
    for (final r in widget.allowedRoles) {
      if (v == r) return r;
    }
    if (v == 'staff' || v == 'manager') return 'caretaker';
    if (v == 'viewer' || v == 'user') return 'fisherman';
    return null;
  }

  String _title(String v) => v.isEmpty ? '—' : v[0].toUpperCase() + v.substring(1);

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final normalizedRole = _normalizeRole(r.role);
    final roleColor = _roleColor(normalizedRole ?? '');
    final provider = (r.provider ?? '').isEmpty ? 'password' : r.provider!.toLowerCase();
    final providerColor = _providerColor(provider);

    final initial =
    (r.fullName?.trim().isNotEmpty == true ? r.fullName!.trim()[0] : (r.email ?? '?').trim().characters.first)
        .toUpperCase();

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: _hover ? const Color(0xFFF8FAFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 120,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 11,
                    backgroundColor: roleColor.withOpacity(.18),
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: roleColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(r.fullName?.isNotEmpty == true ? r.fullName! : '—',
                        overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 4),
                  // Small edit pencil (only visible on hover for a clean look)
                  if (_hover)
                    IconButton(
                      tooltip: 'Edit name',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 28, height: 28),
                      splashRadius: 16,
                      icon: const Icon(Icons.edit_rounded, size: 18, color: Color(0xFF1D4ED8)),
                      onPressed: widget.onEditName,
                    ),
                ],
              ),
            ),
            Expanded(flex: 160, child: Text(r.email ?? '—', overflow: TextOverflow.ellipsis)),

            // Role dropdown (chip)
            Expanded(
              flex: 90,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: roleColor.withOpacity(.08),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: roleColor.withOpacity(.35)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: normalizedRole,
                    hint: const Text('Select'),
                    isDense: true,
                    icon: Icon(Icons.expand_more_rounded, color: roleColor, size: 18),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: roleColor,
                      fontWeight: FontWeight.w700,
                    ),
                    items: widget.allowedRoles
                        .map((v) => DropdownMenuItem<String>(
                      value: v,
                      child: Text(_title(v)),
                    ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) widget.onRoleChange(v);
                    },
                  ),
                ),
              ),
            ),

            // Provider chip
            Expanded(
              flex: 90,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _chip(_title(provider), providerColor),
              ),
            ),

            // Created
            Expanded(
              flex: 90,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _chip(_since(r.createdAt), const Color(0xFF64748B)),
              ),
            ),

            // Actions
            Expanded(
              flex: 70,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _iconBtn('Send reset password email', Icons.lock_reset_rounded, widget.onResetPassword,
                      color: const Color(0xFF2563EB)),
                  const SizedBox(width: 6),
                  _iconBtn('Copy document path', Icons.copy_rounded, () {
                    html.window.navigator.clipboard?.writeText(r.ref.path);
                    _snack(context, 'Document path copied',
                        icon: Icons.copy_rounded, color: const Color(0xFF525252));
                  }, color: const Color(0xFF0EA5E9)),
                  const SizedBox(width: 6),
                  _iconBtn('Delete Firestore record', Icons.delete_outline_rounded, widget.onDelete,
                      color: const Color(0xFFEF4444)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(.35)),
      ),
      child: Text(text,
          style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11.5)),
    );
  }

  Widget _iconBtn(String tip, IconData ic, VoidCallback onTap, {required Color color}) => IconButton(
    tooltip: tip,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 32, height: 32),
    splashRadius: 18,
    onPressed: onTap,
    icon: Icon(ic, size: 19, color: color),
  );

  static String _since(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 60) return '${d.inSeconds}s ago';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }
}

class _Pager extends StatelessWidget {
  final int page;
  final int rowsPerPage;
  final int total;
  final ValueChanged<int> onRowsPerPage;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  const _Pager({
    required this.page,
    required this.rowsPerPage,
    required this.total,
    required this.onRowsPerPage,
    required this.onPrev,
    required this.onNext,
  });

  int get _maxPage => (total == 0) ? 1 : ((total - 1) ~/ rowsPerPage) + 1;

  @override
  Widget build(BuildContext context) {
    final from = total == 0 ? 0 : page * rowsPerPage + 1;
    final to = ((page + 1) * rowsPerPage).clamp(0, total);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      child: Row(
        children: [
          const Spacer(),
          Text('Rows per page:', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(width: 4),
          DropdownButton<int>(
            value: rowsPerPage,
            isDense: true,
            items: const [
              DropdownMenuItem(value: 10, child: Text('10')),
              DropdownMenuItem(value: 20, child: Text('20')),
              DropdownMenuItem(value: 50, child: Text('50')),
            ],
            onChanged: (v) => onRowsPerPage(v ?? rowsPerPage),
          ),
          const SizedBox(width: 8),
          Text('$from–$to of $total', style: Theme.of(context).textTheme.bodySmall),
          IconButton(onPressed: page <= 0 ? null : onPrev, icon: const Icon(Icons.chevron_left_rounded, size: 20)),
          IconButton(
              onPressed: (page >= _maxPage - 1) ? null : onNext,
              icon: const Icon(Icons.chevron_right_rounded, size: 20)),
        ],
      ),
    );
  }
}

/* ─────────── Model ─────────── */

class _UserRow {
  final DocumentReference<Map<String, dynamic>> ref;
  final String docId;
  final String? uid;
  final String? fullName;
  final String? email;
  final String? role;
  final String? provider;
  final DateTime? createdAt;

  _UserRow({
    required this.ref,
    required this.docId,
    this.uid,
    this.fullName,
    this.email,
    this.role,
    this.provider,
    this.createdAt,
  });

  factory _UserRow.fromSnap(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    DateTime? ts;
    final raw = m['createdAt'];
    if (raw is Timestamp) ts = raw.toDate();
    if (raw is int) ts = DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) ts = DateTime.tryParse(raw);

    return _UserRow(
      ref: d.reference,
      docId: d.id,
      uid: (m['uid'] ?? '').toString(),
      fullName: (m['fullName'] ?? '').toString(),
      email: (m['email'] ?? '').toString(),
      role: (m['role'] ?? '').toString(),
      provider: (m['provider'] ?? '').toString(),
      createdAt: ts,
    );
  }
}

/* ─────────── SnackBar helper ─────────── */

void _snack(BuildContext ctx, String msg, {IconData? icon, Color? color}) {
  final cs = Theme.of(ctx).colorScheme;
  final bg = (color ?? cs.surfaceVariant).withOpacity(0.98);
  const fg = Colors.white;

  ScaffoldMessenger.of(ctx).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      elevation: 6,
      backgroundColor: bg,
      margin: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.black.withOpacity(.08)),
      ),
      duration: const Duration(milliseconds: 1600),
      content: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: fg),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(msg, style: const TextStyle(color: fg))),
        ],
      ),
    ),
  );
}
