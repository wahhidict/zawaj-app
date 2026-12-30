import 'package:flutter_test/flutter_test.dart';
import 'package:zawaj_chat_app/utils/chat_helpers.dart';

void main() {
  group('deduplicateMessages', () {
    test('removes repeated realtime rows and sorts chronologically', () {
      final result = deduplicateMessages([
        {
          'id': 'newer',
          'created_at': '2026-12-30T10:02:00Z',
          'content': 'second',
        },
        {
          'id': 'older',
          'created_at': '2026-12-30T10:01:00Z',
          'content': 'first',
        },
        {
          'id': 'newer',
          'created_at': '2026-12-30T10:02:00Z',
          'content': 'second',
        },
      ]);

      expect(result.map((row) => row['id']).toList(), ['older', 'newer']);
    });
  });

  group('unreadMessageCountsByChat', () {
    test('counts only unread messages sent by the other participant', () {
      final counts = unreadMessageCountsByChat([
        {'chat_id': 'chat-a', 'sender_id': 'other', 'is_read': false},
        {'chat_id': 'chat-a', 'sender_id': 'other', 'is_read': false},
        {'chat_id': 'chat-a', 'sender_id': 'me', 'is_read': false},
        {'chat_id': 'chat-b', 'sender_id': 'other', 'is_read': true},
        {'chat_id': 'chat-b', 'sender_id': 'other', 'is_read': false},
      ], 'me');

      expect(counts, {'chat-a': 2, 'chat-b': 1});
      expect(unreadMessageCount([
        {'chat_id': 'chat-a', 'sender_id': 'other', 'is_read': false},
        {'chat_id': 'chat-b', 'sender_id': 'other', 'is_read': false},
      ], 'me'), 2);
    });
  });

  group('pendingIncomingLikeCount', () {
    test('excludes likes that already became mutual matches', () {
      final count = pendingIncomingLikeCount(
        incomingLikes: [
          {'actor_id': 'already-matched'},
          {'actor_id': 'pending'},
          {'actor_id': 'pending'},
        ],
        chats: [
          {'user1_id': 'me', 'user2_id': 'already-matched'},
        ],
        userId: 'me',
      );

      expect(count, 1);
    });
  });
}
