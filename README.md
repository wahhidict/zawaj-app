# مَوَدَّة — تطبيق التعارف الجاد والزواج

تطبيق Android مبني بـ Flutter، عربي بالكامل وبدعم RTL، وقاعدة بيانات مستقلة على Supabase.

## البنية الحالية

- مستودع المصدر: `wahhidict/zawaj-app`، الفرع `main`.
- Supabase project: `ysyfbbzktxzbhhfmfker` (Mawadda فقط).
- API: `https://ysyfbbzktxzbhhfmfker.supabase.co`.
- Database schema: `public`.
- Storage bucket: `avatars`.
- يستخدم التطبيق Publishable key فقط؛ يمنع وضع service-role أو أي secret في APK.

**هذا المشروع مستقل عن WASEL. لا تطبق أي Migration من هذا المستودع على مشروع WASEL.**

## الوظائف الموجودة في المصدر

- تسجيل بالبريد وكلمة المرور، وتسجيل دخول واستعادة كلمة المرور.
- إعداد ملف أساسي: الاسم، تاريخ الميلاد (18+)، الجنس، وصورة اختيارية.
- اكتشاف الملفات الشخصية.
- إعجاب متبادل: لا تُنشأ محادثة إلا بعد إعجاب الطرفين.
- قائمة المحادثات ورسائل نصية مع Realtime ومؤشرات القراءة.
- حظر وإبلاغ من شاشة المحادثة.
- سياسات RLS، وصلاحيات أقل امتيازاً، ودالة آمنة لحفظ ملف المستخدم دون كشف تاريخ الميلاد.
- صور الملفات الشخصية في Storage bucket مخصص.

## قاعدة البيانات

تُطبّق ملفات `supabase/migrations` بالترتيب الزمني على مشروع Mawadda فقط:
1. `20261230010000_zawaj_chat_mvp.sql`
2. `20261230020000_save_profile_via_scoped_rpc.sql`
3. `20261230030000_matching_likes_blocks_reports.sql`
4. `20261230040000_index_report_foreign_keys.sql`
5. `20261230050000_move_definer_helpers_private.sql`
6. `20261230060000_revoke_direct_profile_writes.sql`

الجداول: `profiles`, `skipped_users`, `chats`, `messages`, `likes`, `blocks`, `reports`.

## بناء APK

كل Push إلى `main` يشغّل GitHub Actions:
- Flutter analyze
- Flutter tests
- Release APK
- أرشيف المصدر

افتح تبويب Actions في GitHub، واختر أحدث تشغيل ناجح، ثم نزّل Artifact باسم `mawadda-release`. لا تعتبر APK صالحاً للتوزيع إلا بعد نجاح جميع خطوات البناء وظهور Artifact.

## تشغيل محلياً

```bash
bash tool/initialize.sh
flutter run --dart-define=SUPABASE_URL=https://ysyfbbzktxzbhhfmfker.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

## حدود الاختبار

نجاح التحليل والبناء لا يثبت وحده نجاح تجربة الهاتف. قبل الإطلاق العام يجب اجتياز اختبار قبول بحسابين مستقلين: التسجيل، حفظ الملف، ظهور الملف في الاكتشاف، إعجاب متبادل، فتح المحادثة للطرفين، تبادل الرسائل فورياً، بقاء السجل بعد إعادة الدخول، ومنع الطرف الثالث من قراءة المحادثة. كما يجب اختبار الحظر والإبلاغ عملياً.

التحقق الحالي من العمر يعتمد على تاريخ ميلاد يدخله المستخدم ولا يعد توثيق هوية رسمياً. يجب مراجعة البلاغات من لوحة إدارة قبل الإطلاق العام؛ لا توجد في هذه النسخة لوحة مشرفين مكتملة أو خدمة مراجعة بشرية آلية.
