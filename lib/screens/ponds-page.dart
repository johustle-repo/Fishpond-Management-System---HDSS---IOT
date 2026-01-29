// lib/screens/manage-ponds.dart
// Manage Ponds — search, sort, pagination, add/edit, status dropdown, CSV export.

import 'dart:async';
import 'dart:html' as html; // web-only (for CSV export)
// ignore: avoid_web_libraries_in_flutter
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

class ManagePondsPage extends StatefulWidget {
  const ManagePondsPage({super.key});
  @override
  State<ManagePondsPage> createState() => _ManagePondsPageState();
}

/* ─────────────────── Palette / tokens ─────────────────── */
class _Fx {
  static const active = Color(0xFF16A34A);
  static const maintenance = Color(0xFFF59E0B);
  static const offline = Color(0xFF6B7280);
  static const testing = Color(0xFF2563EB);

  static const railTop = Color(0xFFF6F8FF);
  static const railBot = Color(0xFFEFF3FF);
}

class _ManagePondsPageState extends State<ManagePondsPage> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _sortKey = 'createdAt';
  bool _sortAsc = false;
  int _rowsPerPage = 10;
  int _page = 0;

  static const List<String> kStatuses = ['active', 'maintenance', 'offline', 'testing'];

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
      FirebaseFirestore.instance.collection('ponds').orderBy('createdAt', descending: true);

  @override
  Widget build(BuildContext context) {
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
          _Top(
            searchCtrl: _searchCtrl,
            onExportCsv: _exportCsv,
            onAdd: () => _openEditDialog(),
          ),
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
                          child: Text('Error loading ponds: ${snap.error}',
                              style: const TextStyle(color: Colors.red)),
                        );
                      }
                      final docs = snap.data?.docs ?? const [];
                      final rows = docs.map(_PondRow.fromSnap).toList();

                      final filtered = rows.where((r) {
                        if (_search.isEmpty) return true;
                        final s = _search;
                        return (r.name ?? '').toLowerCase().contains(s) ||
                            (r.location ?? '').toLowerCase().contains(s) ||
                            (r.status ?? '').toLowerCase().contains(s) ||
                            (r.owner ?? '').toLowerCase().contains(s);
                      }).toList();

                      filtered.sort((a, b) {
                        int c = 0;
                        switch (_sortKey) {
                          case 'name':
                            c = (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
                            break;
                          case 'location':
                            c = (a.location ?? '').toLowerCase().compareTo((b.location ?? '').toLowerCase());
                            break;
                          case 'status':
                            c = (a.status ?? '').toLowerCase().compareTo((b.status ?? '').toLowerCase());
                            break;
                          case 'owner':
                            c = (a.owner ?? '').toLowerCase().compareTo((b.owner ?? '').toLowerCase());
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
                      final pageRows = (start < end) ? filtered.sublist(start, end) : <_PondRow>[];

                      if (snap.connectionState == ConnectionState.waiting && docs.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 80),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (filtered.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 80),
                          child: Center(child: Text('No ponds found')),
                        );
                      }

                      return Column(
                        children: [
                          for (final r in pageRows)
                            _PondRowTile(
                              row: r,
                              allowedStatuses: kStatuses,
                              onStatusChange: (newStatus) => _updateStatus(r, newStatus),
                              onEdit: () => _openEditDialog(row: r),
                              onCopyPath: () {
                                Clipboard.setData(ClipboardData(text: r.ref.path));
                                _snack(context, 'Document path copied',
                                    icon: Icons.copy_rounded, color: const Color(0xFF525252));
                              },
                              onDelete: () => _deleteRow(r),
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
  Future<void> _updateStatus(_PondRow row, String newStatus) async {
    try {
      await row.ref.update({'status': newStatus});
      _snack(context, 'Status updated to ${_title(newStatus)}',
          icon: Icons.check_circle_rounded, color: const Color(0xFF16A34A));
    } catch (e) {
      _snack(context, 'Failed to update status: $e',
          icon: Icons.error_outline_rounded, color: const Color(0xFFDC2626));
    }
  }

  Future<void> _deleteRow(_PondRow row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete pond?'),
        content: Text(
          'This removes the Firestore document only:\n\n'
              '${row.name ?? row.docId}\n\n'
              'Any nested subcollections are not removed by this action.',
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
      _snack(context, 'Pond deleted',
          icon: Icons.delete_outline_rounded, color: const Color(0xFF0EA5E9));
    } catch (e) {
      _snack(context, 'Failed to delete: $e',
          icon: Icons.error_outline_rounded, color: const Color(0xFFDC2626));
    }
  }

  Future<void> _exportCsv() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('ponds').get();
      final rows = snap.docs.map(_PondRow.fromSnap).toList()
        ..sort((a, b) {
          final ta = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final tb = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return ta.compareTo(tb);
        });

      final buf = StringBuffer();
      buf.writeln('id,name,location,status,owner,createdAt,path');
      for (final r in rows) {
        final created = r.createdAt?.toIso8601String() ?? '';
        buf.writeln([
          _csv(r.docId),
          _csv(r.name),
          _csv(r.location),
          _csv(r.status),
          _csv(r.owner),
          _csv(created),
          _csv(r.ref.path),
        ].join(','));
      }
      final blob = html.Blob([buf.toString()], 'text/csv');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final a = html.AnchorElement(href: url)
        ..setAttribute('download', 'ponds.csv')
        ..click();
      html.Url.revokeObjectUrl(url);

      _snack(context, 'CSV exported',
          icon: Icons.download_done_rounded, color: const Color(0xFF2563EB));
    } catch (e) {
      _snack(context, 'Export failed: $e',
          icon: Icons.error_outline_rounded, color: const Color(0xFFDC2626));
    }
  }

  Future<void> _openEditDialog({_PondRow? row}) async {
    final isNew = row == null;
    final ctrlName = TextEditingController(text: row?.name ?? '');
    final ctrlLocation = TextEditingController(text: row?.location ?? '');
    final ctrlOwner = TextEditingController(text: row?.owner ?? '');
    String status = (row?.status ?? 'active').toLowerCase();
    double? volume = row?.volume;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setSt) => AlertDialog(
          title: Text(isNew ? 'Add pond' : 'Edit pond'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: ctrlName,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    prefixIcon: Icon(Icons.water_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctrlLocation,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Location',
                    prefixIcon: Icon(Icons.place_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctrlOwner,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Owner (optional)',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: kStatuses.contains(status) ? status : 'active',
                        items: kStatuses
                            .map((s) =>
                            DropdownMenuItem(value: s, child: Text(_title(s))))
                            .toList(),
                        onChanged: (v) => setSt(() => status = v ?? 'active'),
                        decoration: const InputDecoration(
                          labelText: 'Status',
                          prefixIcon: Icon(Icons.label_outline_rounded),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        initialValue: (volume ?? '').toString(),
                        keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Volume (m³) – optional',
                          prefixIcon: Icon(Icons.speed_rounded),
                        ),
                        onChanged: (v) =>
                        volume = double.tryParse(v.replaceAll(',', '.')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final name = ctrlName.text.trim();
                if (name.isEmpty) {
                  _snack(context, 'Name is required',
                      icon: Icons.info_outline_rounded, color: const Color(0xFF525252));
                  return;
                }
                try {
                  if (isNew) {
                    await FirebaseFirestore.instance.collection('ponds').add({
                      'name': name,
                      'location': ctrlLocation.text.trim(),
                      'owner': ctrlOwner.text.trim(),
                      'status': status,
                      if (volume != null) 'volume': volume,
                      'createdAt': FieldValue.serverTimestamp(),
                    });
                    // fall-through to close
                  } else {
                    await row!.ref.update({
                      'name': name,
                      'location': ctrlLocation.text.trim(),
                      'owner': ctrlOwner.text.trim(),
                      'status': status,
                      if (volume != null) 'volume': volume else 'volume': FieldValue.delete(),
                    });
                  }
                  // ignore: use_build_context_synchronously
                  Navigator.pop(context, true);
                } catch (e) {
                  _snack(context, 'Failed to save: $e',
                      icon: Icons.error_outline_rounded, color: const Color(0xFFDC2626));
                }
              },
              child: Text(isNew ? 'Add' : 'Update'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      _snack(context, isNew ? 'Pond added' : 'Pond updated',
          icon: Icons.check_circle_rounded, color: const Color(0xFF16A34A));
    }
  }

  static String _csv(String? v) => '"${(v ?? '').replaceAll('"', '""')}"';
  static String _title(String v) => v.isEmpty ? '—' : v[0].toUpperCase() + v.substring(1);
}

/* ─────────── UI Parts ─────────── */

class _Top extends StatelessWidget {
  final TextEditingController searchCtrl;
  final VoidCallback onExportCsv;
  final VoidCallback onAdd;
  const _Top({required this.searchCtrl, required this.onExportCsv, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > 900;
      final left = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Manage Ponds',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text('Inventory of ponds, status & ownership',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54)),
        ],
      );
      final right = Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _SearchField(controller: searchCtrl, hint: 'Search name, location, owner…'),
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
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add pond'),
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
  final String hint;
  const _SearchField({required this.controller, required this.hint});
  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints.tightFor(width: 320, height: 40),
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search, size: 18),
          hintText: hint,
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
        _th(context, 'Name', keyName: 'name', flex: 1.2),
        _th(context, 'Location', keyName: 'location', flex: 1.4),
        _th(context, 'Owner', keyName: 'owner', flex: 1.0),
        _th(context, 'Status', keyName: 'status', flex: 0.8),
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

class _PondRowTile extends StatefulWidget {
  final _PondRow row;
  final List<String> allowedStatuses;
  final ValueChanged<String> onStatusChange;
  final VoidCallback onEdit;
  final VoidCallback onCopyPath;
  final VoidCallback onDelete;

  const _PondRowTile({
    required this.row,
    required this.allowedStatuses,
    required this.onStatusChange,
    required this.onEdit,
    required this.onCopyPath,
    required this.onDelete,
  });

  @override
  State<_PondRowTile> createState() => _PondRowTileState();
}

class _PondRowTileState extends State<_PondRowTile> {
  bool _hover = false;

  Color _statusColor(String role) {
    switch (role) {
      case 'active':
        return _Fx.active;
      case 'maintenance':
        return _Fx.maintenance;
      case 'testing':
        return _Fx.testing;
      default:
        return _Fx.offline;
    }
  }

  String _since(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 60) return '${d.inSeconds}s ago';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }

  String _title(String v) => v.isEmpty ? '—' : v[0].toUpperCase() + v.substring(1);

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final status = (r.status ?? 'active').toLowerCase();
    final c = _statusColor(status);
    final initial =
    (r.name?.trim().isNotEmpty == true ? r.name!.trim()[0] : (r.location ?? '?').trim().characters.first)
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
                    backgroundColor: c.withOpacity(.18),
                    child: Text(initial,
                        style: TextStyle(
                          color: c,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        )),
                  ),
                  const SizedBox(width: 8),
                  Flexible(child: Text(r.name?.isNotEmpty == true ? r.name! : '—')),
                ],
              ),
            ),
            Expanded(flex: 140, child: Text(r.location ?? '—', overflow: TextOverflow.ellipsis)),
            Expanded(flex: 100, child: Text(r.owner ?? '—', overflow: TextOverflow.ellipsis)),

            // Status dropdown chip
            Expanded(
              flex: 80,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: c.withOpacity(.08),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.withOpacity(.35)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: status,
                    isDense: true,
                    icon: Icon(Icons.expand_more_rounded, color: c, size: 18),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: c,
                      fontWeight: FontWeight.w700,
                    ),
                    items: widget.allowedStatuses
                        .map((v) => DropdownMenuItem<String>(
                      value: v,
                      child: Text(_title(v)),
                    ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) widget.onStatusChange(v);
                    },
                  ),
                ),
              ),
            ),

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
                  _iconBtn('Edit', Icons.edit_outlined, widget.onEdit, color: const Color(0xFF2563EB)),
                  const SizedBox(width: 6),
                  _iconBtn('Copy path', Icons.copy_rounded, widget.onCopyPath, color: const Color(0xFF0EA5E9)),
                  const SizedBox(width: 6),
                  _iconBtn('Delete', Icons.delete_outline_rounded, widget.onDelete, color: const Color(0xFFEF4444)),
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

class _PondRow {
  final DocumentReference<Map<String, dynamic>> ref;
  final String docId;
  final String? name;
  final String? location;
  final String? owner;
  final String? status;
  final double? volume;
  final DateTime? createdAt;

  _PondRow({
    required this.ref,
    required this.docId,
    this.name,
    this.location,
    this.owner,
    this.status,
    this.volume,
    this.createdAt,
  });

  factory _PondRow.fromSnap(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    DateTime? ts;
    final raw = m['createdAt'];
    if (raw is Timestamp) ts = raw.toDate();
    if (raw is int) ts = DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) ts = DateTime.tryParse(raw);

    double? vol;
    final v = m['volume'];
    if (v is num) vol = v.toDouble();
    if (v is String) vol = double.tryParse(v);

    return _PondRow(
      ref: d.reference,
      docId: d.id,
      name: (m['name'] ?? '').toString(),
      location: (m['location'] ?? '').toString(),
      owner: (m['owner'] ?? '').toString(),
      status: (m['status'] ?? '').toString(),
      volume: vol,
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
