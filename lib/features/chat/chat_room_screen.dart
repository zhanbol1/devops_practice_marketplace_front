import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/chat.dart';
import '../profile/profile_repository.dart';
import 'chat_repository.dart';
import 'chat_list_screen.dart';
import 'chat_socket_service.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.roomId,
    this.room,
    this.attachListing = false,
  });

  final String roomId;
  final ChatRoom? room;

  /// Opening from a listing prepares its photo even in an existing thread.
  final bool attachListing;

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen>
    with WidgetsBindingObserver {
  final _messages = <Message>[];
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  late final ChatSocketService _socket;
  ChatRoom? _room;
  bool _loadingHistory = true;
  bool _attachmentDismissed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _room = widget.room;
    _socket = ref.read(chatSocketFactoryProvider)(widget.roomId);
    _init();
  }

  Future<void> _init() async {
    try {
      final repo = ref.read(chatRepositoryProvider);
      final results = await Future.wait([
        repo.listMessages(widget.roomId),
        _room != null ? Future.value(<ChatRoom>[]) : repo.listRooms(),
      ]);
      if (!mounted) return;
      final history = results[0] as List<Message>;
      if (_room == null) {
        final rooms = results[1] as List<ChatRoom>;
        _room = rooms.where((r) => r.id == widget.roomId).firstOrNull;
      }
      setState(() {
        _messages.addAll(history);
        _loadingHistory = false;
      });
      _scrollToBottom();
      ref.invalidate(chatRoomsProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loadingHistory = false;
      });
    }
    if (!mounted) return;
    await _socket.connect();
    _socket.messages.listen((message) {
      if (!mounted) return;
      setState(() => _messages.add(message));
      _scrollToBottom();
      unawaited(
        ref
            .read(chatRepositoryProvider)
            .markRoomRead(widget.roomId)
            .catchError((_) {}),
      );
      ref.invalidate(chatRoomsProvider);
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void didChangeMetrics() {
    _scrollToBottom();
  }

  void _send() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    final room = _room;
    final item = room?.item;
    final attachedImageUrl =
        !_attachmentDismissed &&
            item != null &&
            item.images.isNotEmpty &&
            (widget.attachListing || _messages.isEmpty)
        ? item.images.first
        : null;
    _socket.send(text, imageUrl: attachedImageUrl);
    _textController.clear();
    if (attachedImageUrl != null) {
      setState(() => _attachmentDismissed = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _socket.dispose();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ref.watch(myProfileProvider).valueOrNull?.id;
    final room = _room;
    // Listing navigation prepares a photo regardless of existing history.
    // Chat-list navigation retains the new-conversation behavior.
    final showAttachment =
        !_loadingHistory &&
        !_attachmentDismissed &&
        room != null &&
        (room.item?.images.isNotEmpty ?? false) &&
        (widget.attachListing || _messages.isEmpty);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        titleSpacing: 0,
        title: room == null
            ? const Text('Chat')
            : _ChatHeader(room: room, currentUserId: currentUserId),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loadingHistory
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _messages.isEmpty
                ? Center(child: Text(_error!))
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      final isMine = message.senderId == currentUserId;
                      return Align(
                        alignment: isMine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.75,
                          ),
                          decoration: BoxDecoration(
                            color: isMine
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (message.imageDeleted) ...[
                                _DeletedImage(isMine: isMine),
                                const SizedBox(height: 6),
                              ] else if (message.imageUrl != null) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.network(
                                    message.imageUrl!,
                                    width: 160,
                                    height: 160,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, error, stackTrace) =>
                                        _DeletedImage(isMine: isMine),
                                  ),
                                ),
                                const SizedBox(height: 6),
                              ],
                              Text(
                                message.text,
                                style: TextStyle(
                                  color: isMine
                                      ? Theme.of(context).colorScheme.onPrimary
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                DateFormat.Hm().format(
                                  message.createdAt.toLocal(),
                                ),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isMine
                                      ? Theme.of(context).colorScheme.onPrimary
                                            .withValues(alpha: 0.7)
                                      : Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showAttachment)
                    _ItemAttachmentPreview(
                      room: room,
                      onRemove: () =>
                          setState(() => _attachmentDismissed = true),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          maxLength: 5000,
                          decoration: InputDecoration(
                            hintText: 'Message',
                            border: OutlineInputBorder(
                              borderRadius: showAttachment
                                  ? const BorderRadius.vertical(
                                      bottom: Radius.circular(4),
                                    )
                                  : const BorderRadius.all(Radius.circular(4)),
                            ),
                            counterText: '',
                            isDense: true,
                          ),
                          onSubmitted: (_) => _send(),
                          onTap: _scrollToBottom,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        icon: const Icon(Icons.send),
                        onPressed: _send,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeletedImage extends StatelessWidget {
  const _DeletedImage({required this.isMine});

  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = isMine ? colors.onPrimary : colors.onSurfaceVariant;
    return SizedBox(
      width: 160,
      height: 100,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.image_not_supported_outlined, color: color),
          const SizedBox(height: 6),
          Text('Deleted image', style: TextStyle(color: color)),
        ],
      ),
    );
  }
}

/// Sits directly on top of the text field, sharing its border, so it reads
/// as one attached unit: this photo will go out with the next message
/// unless the user removes it first.
class _ItemAttachmentPreview extends StatelessWidget {
  const _ItemAttachmentPreview({required this.room, required this.onRemove});

  final ChatRoom room;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        border: Border(
          left: BorderSide(color: outline),
          top: BorderSide(color: outline),
          right: BorderSide(color: outline),
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              room.item!.images.first,
              width: 40,
              height: 40,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room.item!.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Row(
                  children: [
                    Icon(
                      Icons.attach_file,
                      size: 12,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        'Sent with your next message',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            tooltip: 'Remove photo',
            onPressed: onRemove,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

/// AppBar title row: the listing's photo/title (tap → item detail) and the
/// other participant's name (tap → their public profile) so a seller can
/// immediately see who they're chatting with about which item.
class _ChatHeader extends ConsumerWidget {
  const _ChatHeader({required this.room, required this.currentUserId});

  final ChatRoom room;
  final String? currentUserId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final otherId = currentUserId == null
        ? null
        : room.otherParticipantId(currentUserId!);

    final profile = otherId == null
        ? null
        : ref.watch(_otherProfileProvider(otherId)).valueOrNull;
    final name = profile?.fullName ?? '...';

    return InkWell(
      onTap: otherId == null ? null : () => context.push('/profile/$otherId'),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundImage: profile?.avatarUrl != null
                ? NetworkImage(profile!.avatarUrl!)
                : null,
            child: profile?.avatarUrl == null
                ? Text(
                    name == '...' || name.isEmpty ? '?' : name[0].toUpperCase(),
                  )
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

final _otherProfileProvider = FutureProvider.autoDispose.family((
  ref,
  String userId,
) {
  return ref.watch(profileRepositoryProvider).getPublicProfile(userId);
});
