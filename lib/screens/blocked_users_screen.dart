import 'package:flutter/material.dart';
import '../app.dart';
import '../widgets/ui.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});
  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late Future<List<Map<String, dynamic>>> _future;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final uid = supabase.auth.currentUser!.id;
    final blocks = await supabase
        .from('blocks')
        .select('blocked_id,created_at')
        .eq('blocker_id', uid)
        .order('created_at', ascending: false);
    if (blocks.isEmpty) return [];
    final ids = blocks.map((row) => row['blocked_id'] as String).toList();
    final people = await supabase
        .from('discovery_profiles')
        .select('id,name,age,gender,avatar_url')
        .inFilter('id', ids);
    return people.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> _unblock(Map<String, dynamic> person) async {
    final id = person['id'] as String;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إلغاء الحظر؟'),
        content: Text('هل تريد السماح لـ ${person['name']} بالتواصل معك مجدداً؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إبقاء الحظر'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إلغاء الحظر'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _busy.add(id));
    try {
      await supabase
          .from('blocks')
          .delete()
          .eq('blocker_id', supabase.auth.currentUser!.id)
          .eq('blocked_id', id);
      if (!mounted) return;
      setState(() {
        _busy.remove(id);
        _future = _load();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إلغاء الحظر.')),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _busy.remove(id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر إلغاء الحظر. حاول مجدداً.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الحسابات المحظورة')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'تعذر تحميل القائمة',
              subtitle: 'تحقق من اتصال الإنترنت وحاول مجدداً.',
            );
          }
          final people = snapshot.data ?? [];
          if (people.isEmpty) {
            return const EmptyState(
              icon: Icons.shield_outlined,
              title: 'قائمتك خالية',
              subtitle: 'الحسابات التي تحظرها ستظهر هنا ويمكنك إلغاء الحظر في أي وقت.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: people.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final person = people[index];
              final id = person['id'] as String;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                leading: AvatarView(
                  url: person['avatar_url'] as String?,
                  name: person['name'] as String?,
                ),
                title: Text('${person['name']}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('محظور من حسابك'),
                trailing: TextButton(
                  onPressed: _busy.contains(id) ? null : () => _unblock(person),
                  child: _busy.contains(id)
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('إلغاء الحظر'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
