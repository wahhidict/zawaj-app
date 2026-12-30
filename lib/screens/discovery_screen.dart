import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app.dart';
import '../widgets/ui.dart';
import 'chat_screen.dart';

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key, required this.myProfile});
  final Map<String, dynamic> myProfile;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  late String _genderFilter;
  int _minAge = 18;
  int _maxAge = 75;
  String _cityFilter = 'الكل';
  String _educationFilter = 'الكل';
  String _maritalFilter = 'الكل';
  List<Map<String, dynamic>> _candidates = [];
  Set<String> _favoriteIds = {};
  int _index = 0;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _genderFilter = widget.myProfile['gender'] == 'male' ? 'female' : 'male';
    _loadCandidates();
  }

  Future<void> _loadCandidates() async {
    setState(() { _loading = true; _error = null; });
    try {
      final userId = supabase.auth.currentUser!.id;
      final results = await Future.wait([
        supabase.from('skipped_users').select('skipped_user_id').eq('user_id', userId),
        supabase.from('chats').select('user1_id,user2_id').or('user1_id.eq.$userId,user2_id.eq.$userId'),
        supabase.from('likes').select('target_id').eq('actor_id', userId),
        supabase.from('blocks').select('blocker_id,blocked_id'),
        supabase.from('favorites').select('profile_id').eq('user_id', userId),
      ]);
      final skippedIds = (results[0] as List).map((row) => row['skipped_user_id'] as String).toSet();
      final likedIds = (results[2] as List).map((row) => row['target_id'] as String).toSet();
      final favoriteIds = (results[4] as List).map((row) => row['profile_id'] as String).toSet();
      final blockedIds = <String>{};
      for (final row in results[3] as List) {
        blockedIds.add(row['blocker_id'] as String);
        blockedIds.add(row['blocked_id'] as String);
      }
      final chatIds = <String>{};
      for (final row in results[1] as List) {
        final a = row['user1_id'] as String;
        final b = row['user2_id'] as String;
        chatIds.add(a == userId ? b : a);
      }

      final rows = await supabase
          .from('discovery_profiles')
          .select('id,name,age,gender,avatar_url,city,education,marital_status,photo_blurred,created_at')
          .match({
            'gender': _genderFilter,
            if (_cityFilter != 'الكل') 'city': _cityFilter,
            if (_educationFilter != 'الكل') 'education': _educationFilter,
            if (_maritalFilter != 'الكل') 'marital_status': _maritalFilter,
          })
          .gte('age', _minAge)
          .lte('age', _maxAge)
          .order('created_at', ascending: false)
          .limit(150);

      final visible = rows.where((row) {
        final id = row['id'] as String;
        return id != userId &&
            !skippedIds.contains(id) &&
            !likedIds.contains(id) &&
            !blockedIds.contains(id) &&
            !chatIds.contains(id);
      }).map((row) => Map<String, dynamic>.from(row)).toList();

      if (!mounted) return;
      setState(() { _candidates = visible; _favoriteIds = favoriteIds; _index = 0; _loading = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _loading = false; _error = _messageFor(error); });
    }
  }

  String _messageFor(Object error) {
    if (error is PostgrestException && error.code == 'PGRST106') {
      return 'تعذر الوصول إلى بيانات الاكتشاف. تحقق من إعدادات اتصال مودة.';
    }
    return 'تعذر تحميل الأشخاص الآن. تحقق من اتصال الإنترنت وحاول مجدداً.';
  }

  Future<void> _skip() async {
    if (_busy || _index >= _candidates.length) return;
    final candidate = _candidates[_index];
    setState(() => _busy = true);
    try {
      await supabase.from('skipped_users').insert({
        'user_id': supabase.auth.currentUser!.id,
        'skipped_user_id': candidate['id'],
      });
    } catch (error) {
      if (error is! PostgrestException || error.code != '23505') {
        _toast('تعذر حفظ هذا الاختيار.');
      }
    } finally {
      if (mounted) setState(() { _index++; _busy = false; });
    }
  }

  Future<void> _like() async {
    if (_busy || _index >= _candidates.length) return;
    final candidate = _candidates[_index];
    final candidateId = candidate['id'] as String;
    setState(() => _busy = true);
    try {
      final result = await supabase.rpc('like_profile', params: {
        'p_target_id': candidateId,
      });
      final match = (result as List).first as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _index++);
      if (match['matched'] == true && match['chat_id'] != null) {
        _toast('إنها مطابقة متبادلة! يمكنكما بدء الحديث الآن 💚');
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: match['chat_id'] as String,
            otherUser: candidate,
            onBlocked: _loadCandidates,
          ),
        ));
      } else {
        _toast('تم إرسال الإعجاب. ستبدأ المحادثة إذا بادلك الطرف الآخر الإعجاب.');
      }
    } on PostgrestException catch (error) {
      _toast(error.message.contains('unavailable')
          ? 'لا يمكن التفاعل مع هذا الملف.'
          : 'تعذر إرسال الإعجاب. حاول مرة أخرى.');
    } catch (_) {
      _toast('تعذر إرسال الإعجاب. تحقق من الاتصال وحاول مجدداً.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _toggleFavorite(Map<String, dynamic> candidate) async {
    final id = candidate['id'] as String;
    final wasSaved = _favoriteIds.contains(id);
    setState(() {
      if (wasSaved) { _favoriteIds.remove(id); } else { _favoriteIds.add(id); }
    });
    try {
      if (wasSaved) {
        await supabase.from('favorites').delete()
          .eq('user_id', supabase.auth.currentUser!.id).eq('profile_id', id);
      } else {
        await supabase.from('favorites').insert({
          'user_id': supabase.auth.currentUser!.id,
          'profile_id': id,
        });
      }
      _toast(wasSaved ? 'أُزيل من المفضلة.' : 'تم الحفظ في المفضلة.');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (wasSaved) { _favoriteIds.add(id); } else { _favoriteIds.remove(id); }
      });
      _toast('تعذر تحديث المفضلة. حاول مجدداً.');
    }
  }

  Future<void> _openProfileDetails(Map<String, dynamic> candidate) async {
    final uid = supabase.auth.currentUser!.id;
    try {
      await supabase.from('profile_visits').upsert({
        'visitor_id': uid,
        'visited_id': candidate['id'],
      }, onConflict: 'visitor_id,visited_id,visit_day', ignoreDuplicates: true);
    } catch (_) {
      // Profile details remain available if visit tracking is temporarily unavailable.
    }
    if (!mounted) return;
    final name = candidate['name'] as String? ?? 'مستخدم مودة';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 96, height: 96,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                border: Border.fromBorderSide(BorderSide(color: MawaddaPalette.gold, width: 2)),
              ),
              child: ClipOval(
                child: (candidate['avatar_url'] as String?)?.isNotEmpty == true
                    ? ImageFiltered(
                        imageFilter: ui.ImageFilter.blur(
                          sigmaX: candidate['photo_blurred'] == true ? 12 : 0,
                          sigmaY: candidate['photo_blurred'] == true ? 12 : 0,
                        ),
                        child: Image.network(candidate['avatar_url'] as String!, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: Color(0xFFEAF1EC),
                            child: Icon(Icons.person_rounded, size: 54, color: MawaddaPalette.emerald),
                          ),
                        ),
                      )
                    : const ColoredBox(
                        color: Color(0xFFEAF1EC),
                        child: Icon(Icons.person_rounded, size: 54, color: MawaddaPalette.emerald),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Text(name, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: MawaddaPalette.ink)),
            Text('${candidate['age'] ?? ''} سنة · ${candidate['city'] ?? 'غير محدد'}',
              style: const TextStyle(color: MawaddaPalette.muted, fontSize: 12)),
            const SizedBox(height: 18),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              _detailPill(Icons.school_outlined, candidate['education'] as String? ?? 'غير محدد'),
              _detailPill(Icons.favorite_border_rounded, candidate['marital_status'] as String? ?? 'غير محدد'),
            ]),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: () { Navigator.pop(sheetContext); _toggleFavorite(candidate); },
                icon: Icon(_favoriteIds.contains(candidate['id']) ? Icons.bookmark : Icons.bookmark_border),
                label: Text(_favoriteIds.contains(candidate['id']) ? 'محفوظ بالمفضلة' : 'إضافة للمفضلة'),
              )),
              const SizedBox(width: 10),
              Expanded(child: FilledButton.icon(
                onPressed: () { Navigator.pop(sheetContext); _like(); },
                icon: const Icon(Icons.favorite_rounded),
                label: const Text('إعجاب'),
              )),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _detailPill(IconData icon, String label) => Chip(
    avatar: Icon(icon, size: 16, color: MawaddaPalette.emerald),
    label: Text(label),
    backgroundColor: const Color(0xFFEAF1EC),
    side: BorderSide.none,
  );


  @override
  Widget build(BuildContext context) {
    final candidate = _index < _candidates.length ? _candidates[_index] : null;
    return SafeArea(
      child: Column(children: [
        BrandHeader(
          title: 'اكتشف',
          subtitle: 'تعارف هادئ بنية جادة',
          trailing: PopupMenuButton<String>(
            tooltip: 'تصفية حسب الجنس',
            icon: const Icon(Icons.tune_rounded, color: Color(0xFF0F5132), size: 26),
            onSelected: (value) { setState(() => _genderFilter = value); _loadCandidates(); },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'female', child: Text('عرض الإناث')),
              PopupMenuItem(value: 'male', child: Text('عرض الذكور')),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Row(children: [
            _filterChip('إناث', 'female'),
            const SizedBox(width: 8),
            _filterChip('ذكور', 'male'),
            const Spacer(),
            Text(_genderFilter == 'female' ? 'نساء' : 'رجال', style: const TextStyle(fontSize: 12, color: Color(0xFF7C8B82))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
          child: Align(
            alignment: Alignment.centerRight,
            child: ActionChip(
              avatar: const Icon(Icons.tune_rounded, size: 17),
              label: Text(_minAge == 18 && _maxAge == 75 ? 'العمر: جميع الأعمار' : 'العمر: $_minAge–$_maxAge'),
              onPressed: _openAgeFilter,
              backgroundColor: const Color(0xFFEAF1EC),
              side: const BorderSide(color: Color(0xFFDCE7DF)),
              labelStyle: const TextStyle(color: Color(0xFF0F5132), fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _filterDropdown(
                label: 'المدينة',
                value: _cityFilter,
                options: const ['الكل','دمشق','ريف دمشق','حلب','حمص','حماة','اللاذقية','طرطوس','إدلب','درعا','السويداء','دير الزور','الرقة','الحسكة','القنيطرة','خارج سوريا'],
                onChanged: (value) { setState(() => _cityFilter = value); _loadCandidates(); },
              ),
              _filterDropdown(
                label: 'التعليم',
                value: _educationFilter,
                options: const ['الكل','غير محدد','ثانوية','معهد','دبلوم','بكالوريوس','ماجستير','دكتوراه','أخرى'],
                onChanged: (value) { setState(() => _educationFilter = value); _loadCandidates(); },
              ),
              _filterDropdown(
                label: 'الحالة',
                value: _maritalFilter,
                options: const ['الكل','غير محدد','أعزب','متزوج','مطلق','أرمل'],
                onChanged: (value) { setState(() => _maritalFilter = value); _loadCandidates(); },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? EmptyState(icon: Icons.cloud_off_rounded, title: 'تعذر عرض البطاقات', subtitle: _error!, action: OutlinedButton.icon(onPressed: _loadCandidates, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')))
                  : candidate == null
                      ? EmptyState(
                          icon: Icons.favorite_border_rounded,
                          title: 'وصلت إلى نهاية القائمة',
                          subtitle: 'لا توجد ملفات جديدة ضمن هذا الاختيار حالياً. عد لاحقاً لاكتشاف أشخاص جدد.',
                          action: OutlinedButton.icon(onPressed: _loadCandidates, icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة')),
                        )
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
                          child: Column(children: [
                            Expanded(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 320),
                                transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: SlideTransition(position: Tween<Offset>(begin: const Offset(.07, 0), end: Offset.zero).animate(animation), child: child)),
                                child: _CandidateCard(
                                  key: ValueKey(candidate['id']),
                                  candidate: candidate,
                                  onDetails: () => _openProfileDetails(candidate),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              _actionButton(icon: Icons.close_rounded, color: const Color(0xFFBE6A6A), background: const Color(0xFFF9EDED), onTap: _skip, tooltip: 'تخطي'),
                              const SizedBox(width: 14),
                              _actionButton(icon: _favoriteIds.contains(candidate['id']) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: const Color(0xFFB18A43), background: const Color(0xFFF8F3E8), onTap: () => _toggleFavorite(candidate), tooltip: 'المفضلة'),
                              const SizedBox(width: 14),
                              _actionButton(icon: Icons.check_rounded, color: Colors.white, background: const Color(0xFF0F5132), onTap: _like, tooltip: 'إعجاب', large: true),
                            ]),
                            const SizedBox(height: 5),
                          ]),
                        ),
        ),
      ]),
    );
  }

  Future<void> _openAgeFilter() async {
    var draft = RangeValues(_minAge.toDouble(), _maxAge.toDouble());
    final selected = await showModalBottomSheet<RangeValues>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 26),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('تحديد الفئة العمرية', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF182A20))),
              const SizedBox(height: 6),
              const Text('اعرض الملفات ضمن العمر الذي يناسبك.', style: TextStyle(color: Color(0xFF7C8B82), fontSize: 12)),
              const SizedBox(height: 18),
              Center(child: Text('${draft.start.round()} – ${draft.end.round()} سنة', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F5132)))),
              RangeSlider(
                values: draft,
                min: 18,
                max: 75,
                divisions: 57,
                labels: RangeLabels('${draft.start.round()}', '${draft.end.round()}'),
                activeColor: const Color(0xFF0F5132),
                onChanged: (value) => setSheetState(() => draft = value),
              ),
              Row(children: [
                TextButton(onPressed: () => setSheetState(() => draft = const RangeValues(18, 75)), child: const Text('إعادة ضبط')),
                const Spacer(),
                FilledButton(onPressed: () => Navigator.pop(sheetContext, draft), child: const Text('تطبيق')),
              ]),
            ]),
          ),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _minAge = selected.start.round();
      _maxAge = selected.end.round();
    });
    _loadCandidates();
  }

  Widget _filterChip(String title, String value) {
    final selected = _genderFilter == value;
    return ChoiceChip(
      label: Text(title),
      selected: selected,
      onSelected: (_) { if (_genderFilter != value) { setState(() => _genderFilter = value); _loadCandidates(); } },
      selectedColor: const Color(0xFFE6F0E9),
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? const Color(0xFF0F5132) : const Color(0xFFE1E9E3)),
      labelStyle: TextStyle(color: selected ? const Color(0xFF0F5132) : const Color(0xFF68786E), fontWeight: FontWeight.w700),
    );
  }

  Widget _filterDropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE1E9E3)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          borderRadius: BorderRadius.circular(14),
          style: const TextStyle(fontSize: 12, color: Color(0xFF33483B), fontWeight: FontWeight.w700),
          items: options.map((option) => DropdownMenuItem(
            value: option,
            child: Text(option == 'الكل' ? '$label: الكل' : option, overflow: TextOverflow.ellipsis),
          )).toList(),
          onChanged: (next) { if (next != null) onChanged(next); },
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required Color color,
    required Color background,
    required VoidCallback onTap,
    required String tooltip,
    bool large = false,
  }) {
    final size = large ? 70.0 : 60.0;
    final primary = large;
    return Tooltip(
      message: tooltip,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: primary
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF1B6A4D), Color(0xFF0B3D2E)],
                )
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [background, const Color(0xFFFFFFFF)],
                ),
          border: Border.all(
            color: primary ? const Color(0xFFD8BC78) : const Color(0xFFE9E2D4),
            width: primary ? 1.6 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: (primary ? const Color(0xFF0B3D2E) : background)
                  .withValues(alpha: primary ? .24 : .13),
              blurRadius: primary ? 20 : 12,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _busy ? null : onTap,
            child: Center(
              child: Icon(
                icon,
                size: primary ? 32 : 27,
                color: primary ? const Color(0xFFFFFDF7) : color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CandidateCard extends StatefulWidget {
  const _CandidateCard({super.key, required this.candidate, required this.onDetails});
  final Map<String, dynamic> candidate;
  final VoidCallback onDetails;

  @override
  State<_CandidateCard> createState() => _CandidateCardState();
}

class _CandidateCardState extends State<_CandidateCard> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final candidate = widget.candidate;
    final photo = candidate['avatar_url'] as String?;
    final shouldBlur = candidate['photo_blurred'] == true && !_revealed;
    final city = candidate['city'] as String? ?? 'غير محدد';
    final education = candidate['education'] as String? ?? 'غير محدد';
    final marital = candidate['marital_status'] as String? ?? 'غير محدد';
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [BoxShadow(color: const Color(0xFF193A28).withValues(alpha: .10), blurRadius: 28, offset: const Offset(0, 12))],
      ),
      child: Column(children: [
        Expanded(
          child: GestureDetector(
            onTap: candidate['photo_blurred'] == true ? () => setState(() => _revealed = !_revealed) : null,
            child: Stack(fit: StackFit.expand, children: [
              if (photo != null && photo.isNotEmpty)
                ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: shouldBlur ? 13 : 0, sigmaY: shouldBlur ? 13 : 0),
                  child: Image.network(photo, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _photoPlaceholder()),
                )
              else
                _photoPlaceholder(),
              Positioned(
                top: 14, right: 14,
                child: Material(
                  color: Colors.black.withValues(alpha: .42),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'عرض تفاصيل الملف',
                    onPressed: widget.onDetails,
                    icon: const Icon(Icons.info_outline_rounded, color: Colors.white, size: 21),
                  ),
                ),
              ),
              if (shouldBlur && photo != null && photo.isNotEmpty)
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: .48), borderRadius: BorderRadius.circular(22)),
                    child: const Row(children: [
                      Icon(Icons.visibility_rounded, color: Colors.white, size: 15),
                      SizedBox(width: 6),
                      Text('اضغط لعرض الصورة', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xAA061C11)], stops: [0.42, 1]))),
              Positioned(
                right: 22, left: 22, bottom: 20,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: const Color(0xFFD4AF37).withValues(alpha: .95), borderRadius: BorderRadius.circular(20)),
                    child: const Text('نية جادة', style: TextStyle(color: Color(0xFF26321D), fontWeight: FontWeight.w800, fontSize: 11)),
                  ),
                  const SizedBox(height: 9),
                  Text('${candidate['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 27, color: Colors.white, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black45, blurRadius: 12)])),
                  const SizedBox(height: 4),
                  Text('${candidate['age']} سنة  •  $city', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: Colors.white, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 7,
            runSpacing: 7,
            children: [
              _detailChip(Icons.school_outlined, education),
              _detailChip(Icons.favorite_border_rounded, marital),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _detailChip(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(color: const Color(0xFFEAF1EC), borderRadius: BorderRadius.circular(18)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 14, color: const Color(0xFF0F5132)),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF52645A), fontWeight: FontWeight.w700)),
    ]),
  );

  Widget _photoPlaceholder() => Container(
    color: const Color(0xFFEAF0EC),
    child: const Center(child: Icon(Icons.person_rounded, size: 110, color: Color(0xFFB7C7BC))),
  );
}
