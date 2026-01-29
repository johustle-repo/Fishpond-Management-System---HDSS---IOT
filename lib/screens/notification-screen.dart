// lib/screens/notification-screen.dart
// Global notifications from /notifications with per-user read tracking.
// Fixes: hanging on mixed timestamp types, reliable read/unread, better UX.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});
  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  bool _unreadOnly = false;

  final Set<String> _activeTypes = {}; // alert | warning | info | system
  static const List<String> _allTypes = ['alert', 'warning', 'info', 'system'];

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() => _search = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// We do NOT orderBy on the server to avoid hangs when some docs miss or mix `timestamp`.
  Stream<QuerySnapshot<Map<String, dynamic>>> _notifStream() =>
      FirebaseFirestore.instance.collection('notifications').limit(800).snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> _readsStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('notification_reads')
        .snapshots();
  }

  Future<bool> _isAdmin() async {
    try {
      final res = await FirebaseAuth.instance.currentUser?.getIdTokenResult(true);
      final role = (res?.claims?['role'] ?? res?.claims?['user_role'] ?? '').toString().toLowerCase();
      return role == 'admin' || role == 'owner';
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
      children: [
        // Top bar
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Notifications',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text('Live alerts & system messages',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54)),
              ],
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: _markAllRead,
              icon: const Icon(Icons.done_all_rounded),
              label: const Text('Mark all read'),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Filters
        _Card(
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints.tightFor(width: 300, height: 40),
                child: TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, size: 18),
                    hintText: 'Search…',
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(999)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: Color(0xFFD8E0F5)),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unread only'),
                  Switch(value: _unreadOnly, onChanged: (v) => setState(() => _unreadOnly = v)),
                ],
              ),
              Wrap(
                spacing: 6,
                children: _allTypes.map((t) {
                  final on = _activeTypes.contains(t);
                  final (c, _) = _typeStyle(t);
                  return FilterChip(
                    selected: on,
                    label: Text(_title(t)),
                    onSelected: (_) => setState(() => on ? _activeTypes.remove(t) : _activeTypes.add(t)),
                    selectedColor: c.withOpacity(.15),
                    labelStyle: TextStyle(color: on ? c : Colors.black87, fontWeight: FontWeight.w700),
                    shape: StadiumBorder(side: BorderSide(color: c.withOpacity(.35))),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // List
        _Card(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _notifStream(),
            builder: (context, notifSnap) {
              if (notifSnap.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Error loading notifications: ${notifSnap.error}',
                    style: const TextStyle(color: Colors.red),
                  ),
                );
              }
              if (notifSnap.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              // Base list (unsorted on server)
              final base = (notifSnap.data?.docs ?? const [])
                  .map(_Notif.fromGlobalDoc)
                  .where((n) => n.id.isNotEmpty)
                  .toList();

              // Sort safely on client by parsed timestamp (desc)
              base.sort((a, b) {
                final ta = a.createdAt?.millisecondsSinceEpoch ?? 0;
                final tb = b.createdAt?.millisecondsSinceEpoch ?? 0;
                return tb.compareTo(ta);
              });

              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _readsStream(),
                builder: (context, readSnap) {
                  // Build a set of read IDs; if read stream not ready yet, default to empty (all appear unread)
                  final readIds = <String>{};
                  for (final d in readSnap.data?.docs ?? const []) {
                    readIds.add(d.id);
                  }

                  // Compose rows with read flags
                  final all = base.map((n) => n.copyWith(read: readIds.contains(n.id))).toList();

                  // Apply filters
                  final q = _search;
                  final filtered = all.where((n) {
                    final matchesType = _activeTypes.isEmpty || _activeTypes.contains(n.type);
                    final matchesUnread = !_unreadOnly || (n.read != true);
                    final matchesText = q.isEmpty ||
                        (n.title?.toLowerCase().contains(q) ?? false) ||
                        (n.message?.toLowerCase().contains(q) ?? false);
                    return matchesType && matchesUnread && matchesText;
                  }).toList();

                  if (filtered.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 80),
                      child: Center(child: Text('No notifications')),
                    );
                  }

                  return FutureBuilder<bool>(
                    future: _isAdmin(),
                    builder: (_, canDel) {
                      final canDelete = canDel.data == true;
                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) => _NotifTile(
                          key: ValueKey(filtered[i].id),
                          n: filtered[i],
                          onToggleRead: () => _toggleRead(filtered[i]),
                          onDelete: canDelete ? () => _deleteGlobal(filtered[i]) : null,
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),

        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: Text('Source: /notifications',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
        ),
      ],
    );
  }

  Future<void> _toggleRead(_Notif n) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final ref = FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('notification_reads').doc(n.id);
    try {
      final snap = await ref.get();
      if (snap.exists) {
        await ref.delete();
        _snack('Marked as unread');
      } else {
        await ref.set({'read': true, 'readAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
        _snack('Marked as read');
      }
    } catch (e) {
      _snack('Failed: $e', error: true);
    }
  }

  Future<void> _markAllRead() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      // Fetch ids of all notifications (limit must match stream limit)
      final notifs = await FirebaseFirestore.instance.collection('notifications').limit(800).get();
      if (notifs.docs.isEmpty) {
        _snack('Nothing to mark');
        return;
      }
      // Fetch existing read ids to write only missing ones
      final reads = await FirebaseFirestore.instance
          .collection('users').doc(uid)
          .collection('notification_reads').get();
      final have = reads.docs.map((d) => d.id).toSet();

      final batch = FirebaseFirestore.instance.batch();
      var writes = 0;
      for (final d in notifs.docs) {
        if (have.contains(d.id)) continue;
        batch.set(
          FirebaseFirestore.instance
              .collection('users').doc(uid)
              .collection('notification_reads').doc(d.id),
          {'read': true, 'readAt': FieldValue.serverTimestamp()},
          SetOptions(merge: true),
        );
        writes++;
      }
      if (writes > 0) await batch.commit();
      _snack(writes == 0 ? 'All already read' : 'Marked $writes as read');
    } catch (e) {
      _snack('Bulk failed: $e', error: true);
    }
  }

  Future<void> _deleteGlobal(_Notif n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete notification?'),
        content: Text(n.title ?? n.message ?? '(no content)'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await FirebaseFirestore.instance.collection('notifications').doc(n.id).delete();
      _snack('Deleted');
    } catch (e) {
      _snack('Delete failed: $e', error: true);
    }
  }

  // helpers
  static String _title(String v) => v.isEmpty ? '—' : v[0].toUpperCase() + v.substring(1);
  (Color, IconData) _typeStyle(String? raw) {
    final t = (raw ?? 'info').toLowerCase();
    switch (t) {
      case 'alert':
      case 'critical':
        return (const Color(0xFFEF4444), Icons.error_rounded);
      case 'warning':
        return (const Color(0xFFFFA43A), Icons.warning_amber_rounded);
      case 'system':
        return (const Color(0xFF64748B), Icons.settings_rounded);
      default:
        return (const Color(0xFF2563EB), Icons.notifications_rounded);
    }
  }

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
        content: Text(msg),
      ),
    );
  }
}

