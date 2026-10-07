import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api_exception.dart';
import '../../models/chat.dart';
import '../../models/profile.dart';
import '../profile/profile_repository.dart';
import 'chat_repository.dart';

final chatRoomsProvider = FutureProvider.autoDispose<List<ChatRoom>>((ref) {
  return ref.watch(chatRepositoryProvider).listRooms();
});

final _otherProfileProvider = FutureProvider.autoDispose
    .family<ProfilePublic, String>((ref, userId) {
      return ref.watch(profileRepositoryProvider).getPublicProfile(userId);
    });

/// Formats a chat's last-activity time the way most chat apps do: just the
/// time for today, "Yesterday" for the day before, and a short date for
/// anything older.
String formatChatTimestamp(DateTime dateTime) {
  final local = dateTime.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(local.year, local.month, local.day);
  final dayDiff = today.difference(that).inDays;

  if (dayDiff == 0) return DateFormat.Hm().format(local);
  if (dayDiff == 1) return 'Yesterday';
  if (local.year == now.year) return DateFormat.MMMd().format(local);
  return DateFormat.yMMMd().format(local);
}

class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  // Rooms the user just swiped away. Removed from the list immediately (in
  // the same frame as the swipe) so the Dismissible's own widget never
  // lingers in the tree past its dismiss animation while we wait on the
  // network — that mismatch is what was throwing the transient red error
  // screen.
  final Set<String> _hiddenRoomIds = {};

  @override
  Widget build(BuildContext context) {
    final roomsAsync = ref.watch(chatRoomsProvider);
    final currentUserId = ref.watch(myProfileProvider).valueOrNull?.id;

    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(chatRoomsProvider);
          await ref.read(chatRoomsProvider.future);
        },
        child: roomsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text(error.toString())),
          data: (allRooms) {
            final rooms = allRooms
                .where((r) => !_hiddenRoomIds.contains(r.id))
                .toList();
            if (rooms.isEmpty) {
              return LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: constraints.maxHeight,
                    child: const Center(child: Text('No conversations yet')),
                  ),
                ),
              );
            }
            return ListView.separated(
              itemCount: rooms.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final room = rooms[index];
                final isBuyer = room.buyerId == currentUserId;
                final otherId = currentUserId == null
                    ? null
                    : room.otherParticipantId(currentUserId);
                final last = room.lastMessage;
                return Dismissible(
                  key: ValueKey(room.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: Theme.of(context).colorScheme.error,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: const Icon(
                      Icons.delete_outline,
                      color: Colors.white,
                    ),
                  ),
                  confirmDismiss: (_) => _confirmDelete(context),
                  onDismissed: (_) => _deleteRoom(context, ref, room.id),
                  child: ListTile(
                    leading: otherId == null
                        ? const CircleAvatar(child: Icon(Icons.person_outline))
                        : Consumer(
                            builder: (context, ref, _) {
                              final other = ref
                                  .watch(_otherProfileProvider(otherId))
                                  .valueOrNull;
                              return CircleAvatar(
                                backgroundImage: other?.avatarUrl != null
                                    ? NetworkImage(other!.avatarUrl!)
                                    : null,
                                child: other?.avatarUrl == null
                                    ? Text(
                                        other != null &&
                                                other.fullName.isNotEmpty
                                            ? other.fullName[0].toUpperCase()
                                            : '?',
                                      )
                                    : null,
                              );
                            },
                          ),
                    title: otherId == null
                        ? const Text('...')
                        : Consumer(
                            builder: (context, ref, _) {
                              final other = ref
                                  .watch(_otherProfileProvider(otherId))
                                  .valueOrNull;
                              return Text(
                                other?.fullName ?? '...',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              );
                            },
                          ),
                    subtitle: Text(
                      last != null
                          ? last.text
                          : (isBuyer ? 'You started this chat' : 'New inquiry'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: SizedBox(
                      width: 52,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (last != null)
                            Text(
                              formatChatTimestamp(last.createdAt),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          if (room.unreadCount > 0) ...[
                            const SizedBox(height: 4),
                            _UnreadBadge(count: room.unreadCount),
                          ],
                        ],
                      ),
                    ),
                    onTap: () async {
                      await context.push('/chats/${room.id}', extra: room);
                      ref.invalidate(chatRoomsProvider);
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete chat?'),
        content: const Text(
          'This removes the conversation from your list only — the other '
          'person will still see it in theirs.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _deleteRoom(
    BuildContext context,
    WidgetRef ref,
    String roomId,
  ) async {
    setState(() => _hiddenRoomIds.add(roomId));
    try {
      await ref.read(chatRepositoryProvider).deleteRoom(roomId);
    } on ApiException catch (e) {
      if (mounted) setState(() => _hiddenRoomIds.remove(roomId));
      ref.invalidate(chatRoomsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: count > 99 ? 30 : 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onPrimary,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
