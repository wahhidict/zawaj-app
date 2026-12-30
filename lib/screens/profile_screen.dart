import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app.dart';
import '../widgets/ui.dart';
import 'blocked_users_screen.dart';
import '../services/chat_sound_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.profile});
  final Map<String, dynamic> profile;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Map<String, dynamic> _profile;
  bool _saving = false;
  bool _chatSoundsEnabled = ChatSoundService.instance.enabled;

  static const _cities = ['دمشق','ريف دمشق','حلب','حمص','حماة','اللاذقية','طرطوس','إدلب','درعا','السويداء','دير الزور','الرقة','الحسكة','القنيطرة','خارج سوريا'];
  static const _education = ['غير محدد','ثانوية','معهد','دبلوم','بكالوريوس','ماجستير','دكتوراه','أخرى'];
  static const _marital = ['غير محدد','أعزب','متزوج','مطلق','أرمل'];

  @override
  void initState() {
    super.initState();
    _profile = Map<String, dynamic>.from(widget.profile);
  }

  Future<void> _editDetails() async {
    var city = (_profile['city'] as String?) ?? 'دمشق';
    var education = (_profile['education'] as String?) ?? 'غير محدد';
    var marital = (_profile['marital_status'] as String?) ?? 'غير محدد';
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('تعديل بيانات الملف'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _dropdown('المدينة', city, _cities, (v) => setDialogState(() => city = v)),
              const SizedBox(height: 12),
              _dropdown('المستوى التعليمي', education, _education, (v) => setDialogState(() => education = v)),
              const SizedBox(height: 12),
              _dropdown('الحالة الاجتماعية', marital, _marital, (v) => setDialogState(() => marital = v)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, {
              'city': city, 'education': education, 'marital_status': marital,
            }), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await supabase.rpc('update_my_profile_details', params: {
        'p_city': result['city'],
        'p_education': result['education'],
        'p_marital_status': result['marital_status'],
      });
      if (!mounted) return;
      setState(() => _profile.addAll(result));
      _message('تم تحديث بياناتك بنجاح.');
    } on PostgrestException catch (error) {
      _message('تعذر تحديث البيانات: ${error.message}');
    } catch (_) {
      _message('تعذر تحديث البيانات. حاول مجدداً.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setChatSoundsEnabled(bool value) async {
    await ChatSoundService.instance.setEnabled(value);
    if (!mounted) return;
    setState(() => _chatSoundsEnabled = value);
  }

  Future<void> _setPhotoBlurred(bool value) async {
    setState(() => _saving = true);
    try {
      await supabase.rpc('set_my_photo_blurred', params: {'p_blurred': value});
      if (!mounted) return;
      setState(() => _profile['photo_blurred'] = value);
      _message(value ? 'سيظهر وجهك مموهاً في الاستكشاف.' : 'ستظهر صورتك بوضوح في الاستكشاف.');
    } catch (_) {
      _message('تعذر تغيير إعداد الصورة.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Widget _dropdown(String label, String value, List<String> options, ValueChanged<String> onChanged) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
      items: options.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
      onChanged: (v) { if (v != null) onChanged(v); },
    );
  }

  @override
  Widget build(BuildContext context) {
    final gender = _profile['gender'] == 'male' ? 'ذكر' : 'أنثى';
    final currentAge = (_profile['age'] as num?)?.toInt() ?? 0;
    final city = _profile['city'] as String? ?? 'غير محدد';
    final education = _profile['education'] as String? ?? 'غير محدد';
    final marital = _profile['marital_status'] as String? ?? 'غير محدد';
    final blurred = _profile['photo_blurred'] == true;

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
                  AvatarView(url: _profile['avatar_url'] as String?, name: _profile['name'] as String?, size: 94),
                  const SizedBox(height: 14),
                  Text('${_profile['name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF182A20))),
                  const SizedBox(height: 4),
                  Text('$currentAge سنة • $gender', style: const TextStyle(color: Color(0xFF7B8981))),
                  const SizedBox(height: 14),
                  Wrap(alignment: WrapAlignment.center, spacing: 7, runSpacing: 7, children: [
                    _infoChip(Icons.location_on_outlined, city),
                    _infoChip(Icons.school_outlined, education),
                    _infoChip(Icons.favorite_border_rounded, marital),
                  ]),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _editDetails,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('تعديل بيانات الملف'),
                  ),
                  const Divider(color: Color(0xFFEDF1EE)),
                  const Row(children: [Icon(Icons.verified_user_outlined, color: Color(0xFF0F5132), size: 19), SizedBox(width: 9), Expanded(child: Text('تاريخ الميلاد لا يظهر للآخرين.', style: TextStyle(fontSize: 12, color: Color(0xFF637269))))]),
                ]),
              ),
              const SizedBox(height: 14),
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE9EFEA))),
                child: SwitchListTile.adaptive(
                  value: blurred,
                  onChanged: _saving ? null : _setPhotoBlurred,
                  activeColor: const Color(0xFF0F5132),
                  secondary: const CircleAvatar(backgroundColor: Color(0xFFEAF1EC), child: Icon(Icons.blur_on_rounded, color: Color(0xFF0F5132))),
                  title: const Text('تمويه صورتي في الاستكشاف', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('يمكن للآخرين الضغط على الصورة لعرضها أثناء التجربة.', style: TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE9EFEA))),
                child: SwitchListTile.adaptive(
                  value: _chatSoundsEnabled,
                  onChanged: _setChatSoundsEnabled,
                  activeColor: const Color(0xFF0F5132),
                  secondary: const CircleAvatar(backgroundColor: Color(0xFFEAF1EC), child: Icon(Icons.volume_up_rounded, color: Color(0xFF0F5132))),
                  title: const Text('أصوات المحادثة', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('نغمة عند إرسال رسالة أو وصول رسالة جديدة داخل المحادثة.', style: TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE9EFEA))),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Color(0xFFF8EEEE), child: Icon(Icons.block_rounded, color: Color(0xFF9B5353))),
                  title: const Text('الحسابات المحظورة', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('عرض المحظورين وإلغاء الحظر عند الحاجة'),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BlockedUsersScreen())),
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
                onPressed: () async { await supabase.auth.signOut(); },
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

  Widget _infoChip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(color: const Color(0xFFEAF1EC), borderRadius: BorderRadius.circular(18)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 14, color: const Color(0xFF0F5132)),
      const SizedBox(width: 5),
      Text(text, style: const TextStyle(fontSize: 11, color: Color(0xFF52645A), fontWeight: FontWeight.w700)),
    ]),
  );
}
