import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app.dart';
import '../config/app_config.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key, required this.userId, required this.onSaved});
  final String userId;
  final VoidCallback onSaved;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _picker = ImagePicker();
  DateTime? _birthDate;
  String _gender = 'male';
  String _city = 'دمشق';
  String _education = 'غير محدد';
  String _maritalStatus = 'غير محدد';
  bool _photoBlurred = true;
  Uint8List? _imageBytes;
  String? _imageExt;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  int? get _age => _birthDate == null ? null : calculateAge(_birthDate!);

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final latest = DateTime(now.year - 18, now.month, now.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: latest,
      helpText: 'اختر تاريخ ميلادك',
      confirmText: 'تأكيد',
      cancelText: 'إلغاء',
    );
    if (selected != null) setState(() => _birthDate = selected);
  }

  Future<void> _chooseImage() async {
    final file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 86, maxWidth: 1200);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final ext = file.name.toLowerCase().split('.').last;
    if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
      _message('اختر صورة بصيغة JPG أو PNG أو WEBP.');
      return;
    }
    setState(() { _imageBytes = bytes; _imageExt = ext == 'jpeg' ? 'jpg' : ext; });
  }

  Future<String?> _uploadAvatar() async {
    if (_imageBytes == null || _imageExt == null) return null;
    final path = '${widget.userId}/${DateTime.now().microsecondsSinceEpoch}.$_imageExt';
    final contentType = switch (_imageExt) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    await supabase.storage.from(AppConfig.avatarBucket).uploadBinary(
      path,
      _imageBytes!,
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );
    return supabase.storage.from(AppConfig.avatarBucket).getPublicUrl(path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_birthDate == null) { _message('يرجى اختيار تاريخ الميلاد.'); return; }
    if (_age == null || _age! < 18) { _message('التطبيق مخصص لمن أتمّ 18 عاماً.'); return; }
    setState(() => _busy = true);
    try {
      final avatarUrl = await _uploadAvatar();
      await supabase.rpc('save_my_profile', params: {
        'p_name': _name.text.trim(),
        'p_birth_date': _birthDate!.toIso8601String().split('T').first,
        'p_age': _age,
        'p_gender': _gender,
        'p_avatar_url': avatarUrl,
        'p_city': _city,
        'p_education': _education,
        'p_marital_status': _maritalStatus,
        'p_photo_blurred': _photoBlurred,
      });
      widget.onSaved();
    } on StorageException catch (error) {
      _message('تعذر رفع الصورة: ${error.message}');
    } on PostgrestException catch (error) {
      _message('تعذر حفظ الملف الشخصي: ${error.message}');
    } catch (_) {
      _message('حدث خطأ أثناء حفظ الملف. حاول مجدداً.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إكمال الملف الشخصي')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SizedBox(height: 8),
                  const Text('أهلاً بك في مودة', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: Color(0xFF0F5132))),
                  const SizedBox(height: 5),
                  const Text('بعض المعلومات البسيطة تساعدنا على تقديم تجربة مناسبة وآمنة.', style: TextStyle(color: Color(0xFF7B8981), height: 1.5)),
                  const SizedBox(height: 26),
                  Center(
                    child: GestureDetector(
                      onTap: _chooseImage,
                      child: Stack(alignment: Alignment.bottomLeft, children: [
                        Container(
                          width: 124, height: 124,
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFD4AF37), width: 2), color: const Color(0xFFEAF1EC)),
                          clipBehavior: Clip.antiAlias,
                          child: _imageBytes == null
                              ? const Icon(Icons.person_rounded, size: 60, color: Color(0xFF0F5132))
                              : Image.memory(_imageBytes!, fit: BoxFit.cover),
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(color: Color(0xFF0F5132), shape: BoxShape.circle),
                          child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 9),
                  const Text('الصورة الشخصية (اختيارية)', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF7B8981), fontSize: 12)),
                  const SizedBox(height: 25),
                  const Text('الاسم', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _name,
                    maxLength: 60,
                    decoration: const InputDecoration(hintText: 'كيف تحب أن يظهر اسمك؟', prefixIcon: Icon(Icons.person_outline_rounded), counterText: ''),
                    validator: (value) => (value?.trim().length ?? 0) < 2 ? 'اكتب اسماً من حرفين على الأقل' : null,
                  ),
                  const SizedBox(height: 18),
                  const Text('تاريخ الميلاد', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _chooseDate,
                    icon: const Icon(Icons.calendar_month_rounded),
                    label: Text(_birthDate == null ? 'اختر تاريخ الميلاد' : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}  •  العمر ${_age ?? ''} سنة'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54), foregroundColor: const Color(0xFF0F5132), side: const BorderSide(color: Color(0xFFDCE6DF)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                  ),
                  const SizedBox(height: 18),
                  const Text('الجنس', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(children: [
                    _genderChoice('male', 'ذكر', Icons.male_rounded),
                    const SizedBox(width: 12),
                    _genderChoice('female', 'أنثى', Icons.female_rounded),
                  ]),
                  const SizedBox(height: 20),
                  _profileDropdown(
                    label: 'المدينة',
                    value: _city,
                    values: const ['دمشق','ريف دمشق','حلب','حمص','حماة','اللاذقية','طرطوس','إدلب','درعا','السويداء','دير الزور','الرقة','الحسكة','القنيطرة','خارج سوريا'],
                    onChanged: (value) => setState(() => _city = value),
                  ),
                  const SizedBox(height: 14),
                  _profileDropdown(
                    label: 'المستوى التعليمي',
                    value: _education,
                    values: const ['غير محدد','ثانوية','معهد','دبلوم','بكالوريوس','ماجستير','دكتوراه','أخرى'],
                    onChanged: (value) => setState(() => _education = value),
                  ),
                  const SizedBox(height: 14),
                  _profileDropdown(
                    label: 'الحالة الاجتماعية',
                    value: _maritalStatus,
                    values: const ['غير محدد','أعزب','متزوج','مطلق','أرمل'],
                    onChanged: (value) => setState(() => _maritalStatus = value),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _photoBlurred,
                    activeColor: const Color(0xFF0F5132),
                    title: const Text('تمويه صورتي في الاستكشاف', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: const Text('يمكن للآخرين الضغط على الصورة لعرضها أثناء التجربة.', style: TextStyle(fontSize: 11)),
                    onChanged: (value) => setState(() => _photoBlurred = value),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _busy ? null : _save,
                    child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('حفظ ومتابعة'),
                  ),
                  const SizedBox(height: 12),
                  const Text('يشترط أن يكون المستخدم قد أتمّ 18 عاماً. تاريخ ميلادك يبقى خاصاً ولا يظهر في بطاقات الاستكشاف.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Color(0xFF87938B), height: 1.6)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _profileDropdown({
    required String label,
    required String value,
    required List<String> values,
    required ValueChanged<String> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.expand_more_rounded, color: Color(0xFF0F5132)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      items: values.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
      onChanged: (next) { if (next != null) onChanged(next); },
    );
  }

  Widget _genderChoice(String value, String label, IconData icon) {
    final selected = _gender == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _gender = value),
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFE8F1EA) : Colors.white,
            border: Border.all(color: selected ? const Color(0xFF0F5132) : const Color(0xFFE1E9E3), width: selected ? 1.4 : 1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: const Color(0xFF0F5132)), const SizedBox(width: 8), Text(label, style: const TextStyle(fontWeight: FontWeight.w700))]),
        ),
      ),
    );
  }
}

int calculateAge(DateTime birthDate) {
  final now = DateTime.now();
  var age = now.year - birthDate.year;
  if (now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day)) age--;
  return age;
}
