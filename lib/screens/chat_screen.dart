import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app.dart';
import '../widgets/ui.dart';
import '../services/chat_sound_service.dart';
import '../utils/chat_helpers.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chatId, required this.otherUser, this.onBlocked});
  final String chatId;
  final Map<String, dynamic> otherUser;
  final VoidCallback? onBlocked;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;
  bool _markingRead = false;
  bool _isNearBottom = true;
  bool _hasInitialScroll = false;
  bool _showJumpToLatest = false;
  String? _lastRenderedMessageId;
  final Set<String> _knownMessageIds = {};
  bool _hasProcessedInitialMessageSnapshot = false;
  late final Stream<List<Map<String, dynamic>>> _messagesStream;
  late final Stream<List<Map<String, dynamic>>> _blocksStream;

  static const _emojis = [
    '😀','😃','😄','😁','🥰','😍','😘','😊',
    '😉','🤗','🤔','😂','🤣','🥹','😇','🙂',
    '❤️','🧡','💛','💚','💙','💜','🌹','🌷',
    '✨','🌸','🌿','🙏','👍','👏','🎉','☕',
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScrollPosition);
    _messagesStream = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('chat_id', widget.chatId)
        .order('created_at', ascending: true);
    _blocksStream = supabase
        .from('blocks')
        .stream(primaryKey: ['blocker_id', 'blocked_id']);
  }

  void _handleScrollPosition() {
    if (!_scrollController.hasClients) return;
    final nearBottom = _scrollController.position.extentAfter < 140;
    if (nearBottom != _isNearBottom) {
      _isNearBottom = nearBottom;
      if (nearBottom && _showJumpToLatest && mounted) {
        setState(() => _showJumpToLatest = false);
      }
    }
  }

  void _followLatestMessage({required bool force}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      if (!force && !_isNearBottom) {
        if (!_showJumpToLatest) setState(() => _showJumpToLatest = true);
        return;
      }
      _isNearBottom = true;
      if (_showJumpToLatest) setState(() => _showJumpToLatest = false);
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _jumpToLatest() => _followLatestMessage(force: true);

  void _handleMessageSnapshot(List<Map<String, dynamic>> messages) {
    final uid = supabase.auth.currentUser!.id;
    if (!_hasProcessedInitialMessageSnapshot) {
      _knownMessageIds.addAll(
        messages.map((message) => message['id'] as String),
      );
      _hasProcessedInitialMessageSnapshot = true;
      return;
    }

    var hasNewIncomingMessage = false;
    for (final message in messages) {
      final id = message['id'] as String;
      if (_knownMessageIds.add(id) && message['sender_id'] != uid) {
        hasNewIncomingMessage = true;
      }
    }

    if (hasNewIncomingMessage) {
      unawaited(ChatSoundService.instance.playReceive());
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScrollPosition);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _insertEmoji(String emoji) {
    final value = _controller.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : value.text.length;
    final next = value.text.replaceRange(start, end, emoji);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    Navigator.pop(context);
  }

  Future<void> _openEmojiPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: 270,
          child: GridView.builder(
            padding: const EdgeInsets.all(14),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 8,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: _emojis.length,
            itemBuilder: (context, index) => InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _insertEmoji(_emojis[index]),
              child: Center(
                child: Text(_emojis[index], style: const TextStyle(fontSize: 27)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _send() async {
    final content = _controller.text.trim();
    if (content.isEmpty || _sending) return;
    final previousValue = _controller.value;
    setState(() => _sending = true);
    _controller.clear();
    try {
      await supabase.from('messages').insert({
        'chat_id': widget.chatId,
        'sender_id': supabase.auth.currentUser!.id,
        'content': content,
      });
      unawaited(ChatSoundService.instance.playSend());
    } on PostgrestException catch (error) {
      if (_controller.text.isEmpty) _controller.value = previousValue;
      _message(error.code == '42501'
          ? 'لم تعد هذه المحادثة متاحة. ربما تم حظر أحد الحسابين.'
          : 'تعذر إرسال الرسالة. تحقق من الاتصال وحاول مجدداً.');
    } catch (_) {
      if (_controller.text.isEmpty) _controller.value = previousValue;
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
      // The next stream update retries the read receipt.
    } finally {
      _markingRead = false;
    }
  }

  Future<void> _handleSafetyAction(String action) async {
    final uid = supabase.auth.currentUser!.id;
    final otherId = widget.otherUser['id'] as String;
    if (action == 'block') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('حظر الحساب؟'),
          content: const Text('سيتوقف التواصل بينكما، ويمكنك إلغاء الحظر لاحقاً من صفحة حسابك.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حظر')),
          ],
        ),
      );
      if (confirm != true) return;
      try {
        await supabase.from('blocks').insert({'blocker_id': uid, 'blocked_id': otherId});
        if (!mounted) return;
        widget.onBlocked?.call();
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حظر الحساب. يمكنك إدارة الحظر من صفحة حسابك.')));
      } catch (_) {
        _message('تعذر حظر الحساب. حاول مجدداً.');
      }
      return;
    }

    final category = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('ما سبب الإبلاغ؟'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'fake_profile'), child: const Text('حساب وهمي أو انتحال')),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'harassment'), child: const Text('إساءة أو مضايقة')),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'scam'), child: const Text('احتيال أو طلب أموال')),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'inappropriate_content'), child: const Text('محتوى غير لائق')),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'underage'), child: const Text('اشتباه بأن العمر دون 18')),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'other'), child: const Text('سبب آخر')),
        ],
      ),
    );
    if (category == null) return;
    try {
      await supabase.from('reports').insert({
        'reporter_id': uid,
        'reported_id': otherId,
        'category': category,
      });
      if (mounted) _message('تم استلام بلاغك. شكراً لمساعدتنا في حماية المجتمع.');
    } catch (_) {
      _message('تعذر إرسال البلاغ. حاول مجدداً.');
    }
  }

  Future<void> _unblock(String blockerId, String blockedId) async {
    try {
      await supabase.from('blocks')
          .delete()
          .eq('blocker_id', blockerId)
          .eq('blocked_id', blockedId);
      if (mounted) _message('تم إلغاء الحظر. يمكنكما التواصل مجدداً.');
    } catch (_) {
      _message('تعذر إلغاء الحظر. افتح صفحة الحسابات المحظورة وحاول مجدداً.');
    }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    final person = widget.otherUser;
    final uid = supabase.auth.currentUser!.id;
    final otherId = person['id'] as String;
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
        actions: [
          PopupMenuButton<String>(
            tooltip: 'خيارات الأمان',
            onSelected: _handleSafetyAction,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'report', child: ListTile(leading: Icon(Icons.flag_outlined), title: Text('الإبلاغ عن الحساب'), dense: true)),
              PopupMenuItem(value: 'block', child: ListTile(leading: Icon(Icons.block_rounded), title: Text('حظر هذا الحساب'), dense: true)),
            ],
          ),
        ],
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _blocksStream,
        builder: (context, blockSnapshot) {
          final blocks = blockSnapshot.data ?? [];
          Map<String, dynamic>? block;
          for (final row in blocks) {
            if ((row['blocker_id'] == uid && row['blocked_id'] == otherId) ||
                (row['blocker_id'] == otherId && row['blocked_id'] == uid)) {
              block = row;
              break;
            }
          }
          if (block != null) {
            final iBlocked = block['blocker_id'] == uid;
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.lock_outline_rounded, size: 52, color: Color(0xFF9B5353)),
                  const SizedBox(height: 16),
                  const Text('هذه المحادثة متوقفة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                    iBlocked
                        ? 'لقد حظرت هذا الحساب. يمكنك إلغاء الحظر متى شئت.'
                        : 'لا يمكن إرسال الرسائل بينكما حالياً لأن أحد الحسابين حظر الآخر.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF78857D), height: 1.6),
                  ),
                  if (iBlocked) ...[
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () => _unblock(uid, otherId),
                      icon: const Icon(Icons.lock_open_rounded),
                      label: const Text('إلغاء الحظر'),
                    ),
                  ],
                ]),
              ),
            );
          }
          return Column(children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFFEAF1EC),
              child: const Text('اجعل الحوار محترماً وواضحاً، ولا تشارك بياناتك الحساسة.', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Color(0xFF496454))),
            ),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _messagesStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  if (snapshot.hasError) return const Center(child: Text('تعذر تحميل الرسائل. تحقق من الاتصال.'));
                  final messages = deduplicateMessages(
                    snapshot.data ?? <Map<String, dynamic>>[],
                  );
                  _handleMessageSnapshot(messages);
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _markUnreadAsRead(messages),
                  );
                  if (messages.isEmpty) return const Center(child: Text('ابدأ المحادثة بكلمة طيبة 🌿', style: TextStyle(color: Color(0xFF829087))));
                  final latestId = messages.last['id'] as String;
                  if (_lastRenderedMessageId != latestId) {
                    final shouldFollow = !_hasInitialScroll || _isNearBottom;
                    _lastRenderedMessageId = latestId;
                    _hasInitialScroll = true;
                    _followLatestMessage(force: shouldFollow);
                  }
                  return Stack(
                    children: [
                      ListView.builder(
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
                  ),
                      if (_showJumpToLatest)
                        Positioned(
                          bottom: 14,
                          left: 14,
                          child: Material(
                            color: Colors.white,
                            elevation: 5,
                            shadowColor: const Color(0xFF0B3D2E).withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(24),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              onTap: _jumpToLatest,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(Icons.keyboard_double_arrow_down_rounded, size: 18, color: Color(0xFF0B3D2E)),
                                  SizedBox(width: 6),
                                  Text('رسائل جديدة', style: TextStyle(
                                    color: Color(0xFF0B3D2E), fontSize: 11, fontWeight: FontWeight.w800,
                                  )),
                                ]),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
                color: Colors.white,
                child: Row(children: [
                  IconButton(
                    tooltip: 'إضافة إيموجي',
                    onPressed: _openEmojiPicker,
                    icon: const Icon(Icons.emoji_emotions_outlined, color: Color(0xFF0F5132), size: 25),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: 'اكتب رسالة...',
                        filled: true,
                        fillColor: const Color(0xFFF3F6F4),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 11),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: const Color(0xFF0F5132),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _sending ? null : _send,
                      child: SizedBox(
                        width: 46,
                        height: 46,
                        child: Center(
                          child: _sending
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.send_rounded, color: Colors.white, size: 21),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }

  String _clock(DateTime? date) {
    if (date == null) return '';
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    return '$hour:${date.minute.toString().padLeft(2, '0')} ${date.hour >= 12 ? 'م' : 'ص'}';
  }
}