/* ─────────── Item row ─────────── */

class _NotifTile extends StatelessWidget {
  final _Notif n;
  final VoidCallback onToggleRead;
  final VoidCallback? onDelete;
  const _NotifTile({super.key, required this.n, required this.onToggleRead, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final (c, icon) = _typeStyle(n.type);
    final read = n.read == true;
    final title = n.title?.trim() ?? '';
    final hasTitle = title.isNotEmpty;
    final message = n.message?.trim() ?? '';

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onToggleRead,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Leading icon + unread dot
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    color: c.withOpacity(.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.withOpacity(.45)),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: c),
                ),
                if (!read)
                  Positioned(
                    right: -2, top: -2,
                    child: Container(
                      width: 10, height: 10,
                      decoration: const BoxDecoration(
                        color: Color(0xFF2563EB),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),

            // Texts
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasTitle)
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        decoration: read ? TextDecoration.lineThrough : TextDecoration.none,
                        decorationColor: Colors.black26,
                      ),
                    ),
                  if (message.isNotEmpty) ...[
                    if (hasTitle) const SizedBox(height: 2),
                    Text(message, style: TextStyle(color: Colors.black87.withOpacity(.9))),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(_since(n.createdAt),
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.black54)),
                      const Spacer(),
                      Text(_title(n.type),
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ],
              ),
            ),

            // Actions
            const SizedBox(width: 8),
            Wrap(
              spacing: 4,
              children: [
                IconButton(
                  tooltip: read ? 'Mark as unread' : 'Mark as read',
                  onPressed: onToggleRead,
                  icon: Icon(
                    read ? Icons.mark_email_unread_outlined : Icons.mark_email_read_outlined,
                    color: read ? const Color(0xFF334155) : const Color(0xFF16A34A),
                  ),
                ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Delete (admin)',
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _title(String v) => v.isEmpty ? '—' : v[0].toUpperCase() + v.substring(1);

  static (Color, IconData) _typeStyle(String? raw) {
    final t = (raw ?? 'info').toLowerCase();
    switch (t) {
      case 'alert':
      case 'critical':
        return (const Color(0xFFEF4444), Icons.error_rounded);
      case 'warning':
        return (const Color(0xFFFFA43A), Icons.warning_amber_rounded);
      case 'system':
        return (const Color(0xFF64748B), Icons.settings_rounded);
      default:
        return (const Color(0xFF2563EB), Icons.notifications_rounded);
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
}

/* ─────────── Card wrapper ─────────── */

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.66),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.outlineVariant),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(.04), blurRadius: 12, offset: const Offset(0, 8))],
        ),
        padding: const EdgeInsets.all(14),
        child: child,
      ),
    );
  }
}

/* ─────────── Model ─────────── */

class _Notif {
  final String id;
  final String type;   // alert | warning | info | system
  final String? title; // name
  final String? message; // description
  final DateTime? createdAt;
  final bool? read;

  _Notif({required this.id, required this.type, this.title, this.message, this.createdAt, this.read});

  _Notif copyWith({bool? read}) =>
      _Notif(id: id, type: type, title: title, message: message, createdAt: createdAt, read: read ?? this.read);

  factory _Notif.fromGlobalDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();

    // Parse timestamp robustly
    DateTime? ts;
    final raw = m['timestamp'] ?? m['createdAt'];
    if (raw is Timestamp) ts = raw.toDate();
    if (raw is int) ts = DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) ts = DateTime.tryParse(raw);

    // Normalize type from status/type/name
    final status = (m['status'] ?? m['type'] ?? '').toString().toUpperCase();
    final type = switch (status) {
      'CRITICAL' || 'ALERT' => 'alert',
      'WARNING' => 'warning',
      'SYSTEM' => 'system',
      _ => 'info',
    };

    return _Notif(
      id: d.id,
      type: type,
      title: (m['name'] ?? m['title'] ?? '').toString(),
      message: (m['description'] ?? m['message'] ?? m['body'] ?? '').toString(),
      createdAt: ts,
    );
  }
}
