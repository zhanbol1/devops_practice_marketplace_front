import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_exception.dart';
import '../../../core/currency.dart';
import '../../../core/theme.dart';
import '../../../models/item.dart';
import '../favorites_controller.dart';
import '../items_repository.dart';

class ItemCard extends ConsumerWidget {
  const ItemCard({
    super.key,
    required this.item,
    required this.onTap,
    this.showFavoriteButton = false,
    this.showOwnerActions = false,
    this.onChanged,
  });

  final Item item;
  final VoidCallback onTap;

  /// Shows a heart toggle in the corner — used in the browse feed.
  final bool showFavoriteButton;

  /// Shows edit/delete buttons — used on "my listings" screens.
  final bool showOwnerActions;

  /// Called after a successful delete so the parent list can refresh.
  final VoidCallback? onChanged;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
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
    if (confirmed != true) return;
    await ref.read(itemsRepositoryProvider).deleteItem(item.id);
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(23),
        boxShadow: hardShadow(context, size: 2),
      ),
      child: Material(
        color: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(23),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: item.images.isNotEmpty
                        ? kIsWeb
                              ? Image.network(
                                  item.images.first,
                                  key: ValueKey(item.images.first),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Container(
                                        color: colorScheme.surfaceContainerHigh,
                                        child: const Icon(
                                          Icons.broken_image_outlined,
                                        ),
                                      ),
                                )
                              : CachedNetworkImage(
                                  imageUrl: item.images.first,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => Container(
                                    color: colorScheme.surfaceContainerHigh,
                                  ),
                                  errorWidget: (context, url, error) =>
                                      Container(
                                        color: colorScheme.surfaceContainerHigh,
                                        child: const Icon(
                                          Icons.broken_image_outlined,
                                        ),
                                      ),
                                )
                        : Container(
                            color: colorScheme.surfaceContainerHigh,
                            child: const Icon(Icons.image_outlined, size: 28),
                          ),
                  ),
                  if (showFavoriteButton)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: _FavoriteButton(itemId: item.id),
                    ),
                  if (showOwnerActions)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Row(
                        children: [
                          _CardIconButton(
                            icon: Icons.edit_outlined,
                            onPressed: () => context.push(
                              '/items/${item.id}/edit',
                              extra: item,
                            ),
                          ),
                          const SizedBox(width: 4),
                          _CardIconButton(
                            icon: Icons.delete_outline,
                            color: colorScheme.error,
                            onPressed: () => _delete(context, ref),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SomPrice(
                      item.price,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        color: AppColors.accent700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    if (item.description?.trim().isNotEmpty ?? false) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.description!.trim(),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, height: 1.25),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      _relativeTime(item.createdAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardIconButton extends StatelessWidget {
  const _CardIconButton({
    required this.icon,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.88),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 16, color: color ?? AppColors.text),
        ),
      ),
    );
  }
}

class _FavoriteButton extends ConsumerWidget {
  const _FavoriteButton({required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesControllerProvider);
    final isFavorited = favorites.valueOrNull?.contains(itemId) ?? false;
    return _CardIconButton(
      icon: isFavorited ? Icons.favorite : Icons.favorite_border,
      color: isFavorited ? AppColors.accent500 : AppColors.text,
      onPressed: () async {
        try {
          await ref.read(favoritesControllerProvider.notifier).toggle(itemId);
        } on ApiException catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(e.message)));
          }
        }
      },
    );
  }
}

String _relativeTime(DateTime dateTime) {
  final diff = DateTime.now().difference(dateTime);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${(diff.inDays / 7).floor()}w ago';
}

/// A square photo plus a fixed text area, even on wide browser windows.
class ItemCardGridDelegate extends SliverGridDelegateWithFixedCrossAxisCount {
  const ItemCardGridDelegate()
    : super(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8);

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final cardWidth = (constraints.crossAxisExtent - 16) / 3;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: mainAxisSpacing,
      crossAxisSpacing: crossAxisSpacing,
      mainAxisExtent: cardWidth + 140,
    ).getLayout(constraints);
  }
}
