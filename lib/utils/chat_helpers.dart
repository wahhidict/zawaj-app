/// Small pure helpers for chat lists and realtime snapshots.
List<Map<String, dynamic>> deduplicateMessages(
  List<Map<String, dynamic>> messages,
) {
  final byId = <String, Map<String, dynamic>>{};
  for (final message in messages) {
    final id = message['id'];
    if (id is String && id.isNotEmpty) {
      byId[id] = message;
    }
  }

  final result = byId.values.toList();
  result.sort((a, b) {
    final aTime = DateTime.tryParse(a['created_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final bTime = DateTime.tryParse(b['created_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return aTime.compareTo(bTime);
  });
  return result;
}

Map<String, int> unreadMessageCountsByChat(
  List<Map<String, dynamic>> messages,
  String currentUserId,
) {
  final counts = <String, int>{};
  for (final message in messages) {
    final chatId = message['chat_id'];
    if (message['sender_id'] == currentUserId ||
        message['is_read'] == true ||
        chatId is! String) {
      continue;
    }
    counts.update(chatId, (count) => count + 1, ifAbsent: () => 1);
  }
  return counts;
}

int unreadMessageCount(
  List<Map<String, dynamic>> messages,
  String currentUserId,
) {
  return unreadMessageCountsByChat(messages, currentUserId)
      .values
      .fold(0, (total, count) => total + count);
}

int pendingIncomingLikeCount({
  required List<Map<String, dynamic>> incomingLikes,
  required List<Map<String, dynamic>> chats,
  required String userId,
}) {
  final matchedUserIds = <String>{};
  for (final chat in chats) {
    final first = chat['user1_id'];
    final second = chat['user2_id'];
    if (first == userId && second is String) {
      matchedUserIds.add(second);
    } else if (second == userId && first is String) {
      matchedUserIds.add(first);
    }
  }

  final uniquePendingActors = <String>{};
  for (final like in incomingLikes) {
    final actorId = like['actor_id'];
    if (actorId is String &&
        actorId != userId &&
        !matchedUserIds.contains(actorId)) {
      uniquePendingActors.add(actorId);
    }
  }
  return uniquePendingActors.length;
}
