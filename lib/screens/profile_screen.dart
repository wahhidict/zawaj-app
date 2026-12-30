import 'package:flutter/material.dart';

import '../app.dart';
import '../widgets/ui.dart';
import 'blocked_users_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.profile});
  final Map<String, dynamic> profile;

  @override
  Widget build(BuildContext context) {
    final gender = profile['gender'] == 'male' ? 'ذكر' : 'أنثى';
    final currentAge = profile['age'] as int;
    return SafeArea(
      child: Column(children: [
        const BrandHeader(title: 'حسابي', subtitle: 'بياناتك ومساحتك الخاصة'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .035), blurRadius: 18, offset: const Offset(0, 8))]),
                child: Column(children: [
                  AvatarView(url: profile['avatar_url'] as String?, name: profile['name'] as String?, size: 94),
                  const SizedBox(height: 14),
                  Text('${profile['name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF182A20))),
                  const SizedBox(height: 4),
                  Text('$currentAge سنة • $gender', style: const TextStyle(color: Color(0xFF7B8981))),
                  const SizedBox(height: 16),
                  const Divider(color: Color(0xFFEDF1EE)),
                  const Row(children: [Icon(Icons.verified_user_outlined, color: Color(0xFF0F5132), size: 19), SizedBox(width: 9), Expanded(child: Text('تاريخ الميلاد لا يظهر للآخرين.', style: TextStyle(fontSize: 12, color: Color(0xFF637269))))]),
                ]),
              ),
              const SizedBox(height: 14),
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: Color(0xFFE9EFEA)),
                ),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF8EEEE),
                    child: Icon(Icons.block_rounded, color: Color(0xFF9B5353)),
                  ),
                  title: const Text('الحسابات المحظورة',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('عرض المحظورين وإلغاء الحظر عند الحاجة'),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const BlockedUsersScreen(),
                  )),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: const Color(0xFFEAF1EC), borderRadius: BorderRadius.circular(20)),
                child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ميثاق مودة', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF0F5132), fontSize: 16)),
                  SizedBox(height: 8),
                  Text('نؤمن أن التعارف الجاد يبدأ بالصدق والاحترام. لا ترسل معلوماتك المالية أو كلمات المرور أو رموز التحقق لأي شخص.', style: TextStyle(fontSize: 12, height: 1.7, color: Color(0xFF56675C))),
                ]),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () async {
                  await supabase.auth.signOut();
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('تسجيل الخروج'),
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF9B5353), side: const BorderSide(color: Color(0xFFE8DADA)), minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}
