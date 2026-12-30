import 'package:flutter/material.dart';

import '../app.dart';
import '../widgets/ui.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key, required this.onOpenChats});
  final VoidCallback onOpenChats;
  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late final String _uid;
  late final Stream<List<Map<String, dynamic>>> _likes;
  late final Stream<List<Map<String, dynamic>>> _chats;
  late final Stream<List<Map<String, dynamic>>> _favorites;
  late final Stream<List<Map<String, dynamic>>> _visits;
  int _segment = 0;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _uid = supabase.auth.currentUser!.id;
    _likes = supabase.from('likes').stream(primaryKey: ['actor_id', 'target_id'])
        .eq('target_id', _uid).order('created_at', ascending: false).asBroadcastStream();
    _chats = supabase.from('chats').stream(primaryKey: ['id']).asBroadcastStream();
    _favorites = supabase.from('favorites').stream(primaryKey: ['user_id', 'profile_id'])
        .eq('user_id', _uid).order('created_at', ascending: false).asBroadcastStream();
    _visits = supabase.from('profile_visits').stream(primaryKey: ['id'])
        .eq('visited_id', _uid).order('created_at', ascending: false).asBroadcastStream();
  }

  Set<String> _matchedIds(List<Map<String, dynamic>> chats) {
    final ids = <String>{};
    for (final chat in chats) {
      final a = chat['user1_id'] as String?;
      final b = chat['user2_id'] as String?;
      if (a == _uid && b != null) ids.add(b);
      if (b == _uid && a != null) ids.add(a);
    }
    return ids;
  }

  Future<List<Map<String, dynamic>>> _loadPeople(Set<String> ids) async {
    if (ids.isEmpty) return [];
    final rows = await supabase.from('discovery_profiles')
        .select('id,name,age,gender,avatar_url,city,education,marital_status')
        .inFilter('id', ids.toList());
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> _likeBack(Map<String, dynamic> person) async {
    final id = person['id'] as String;
    if (!_busy.add(id)) return;
    setState(() {});
    try {
      final result = await supabase.rpc('like_profile', params: {'p_target_id': id});
      final match = (result as List).first as Map<String, dynamic>;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(match['matched'] == true
            ? 'أصبحتما متوافقين! يمكنكما بدء المحادثة 💚'
            : 'تم إرسال الإعجاب بنجاح.'),
      ));
      if (match['matched'] == true) { widget.onOpenChats(); }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر إرسال الإعجاب. حاول مجدداً.')),
        );
      }
    } finally {
      _busy.remove(id);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(child: Column(children: [
      const BrandHeader(title: 'نشاطك', subtitle: 'كل ما يتعلّق باهتمام الآخرين وتفاعلاتك'),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          _tab('الإعجابات', 0, Icons.favorite_rounded),
          _tab('التوافقات', 1, Icons.favorite_border_rounded),
          _tab('المفضلة', 2, Icons.bookmark_rounded),
          _tab('زيارات ملفك', 3, Icons.visibility_rounded),
        ]),
      ),
      const SizedBox(height: 8),
      Expanded(child: IndexedStack(index: _segment, children: [
        _likesView(), _matchesView(), _favoritesView(), _visitsView(),
      ])),
    ]));
  }

  Widget _tab(String label, int index, IconData icon) {
    final selected = _segment == index;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 7),
      child: ChoiceChip(
        selected: selected,
        onSelected: (_) => setState(() => _segment = index),
        avatar: Icon(icon, size: 16, color: selected ? Colors.white : MawaddaPalette.emerald),
        label: Text(label),
        selectedColor: MawaddaPalette.emerald,
        backgroundColor: Colors.white,
        side: BorderSide(color: selected ? MawaddaPalette.emerald : MawaddaPalette.line),
        labelStyle: TextStyle(color: selected ? Colors.white : MawaddaPalette.ink,
          fontWeight: FontWeight.w800, fontSize: 11),
      ),
    );
  }

  Widget _likesView() => StreamBuilder<List<Map<String, dynamic>>>(
    stream: _likes,
    builder: (context, likesSnapshot) => StreamBuilder<List<Map<String, dynamic>>>(
      stream: _chats,
      builder: (context, chatsSnapshot) {
        if (likesSnapshot.hasError || chatsSnapshot.hasError) return _errorState();
        if (!likesSnapshot.hasData || !chatsSnapshot.hasData) return _loading();
        final matched = _matchedIds(chatsSnapshot.data!);
        final rows = likesSnapshot.data!.where((row) => !matched.contains(row['actor_id'])).toList();
        return _peopleContent(
          rows.map((row) => row['actor_id'] as String).toSet(),
          emptyTitle: 'لا توجد إعجابات جديدة',
          emptySubtitle: 'عندما يهتم أحد بملفك سيظهر هنا.',
          action: (person) => FilledButton.icon(
            onPressed: _busy.contains(person['id']) ? null : () => _likeBack(person),
            icon: _busy.contains(person['id'])
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.favorite_rounded, size: 16),
            label: const Text('إعجاب'),
          ),
        );
      },
    ),
  );

  Widget _matchesView() => StreamBuilder<List<Map<String, dynamic>>>(
    stream: _chats,
    builder: (context, snapshot) {
      if (snapshot.hasError) { return _errorState(); }
      if (!snapshot.hasData) { return _loading(); }
      return _peopleContent(_matchedIds(snapshot.data!),
        emptyTitle: 'لا توجد توافقات بعد',
        emptySubtitle: 'عندما يكون الإعجاب متبادلاً ستجد توافقاتك هنا.',
        action: (_) => OutlinedButton.icon(
          onPressed: widget.onOpenChats,
          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
          label: const Text('فتح المحادثات'),
        ),
      );
    },
  );

  Widget _favoritesView() => StreamBuilder<List<Map<String, dynamic>>>(
    stream: _favorites,
    builder: (context, snapshot) {
      if (snapshot.hasError) return _errorState();
      if (!snapshot.hasData) return _loading();
      return _peopleContent(snapshot.data!.map((row) => row['profile_id'] as String).toSet(),
        emptyTitle: 'قائمتك فارغة',
        emptySubtitle: 'احفظ الملفات التي تود العودة إليها لاحقاً.');
    },
  );

  Widget _visitsView() => StreamBuilder<List<Map<String, dynamic>>>(
    stream: _visits,
    builder: (context, snapshot) {
      if (snapshot.hasError) return _errorState();
      if (!snapshot.hasData) return _loading();
      return _peopleContent(snapshot.data!.map((row) => row['visitor_id'] as String).toSet(),
        emptyTitle: 'لا توجد زيارات بعد',
        emptySubtitle: 'ستظهر هنا الحسابات التي زارت ملفك الشخصي.');
    },
  );

  Widget _peopleContent(Set<String> ids, {
    required String emptyTitle,
    required String emptySubtitle,
    Widget Function(Map<String, dynamic>)? action,
  }) {
    if (ids.isEmpty) {
      return EmptyState(icon: Icons.people_outline_rounded,
        title: emptyTitle, subtitle: emptySubtitle);
    }
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _loadPeople(ids),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _errorState();
        if (!snapshot.hasData) return _loading();
        final people = snapshot.data!;
        if (people.isEmpty) {
          return EmptyState(icon: Icons.people_outline_rounded,
            title: emptyTitle, subtitle: emptySubtitle);
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          itemCount: people.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final person = people[index];
            return Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: MawaddaPalette.line),
                boxShadow: [BoxShadow(color: MawaddaPalette.emerald.withValues(alpha: .045),
                  blurRadius: 16, offset: const Offset(0, 6))]),
              child: Row(children: [
                AvatarView(url: person['avatar_url'] as String?, name: person['name'] as String?, size: 58),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${person['name'] ?? 'مستخدم'}', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: MawaddaPalette.ink)),
                  const SizedBox(height: 3),
                  Text('${person['age'] ?? ''} سنة · ${person['city'] ?? 'غير محدد'}',
                    style: const TextStyle(fontSize: 11, color: MawaddaPalette.muted)),
                  const SizedBox(height: 5),
                  Text('${person['education'] ?? 'غير محدد'} · ${person['marital_status'] ?? 'غير محدد'}',
                    style: const TextStyle(fontSize: 10, color: MawaddaPalette.muted)),
                ])),
                if (action != null) action(person),
              ]),
            );
          },
        );
      },
    );
  }

  Widget _loading() => const Center(child: CircularProgressIndicator());
  Widget _errorState() => const EmptyState(icon: Icons.cloud_off_rounded,
    title: 'تعذر تحميل النشاط', subtitle: 'تحقق من اتصال الإنترنت ثم أعد المحاولة.');
}
