import 'package:flutter/material.dart';

import '../app.dart';
import '../widgets/ui.dart';
import 'chat_screen.dart';
import '../utils/chat_helpers.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  int _refreshVersion = 0;
  late final Stream<List<Map<String, dynamic>>> _unreadMessages;
  final Map<String, Future<List<Map<String, dynamic>>>> _peopleFutures = {};

  @override
  void initState() {
    super.initState();
    _unreadMessages = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('is_read', false);
  }

  void _refreshAfterBlock() => setState(() => _refreshVersion++);

  @override
  Widget build(BuildContext context) {
    final uid = supabase.auth.currentUser!.id;
    return SafeArea(
      child: Column(children: [
        const BrandHeader(title: 'محادثاتي', subtitle: 'تواصل باحترام ووضوح'),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            key: ValueKey(_refreshVersion),
            stream: supabase.from('chats').stream(primaryKey: ['id']).order('updated_at', ascending: false),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return const EmptyState(icon: Icons.chat_bubble_outline, title: 'تعذر تحميل المحادثات', subtitle: 'تحقق من اتصال الإنترنت ثم أعد فتح الصفحة.');
              final chats = snapshot.data ?? [];
              if (chats.isEmpty) return const EmptyState(icon: Icons.forum_outlined, title: 'لا توجد محادثات بعد', subtitle: 'عندما تجد شخصاً مناسباً وتبدأ محادثة، ستظهر هنا.');
              final otherIds = chats.map((chat) => chat['user1_id'] == uid ? chat['user2_id'] as String : chat['user1_id'] as String).toSet().toList()..sort();
              final peopleFuture = _peopleFutures.putIfAbsent(
                otherIds.join(','),
                () => supabase.from('discovery_profiles').select('id,name,age,gender,avatar_url').inFilter('id', otherIds),
              );
              return StreamBuilder<List<Map<String, dynamic>>>(
                stream: _unreadMessages,
                builder: (context, unreadSnapshot) {
                  final unreadCounts = unreadMessageCountsByChat(
                    unreadSnapshot.data ?? const [],
                    uid,
                  );
                  return FutureBuilder<List<Map<String, dynamic>>>(
                future: peopleFuture,
                builder: (context, peopleSnapshot) {
                  if (!peopleSnapshot.hasData) return const Center(child: CircularProgressIndicator());
                  final people = {for (final p in peopleSnapshot.data!) p['id'] as String: p};
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                    itemCount: chats.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, indent: 72, color: Color(0xFFE9EEE9)),
                    itemBuilder: (context, index) {
                      final chat = chats[index];
                      final otherId = chat['user1_id'] == uid ? chat['user2_id'] as String : chat['user1_id'] as String;
                      final person = people[otherId];
                      if (person == null) return const SizedBox.shrink();
                      final unreadCount = unreadCounts[chat['id'] as String] ?? 0;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                        leading: AvatarView(url: person['avatar_url'] as String?, name: person['name'] as String?, size: 56),
                        title: Text('${person['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text((chat['last_message'] as String?)?.isNotEmpty == true ? chat['last_message'] as String : 'ابدأ الحديث برسالة لطيفة', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF849088), fontSize: 12)),
                        ),
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(_time(chat['updated_at'] as String?), style: const TextStyle(fontSize: 10, color: Color(0xFF9AA59E))),
                            if (unreadCount > 0) ...[
                              const SizedBox(height: 5),
                              Container(
                                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF17664B),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  unreadCount > 99 ? '99+' : '$unreadCount',
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ],
                        ),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(chatId: chat['id'] as String, otherUser: person, onBlocked: _refreshAfterBlock))),
                      );
                    },
                  );
                },
              );
                },
              );
            },
          ),
        ),
      ]),
    );
  }

  String _time(String? value) {
    if (value == null) return '';
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return '';
    final now = DateTime.now();
    if (now.difference(date).inDays == 0) {
      final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
      final minute = date.minute.toString().padLeft(2, '0');
      return '$hour:$minute ${date.hour >= 12 ? 'م' : 'ص'}';
    }
    return '${date.day}/${date.month}';
  }
}
