import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isSignUp = false;
  bool _busy = false;
  bool _hidePassword = true;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _notice = null; });
    try {
      if (_isSignUp) {
        final response = await supabase.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
        );
        if (response.session == null && mounted) {
          setState(() => _notice = 'تم إنشاء الحساب. تحقق من بريدك الإلكتروني لتأكيده، ثم سجّل الدخول.');
        }
      } else {
        await supabase.auth.signInWithPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on AuthException catch (error) {
      _showError(_authMessage(error));
    } catch (_) {
      _showError('تعذر إكمال العملية. تحقق من اتصال الإنترنت وإعدادات Supabase.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      _showError('أدخل بريدك الإلكتروني أولاً لاستعادة كلمة المرور.');
      return;
    }
    setState(() { _busy = true; _notice = null; });
    try {
      await supabase.auth.resetPasswordForEmail(email);
      if (mounted) setState(() => _notice = 'إذا كان البريد مسجلاً، فسيصلك رابط استعادة كلمة المرور. افحص الوارد والرسائل غير المرغوب فيها.');
    } on AuthException catch (error) {
      _showError(_authMessage(error));
    } catch (_) {
      _showError('تعذر إرسال رابط الاستعادة. حاول لاحقاً.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _authMessage(AuthException error) {
    final message = error.message.toLowerCase();
    if (message.contains('invalid login credentials')) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
    if (message.contains('user already registered')) return 'هذا البريد مسجّل مسبقاً. جرّب تسجيل الدخول.';
    if (message.contains('password')) return 'كلمة المرور غير مقبولة. استخدم 8 أحرف على الأقل.';
    if (message.contains('email')) return 'تحقق من صحة البريد الإلكتروني.';
    return error.message;
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 22, 26, 26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 20),
                Center(
                  child: Container(
                    width: 112, height: 112,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [BoxShadow(color: const Color(0xFF0F5132).withValues(alpha: .18), blurRadius: 28, offset: const Offset(0, 12))],
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF176443), Color(0xFF0F5132)],
                        ),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: const Center(
                        child: Icon(Icons.favorite_rounded, size: 58, color: Color(0xFFD4AF37)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('مَوَدَّة', textAlign: TextAlign.center, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Color(0xFF0F5132), letterSpacing: 1)),
                const SizedBox(height: 5),
                const Text('خطوة هادئة نحو ارتباط جاد', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF7C8B82), fontSize: 14)),
                const SizedBox(height: 34),
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(color: const Color(0xFFEAF0EC), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    _modeButton('تسجيل الدخول', !_isSignUp, () => setState(() { _isSignUp = false; _notice = null; })),
                    _modeButton('حساب جديد', _isSignUp, () => setState(() { _isSignUp = true; _notice = null; })),
                  ]),
                ),
                const SizedBox(height: 22),
                Form(
                  key: _formKey,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('البريد الإلكتروني', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(hintText: 'name@example.com', prefixIcon: Icon(Icons.alternate_email_rounded)),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.isEmpty || !text.contains('@') || !text.contains('.')) return 'أدخل بريداً إلكترونياً صحيحاً';
                        return null;
                      },
                    ),
                    const SizedBox(height: 17),
                    const Text('كلمة المرور', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePassword,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        hintText: '••••••••',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _hidePassword = !_hidePassword),
                          icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                      validator: (value) => (value ?? '').length < 8 ? 'كلمة المرور يجب ألا تقل عن 8 أحرف' : null,
                    ),
                    if (!_isSignUp)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: _busy ? null : _resetPassword,
                          child: const Text('نسيت كلمة المرور؟', style: TextStyle(color: Color(0xFF0F5132), fontWeight: FontWeight.w700)),
                        ),
                      ),
                    if (_notice != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: const Color(0xFFEAF4EC), borderRadius: BorderRadius.circular(14)),
                        child: Text(_notice!, style: const TextStyle(color: Color(0xFF0F5132), height: 1.5)),
                      ),
                    ],
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isSignUp ? 'إنشاء حساب والبدء' : 'دخول إلى حسابي'),
                    ),
                  ]),
                ),
                const SizedBox(height: 22),
                const Text('نحافظ على خصوصيتك، ولا نعرض تاريخ ميلادك للآخرين.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Color(0xFF8A9890))),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _modeButton(String title, bool selected, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: selected ? [const BoxShadow(color: Color(0x12000000), blurRadius: 9, offset: Offset(0, 2))] : null,
            ),
            child: Text(title, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? const Color(0xFF0F5132) : const Color(0xFF7E8C83))),
          ),
        ),
      );
}
