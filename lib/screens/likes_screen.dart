import 'package:flutter/material.dart';
import '../app.dart';
import '../widgets/ui.dart';
import 'chat_screen.dart';

class LikesScreen extends StatefulWidget {
  const LikesScreen({super.key});
  @override
  State<LikesScreen> createState() => _LikesScreenState();
}

class _LikesScreenState extends State<LikesScreen> {
  late final Stream<List<Map<String, dynamic>>> _likesStream;
  late final Stream<List<Map<String, dynamic>>> _chatsStream;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _likesStream = supabase
        .from('likes')
        .stream(primaryKey: ['actor_id', 'target_id'])
        .eq('target_id', supabase.auth.currentUser!.id)
        .order('created_at', ascending: false);
    _chatsStream = supabase.from('chats').stream(primaryKey: ['id']);
  }

  Future<void> _likeBack(Map<String, dynamic> person) async {
    final id = person['id'] as String;
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      final result = await supabase.rpc('like_profile', params: {'p_target_id': id});
      final match = (result as List).first as Map<String, dynamic>;
      if (!mounted) return;
      if (match['matched'] == true && match['chat_id'] != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أصبحتما متوافقين! يمكنكما بدء الحديث 💚')),
        );
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: match['chat_id'] as String,
            otherUser: person,
          ),
        ));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال الإعجاب.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر إرسال الإعجاب حالياً. حاول مجدداً.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(children: [
        const BrandHeader(title: 'الإعجابات', subtitle: 'الأشخاص المهتمون بالتعرّف عليك 💚'),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: _likesStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return const EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'تعذر تحميل الإعجابات',
                  subtitle: 'تحقق من الاتصال ثم أعد المحاولة.',
                );
              }
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) {
                return const EmptyState(
                  icon: Icons.favorite_border_rounded,
                  title: 'لا توجد إعجابات جديدة بعد',
                  subtitle: 'عندما يعجب بك أحد، ستجد ملفه هنا ويمكنك مبادلته الإعجاب.',
                );
              }
              return StreamBuilder<List<Map<String, dynamic>>>(
                stream: _chatsStream,
                builder: (context, chatsSnapshot) {
                  final matchedUserIds = <String>{};
                  for (final chat in chatsSnapshot.data ?? const []) {
                    final first = chat['user1_id'];
                    final second = chat['user2_id'];
                    final uid = supabase.auth.currentUser!.id;
                    if (first == uid && second is String) {
                      matchedUserIds.add(second);
                    } else if (second == uid && first is String) {
                      matchedUserIds.add(first);
                    }
                  }
                  final pendingRows = rows.where(
                    (row) => !matchedUserIds.contains(row['actor_id']),
                  ).toList();
                  if (pendingRows.isEmpty) {
                    return const EmptyState(
                      icon: Icons.favorite_rounded,
                      title: 'كل الإعجابات الجديدة تمت مراجعتها',
                      subtitle: 'ستظهر هنا الإعجابات التي لم تتحول بعد إلى تطابق.',
                    );
                  }
                  final ids = pendingRows.map((row) => row['actor_id'] as String).toSet().toList();
                  return FutureBuilder<List<Map<String, dynamic>>>(
                future: supabase
                    .from('discovery_profiles')
                    .select('id,name,age,gender,avatar_url')
                    .inFilter('id', ids),
                builder: (context, peopleSnapshot) {
                  if (!peopleSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final people = {
                    for (final p in peopleSnapshot.data!) p['id'] as String: p
                  };
                  final visible = pendingRows
                      .map((row) => people[row['actor_id'] as String])
                      .whereType<Map<String, dynamic>>()
                      .toList();
                  if (visible.isEmpty) {
                    return const EmptyState(
                      icon: Icons.favorite_border_rounded,
                      title: 'لا توجد إعجابات متاحة',
                      subtitle: 'قد تكون بعض الحسابات لم تعد متاحة.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                    itemCount: visible.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final person = visible[index];
                      final id = person['id'] as String;
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFE9EFEA)),
                        ),
                        child: Row(children: [
                          AvatarView(
                            url: person['avatar_url'] as String?,
                            name: person['name'] as String?,
                            size: 58,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${person['name']}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800, fontSize: 15)),
                                Text('${person['age']} سنة',
                                    style: const TextStyle(
                                        color: Color(0xFF849088), fontSize: 12)),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: _busy.contains(id) ? null : () => _likeBack(person),
                            icon: _busy.contains(id)
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.favorite_rounded, size: 17),
                            label: const Text('إعجاب'),
                          ),
                        ]),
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
}
