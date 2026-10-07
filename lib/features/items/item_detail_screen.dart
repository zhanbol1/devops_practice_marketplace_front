import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/currency.dart';
import '../../models/item.dart';
import '../chat/chat_repository.dart';
import '../profile/profile_repository.dart';
import 'favorites_controller.dart';
import 'items_repository.dart';

final _itemProvider = FutureProvider.autoDispose.family<Item, String>((
  ref,
  itemId,
) {
  return ref.watch(itemsRepositoryProvider).getItem(itemId);
});

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.itemId});

  final String itemId;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Item item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete listing?'),
        content: const Text('This will archive the listing.'),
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
    if (confirmed == true && context.mounted) {
      await ref.read(itemsRepositoryProvider).deleteItem(item.id);
      if (context.mounted) context.pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemAsync = ref.watch(_itemProvider(itemId));
    final currentUserId = ref.watch(myProfileProvider).valueOrNull?.id;

    return Scaffold(
      appBar: AppBar(
        actions: itemAsync.maybeWhen(
          data: (item) {
            final isOwner = item.sellerId == currentUserId;
            final favorites = ref.watch(favoritesControllerProvider);
            final isFavorited =
                favorites.valueOrNull?.contains(item.id) ?? false;
            if (isOwner) {
              return [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit',
                  onPressed: () =>
                      context.push('/items/${item.id}/edit', extra: item),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete',
                  color: Theme.of(context).colorScheme.error,
                  onPressed: () => _confirmDelete(context, ref, item),
                ),
              ];
            }
            return [
              IconButton(
                icon: Icon(
                  isFavorited ? Icons.favorite : Icons.favorite_border,
                  color: isFavorited ? Colors.red : null,
                ),
                onPressed: () async {
                  try {
                    await ref
                        .read(favoritesControllerProvider.notifier)
                        .toggle(item.id);
                  } on ApiException catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(e.message)));
                    }
                  }
                },
              ),
            ];
          },
          orElse: () => const [],
        ),
      ),
      body: itemAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text(error.toString())),
        data: (item) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              ItemImageCarousel(images: item.images),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.payments_rounded,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        SomPrice(
                          item.price,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                    if (item.category != null) ...[
                      const SizedBox(height: 10),
                      _CategoryLabel(category: item.category!),
                    ],
                    if (item.description != null &&
                        item.description!.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Divider(
                        height: 1,
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Icon(
                            Icons.notes_rounded,
                            size: 18,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Description',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.description!,
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(height: 1.4),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SellerInfoCard(sellerId: item.sellerId),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
      bottomNavigationBar: itemAsync.maybeWhen(
        data: (item) {
          final isOwner = item.sellerId == currentUserId;
          if (isOwner || item.status != ItemStatus.active) {
            return null;
          }
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Message seller'),
                onPressed: () async {
                  final repo = ref.read(chatRepositoryProvider);
                  try {
                    final room = await repo.createOrGetRoom(item.id);
                    if (context.mounted) {
                      context.push(
                        '/chats/${room.id}?attachListing=1',
                        extra: room,
                      );
                    }
                  } on ApiException catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(e.message)));
                    }
                  }
                },
              ),
            ),
          );
        },
        orElse: () => null,
      ),
    );
  }
}

class _CategoryLabel extends StatelessWidget {
  const _CategoryLabel({required this.category});

  final String category;

  IconData get _icon {
    switch (category) {
      case 'Food':
        return Icons.restaurant_rounded;
      case 'Drinks':
        return Icons.local_cafe_rounded;
      default:
        return Icons.inventory_2_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon, size: 15, color: colorScheme.onSecondaryContainer),
            const SizedBox(width: 5),
            Text(
              category,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colorScheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ItemImageCarousel extends StatefulWidget {
  const ItemImageCarousel({super.key, required this.images});

  final List<String> images;

  @override
  State<ItemImageCarousel> createState() => _ItemImageCarouselState();
}

class _ItemImageCarouselState extends State<ItemImageCarousel> {
  final _controller = PageController();
  int _page = 0;

  void _goToPage(int page) {
    if (page < 0 || page >= widget.images.length || page == _page) return;
    setState(() => _page = page);
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 260,
        width: double.infinity,
        child: images.isNotEmpty
            ? Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  PageView(
                    controller: _controller,
                    onPageChanged: (index) => setState(() => _page = index),
                    children: images
                        .map(
                          (url) => kIsWeb
                              ? Image.network(
                                  url,
                                  key: ValueKey(url),
                                  fit: BoxFit.cover,
                                  gaplessPlayback: false,
                                  loadingBuilder: (context, child, progress) {
                                    if (progress == null) return child;
                                    return Container(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.surfaceContainerHigh,
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    );
                                  },
                                  errorBuilder: (context, error, stackTrace) =>
                                      Container(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.surfaceContainerHigh,
                                        child: const Icon(
                                          Icons.broken_image_outlined,
                                        ),
                                      ),
                                )
                              : CachedNetworkImage(
                                  imageUrl: url,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => Container(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerHigh,
                                  ),
                                  errorWidget: (context, url, error) =>
                                      Container(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.surfaceContainerHigh,
                                        child: const Icon(
                                          Icons.broken_image_outlined,
                                        ),
                                      ),
                                ),
                        )
                        .toList(),
                  ),
                  if (images.length > 1)
                    Positioned(
                      bottom: 10,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(images.length, (index) {
                          final isActive = index == _page;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: isActive ? 8 : 6,
                            height: isActive ? 8 : 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isActive
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.5),
                            ),
                          );
                        }),
                      ),
                    ),
                  if (images.length > 1 && _page < images.length - 1)
                    Positioned(
                      right: 10,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: IconButton(
                          key: const Key('carousel-next'),
                          tooltip: 'Next photo',
                          onPressed: () => _goToPage(_page + 1),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(
                              alpha: 0.35,
                            ),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.chevron_right, size: 20),
                        ),
                      ),
                    ),
                  if (images.length > 1 && _page > 0)
                    Positioned(
                      left: 10,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: IconButton(
                          key: const Key('carousel-previous'),
                          tooltip: 'Previous photo',
                          onPressed: () => _goToPage(_page - 1),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(
                              alpha: 0.35,
                            ),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.chevron_left, size: 20),
                        ),
                      ),
                    ),
                ],
              )
            : Container(
                color: Theme.of(context).colorScheme.surfaceContainer,
                child: const Icon(Icons.image_outlined, size: 48),
              ),
      ),
    );
  }
}

final _sellerProfileProvider = FutureProvider.autoDispose.family((
  ref,
  String sellerId,
) {
  return ref.watch(profileRepositoryProvider).getPublicProfile(sellerId);
});

class _SellerInfoCard extends ConsumerWidget {
  const _SellerInfoCard({required this.sellerId});

  final String sellerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sellerAsync = ref.watch(_sellerProfileProvider(sellerId));

    return sellerAsync.when(
      loading: () => const SizedBox(
        height: 64,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (error, stack) => const SizedBox.shrink(),
      data: (seller) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).colorScheme.outline),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/profile/${seller.id}'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    child: Text(
                      seller.fullName.isNotEmpty
                          ? seller.fullName[0].toUpperCase()
                          : '?',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          seller.fullName,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
