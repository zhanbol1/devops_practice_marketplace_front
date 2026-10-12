import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../models/item.dart';
import '../auth/auth_repository.dart';
import '../items/favorites_controller.dart';
import '../items/widgets/item_card.dart';
import '../uploads/upload_repository.dart';
import 'profile_repository.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(myProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Sign out?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              );
              if (confirmed == true) {
                await ref.read(authRepositoryProvider).signOut();
              }
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myProfileProvider);
          await ref.read(myProfileProvider.future);
        },
        child: profileAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text(error.toString())),
          data: (profile) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundImage: profile.avatarUrl != null
                            ? NetworkImage(profile.avatarUrl!)
                            : null,
                        child: profile.avatarUrl == null
                            ? Text(
                                profile.fullName.isNotEmpty
                                    ? profile.fullName[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(fontSize: 24),
                              )
                            : null,
                      ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: _AvatarEditButton(
                          onTap: () => _changeAvatar(context, ref),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    profile.fullName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (!profile.isAdmin)
                  Center(
                    child: Text(
                      profile.email,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                const SizedBox(height: 8),
                Center(
                  child: OutlinedButton(
                    onPressed: () => _editName(context, ref, profile.fullName),
                    child: const Text('Edit name'),
                  ),
                ),
                const SizedBox(height: 24),
                ListTile(
                  leading: const Icon(Icons.favorite_border),
                  title: const Text('Favorites'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/favorites'),
                ),
                const Divider(),
                Text(
                  'My listings',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Builder(
                  builder: (context) {
                    final listings =
                        profile.items
                            .where((item) => item.status != ItemStatus.archived)
                            .toList()
                          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                    if (listings.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: Text('No listings yet')),
                      );
                    }
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const ItemCardGridDelegate(),
                      itemCount: listings.length,
                      itemBuilder: (context, index) {
                        final item = listings[index];
                        return ItemCard(
                          key: ValueKey(item.id),
                          item: item,
                          showOwnerActions: true,
                          onChanged: () => ref.invalidate(myProfileProvider),
                          onTap: () => context.push('/items/${item.id}'),
                        );
                      },
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _changeAvatar(BuildContext context, WidgetRef ref) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !context.mounted) return;

    final pickedBytes = await picked.readAsBytes();
    if (!context.mounted) return;

    final croppedBytes = await showDialog<Uint8List>(
      context: context,
      builder: (context) => _AvatarCropDialog(imageBytes: pickedBytes),
    );
    if (croppedBytes == null || !context.mounted) return;

    try {
      final url = await ref
          .read(uploadRepositoryProvider)
          .uploadImage(croppedBytes, filename: 'avatar.png');
      await ref.read(profileRepositoryProvider).updateMyProfile(avatarUrl: url);
      ref.invalidate(myProfileProvider);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _editName(
    BuildContext context,
    WidgetRef ref,
    String currentName,
  ) async {
    final controller = TextEditingController(text: currentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit name'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(),
          maxLength: 255,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (newName == null || newName.isEmpty || newName == currentName) return;
    try {
      await ref
          .read(profileRepositoryProvider)
          .updateMyProfile(fullName: newName);
      ref.invalidate(myProfileProvider);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}

class _AvatarEditButton extends StatelessWidget {
  const _AvatarEditButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accent500,
      shape: CircleBorder(
        side: BorderSide(color: Theme.of(context).colorScheme.outline),
      ),
      elevation: 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(5),
          child: Icon(Icons.edit, size: 14, color: Colors.white),
        ),
      ),
    );
  }
}

/// Lets the user drag/pinch the picked photo to reposition it within the
/// circular avatar frame before saving. Resolves with the bytes of a cropped
/// PNG capturing exactly what's shown in the frame, or null if cancelled.
class _AvatarCropDialog extends StatefulWidget {
  const _AvatarCropDialog({required this.imageBytes});

  final Uint8List imageBytes;

  @override
  State<_AvatarCropDialog> createState() => _AvatarCropDialogState();
}

class _AvatarCropDialogState extends State<_AvatarCropDialog> {
  static const _frameSize = 220.0;

  final _boundaryKey = GlobalKey();
  Offset _offset = Offset.zero;
  double _scale = 1;
  double _scaleStart = 1;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Update profile photo?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Drag or pinch to reposition.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 10),
          ClipOval(
            child: SizedBox(
              width: _frameSize,
              height: _frameSize,
              child: RepaintBoundary(
                key: _boundaryKey,
                child: GestureDetector(
                  onScaleStart: (details) {
                    _scaleStart = _scale;
                  },
                  onScaleUpdate: (details) {
                    setState(() {
                      _scale = (_scaleStart * details.scale).clamp(1.0, 4.0);
                      _offset += details.focalPointDelta;
                    });
                  },
                  child: ColoredBox(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    child: ClipRect(
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..translateByDouble(_offset.dx, _offset.dy, 0, 1)
                          ..scaleByDouble(_scale, _scale, _scale, 1),
                        child: Image.memory(
                          widget.imageBytes,
                          fit: BoxFit.cover,
                          width: _frameSize,
                          height: _frameSize,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final boundary =
        _boundaryKey.currentContext!.findRenderObject()
            as RenderRepaintBoundary;
    final image = await boundary.toImage(
      pixelRatio: MediaQuery.of(context).devicePixelRatio,
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();

    image.dispose();
    if (mounted) Navigator.pop(context, bytes);
  }
}

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoriteItemsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Favorites')),
      body: favoritesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text(error.toString())),
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('No favorites yet'));
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const ItemCardGridDelegate(),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return ItemCard(
                key: ValueKey(item.id),
                item: item,
                showFavoriteButton: true,
                onTap: () => context.push('/items/${item.id}'),
              );
            },
          );
        },
      ),
    );
  }
}
