import 'package:flutter/material.dart';
import '../app.dart';
import '../widgets/ui.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final Stream<List<Map<String, dynamic>>> _stream;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _stream = supabase.from('notifications').stream(primaryKey: ['id'])
      .eq('user_id', supabase.auth.currentUser!.id)
      .order('created_at', ascending: false).asBroadcastStream();
  }

  Future<void> _open(Map<String, dynamic> item) async {
    final id = item['id'] as String;
    if (item['is_read'] != true && _busy.add(id)) {
      setState(() {});
      try {
        await supabase.from('notifications').update({'is_read': true}).eq('id', id);
      } catch (_) {
        _busy.remove(id);
        if (mounted) setState(() {});
        return;
      }
      _busy.remove(id);
    }
    if (!mounted) return;
    final target = item['target_tab'] as String? ?? '';
    widget.onNavigate(target == 'chats' ? 2 : target == 'likes' || target == 'activity' ? 1 : 0);
  }

  Future<void> _markAllRead(List<Map<String, dynamic>> rows) async {
    final unread = rows.where((row) => row['is_read'] != true).length;
    if (unread == 0) { return; }
    try {
      await supabase.from('notifications').update({'is_read': true})
        .eq('user_id', supabase.auth.currentUser!.id).eq('is_read', false);
    } catch (_) {
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تحديث الإشعارات. حاول مجدداً.')),
      ); }
    }
  }

  IconData _icon(String type) => switch (type) {
    'like' => Icons.favorite_rounded,
    'match' => Icons.favorite_rounded,
    'message' => Icons.chat_bubble_rounded,
    'visit' => Icons.visibility_rounded,
    _ => Icons.notifications_active_rounded,
  };

  Color _color(String type) => switch (type) {
    'like' => const Color(0xFFB85D76),
    'match' => const Color(0xFFC29A45),
    'message' => MawaddaPalette.emerald,
    'visit' => const Color(0xFF6C8291),
    _ => MawaddaPalette.emeraldLight,
  };

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(children: [
      StreamBuilder<List<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snapshot) {
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          final unread = rows.where((row) => row['is_read'] != true).length;
          return Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(22, 18, 18, 12),
            child: Row(children: [
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('الإشعارات', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: MawaddaPalette.ink)),
                SizedBox(height: 4),
                Text('ابقَ على اطلاع بكل جديد في مَوَدَّة', style: TextStyle(fontSize: 12, color: MawaddaPalette.muted)),
              ])),
              if (unread > 0) TextButton.icon(
                onPressed: () => _markAllRead(rows),
                icon: const Icon(Icons.done_all_rounded, size: 17),
                label: const Text('قراءة الكل'),
              ),
            ]),
          );
        },
      ),
      Expanded(child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) { return const EmptyState(
            icon: Icons.cloud_off_rounded, title: 'تعذر تحميل الإشعارات',
            subtitle: 'تحقق من اتصال الإنترنت وحاول مجدداً.'); }
          if (!snapshot.hasData) { return const Center(child: CircularProgressIndicator()); }
          final rows = snapshot.data!;
          if (rows.isEmpty) { return const EmptyState(
            icon: Icons.notifications_none_rounded, title: 'لا توجد إشعارات حالياً',
            subtitle: 'سنخبرك هنا عندما يصلك إعجاب أو رسالة أو زيارة جديدة.'); }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 9),
            itemBuilder: (context, index) {
              final item = rows[index];
              final type = item['type'] as String? ?? '';
              final read = item['is_read'] == true;
              final color = _color(type);
              final created = (item['created_at'] as String? ?? '');
              final time = created.length >= 16 ? created.substring(0, 16).replaceFirst('T', ' · ') : 'الآن';
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _busy.contains(item['id']) ? null : () => _open(item),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: read ? Colors.white : const Color(0xFFF0F5F0),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: read ? MawaddaPalette.line : const Color(0xFFD8E6DA)),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(width: 44, height: 44,
                        decoration: BoxDecoration(color: color.withValues(alpha: .10), shape: BoxShape.circle),
                        child: Icon(_icon(type), color: color, size: 21)),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${item['title'] ?? 'إشعار جديد'}',
                          style: TextStyle(fontWeight: read ? FontWeight.w700 : FontWeight.w900,
                            fontSize: 13, color: MawaddaPalette.ink)),
                        const SizedBox(height: 4),
                        Text('${item['body'] ?? ''}',
                          style: const TextStyle(fontSize: 11, height: 1.5, color: MawaddaPalette.muted)),
                        const SizedBox(height: 6),
                        Text(time, style: const TextStyle(fontSize: 9, color: MawaddaPalette.muted)),
                      ])),
                      if (!read) Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 5),
                        decoration: const BoxDecoration(color: MawaddaPalette.emerald, shape: BoxShape.circle)),
                    ]),
                  ),
                ),
              );
            },
          );
        },
      )),
    ]),
  );
}
