import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app.dart';
import '../widgets/ui.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chatId, required this.otherUser});
  final String chatId;
  final Map<String, dynamic> otherUser;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;
  bool _markingRead = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final content = _controller.text.trim();
    if (content.isEmpty || _sending) return;
    setState(() => _sending = true);
    _controller.clear();
    try {
      await supabase.from('messages').insert({
        'chat_id': widget.chatId,
        'sender_id': supabase.auth.currentUser!.id,
        'content': content,
      });
      if (_scrollController.hasClients) {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        _scrollController.animateTo(_scrollController.position.maxScrollExtent + 100, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    } on PostgrestException catch (error) {
      _controller.text = content;
      _message(error.message);
    } catch (_) {
      _controller.text = content;
      _message('تعذر إرسال الرسالة. حاول مجدداً.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _markUnreadAsRead(List<Map<String, dynamic>> messages) async {
    if (_markingRead) return;
    final uid = supabase.auth.currentUser!.id;
    final hasUnread = messages.any((m) => m['sender_id'] != uid && m['is_read'] != true);
    if (!hasUnread) return;
    _markingRead = true;
    try {
      await supabase.from('messages').update({'is_read': true})
          .eq('chat_id', widget.chatId)
          .eq('is_read', false)
          .neq('sender_id', uid);
    } catch (_) {
      // A later Realtime event or screen rebuild will retry.
    } finally {
      _markingRead = false;
    }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    final person = widget.otherUser;
    final uid = supabase.auth.currentUser!.id;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          AvatarView(url: person['avatar_url'] as String?, name: person['name'] as String?, size: 40),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${person['name']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const Text('محادثة خاصة', style: TextStyle(fontSize: 10, color: Color(0xFF7C8B82))),
          ])),
        ]),
      ),
      body: Column(children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: const Color(0xFFEAF1EC),
          child: const Text('اجعل الحوار محترماً وواضحاً، ولا تشارك بياناتك الحساسة.', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Color(0xFF496454))),
        ),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: supabase.from('messages').stream(primaryKey: ['id']).eq('chat_id', widget.chatId).order('created_at', ascending: true),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return const Center(child: Text('تعذر تحميل الرسائل.'));
              final messages = snapshot.data ?? [];
              WidgetsBinding.instance.addPostFrameCallback((_) => _markUnreadAsRead(messages));
              if (messages.isEmpty) return const Center(child: Text('ابدأ المحادثة بكلمة طيبة 🌿', style: TextStyle(color: Color(0xFF829087))));
              return ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final mine = message['sender_id'] == uid;
                  final created = DateTime.tryParse(message['created_at'] as String? ?? '')?.toLocal();
                  return Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
                      margin: const EdgeInsets.only(bottom: 9),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 7),
                      decoration: BoxDecoration(
                        color: mine ? const Color(0xFF0F5132) : Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18), topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(mine ? 18 : 5), bottomRight: Radius.circular(mine ? 5 : 18),
                        ),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .035), blurRadius: 8, offset: const Offset(0, 3))],
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(message['content'] as String, style: TextStyle(color: mine ? Colors.white : const Color(0xFF1E2C23), height: 1.5, fontSize: 14)),
                        const SizedBox(height: 4),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(_clock(created), style: TextStyle(color: mine ? Colors.white70 : const Color(0xFF9BA69F), fontSize: 9)),
                          if (mine) ...[
                            const SizedBox(width: 4),
                            Icon(message['is_read'] == true ? Icons.done_all_rounded : Icons.done_rounded, size: 13, color: message['is_read'] == true ? const Color(0xFFD8BC5B) : Colors.white70),
                          ],
                        ]),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
            color: Colors.white,
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(hintText: 'اكتب رسالة...', filled: true, fillColor: const Color(0xFFF3F6F4), contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 11), border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)),
                ),
              ),
              const SizedBox(width: 9),
              Material(
                color: const Color(0xFF0F5132),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _sending ? null : _send,
                  child: SizedBox(width: 48, height: 48, child: Center(child: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, color: Colors.white, size: 21))),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  String _clock(DateTime? date) {
    if (date == null) return '';
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    return '$hour:${date.minute.toString().padLeft(2, '0')} ${date.hour >= 12 ? 'م' : 'ص'}';
  }
}
