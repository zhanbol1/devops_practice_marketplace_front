import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_exception.dart';
import '../../core/categories.dart';
import '../../core/currency.dart';
import '../../core/theme.dart';
import '../../models/item.dart';
import '../profile/profile_repository.dart';
import '../uploads/upload_repository.dart';
import 'items_repository.dart';
import 'feed_controller.dart';

/// Handles both create (item == null) and edit (item != null) flows.
class CreateItemScreen extends ConsumerStatefulWidget {
  const CreateItemScreen({super.key, this.item});

  final Item? item;

  @override
  ConsumerState<CreateItemScreen> createState() => _CreateItemScreenState();
}

class _CreateItemScreenState extends ConsumerState<CreateItemScreen> {
  static const _maxImages = 10;
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(text: widget.item?.title);
  late final _descriptionController = TextEditingController(
    text: widget.item?.description,
  );
  late final _priceController = TextEditingController(
    text: widget.item?.price.toStringAsFixed(2),
  );
  late String? _selectedCategory = widget.item?.category ?? itemCategories.last;
  late final List<String> _imageUrls = List.of(widget.item?.images ?? []);
  late final List<ImagePosition> _imagePositions = List.generate(
    _imageUrls.length,
    (index) => index < (widget.item?.imagePositions.length ?? 0)
        ? widget.item!.imagePositions[index]
        : const ImagePosition(),
  );
  final List<_PendingImage> _pendingImages = [];
  bool _saving = false;

  bool get _isEditing => widget.item != null;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final remaining = _maxImages - _imageUrls.length - _pendingImages.length;
    if (remaining <= 0) {
      _showError('You can add up to $_maxImages photos.');
      return;
    }
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty || !mounted) return;

    final accepted = picked.take(remaining).toList();
    final images = await Future.wait(
      accepted.map(
        (file) async =>
            _PendingImage(bytes: await file.readAsBytes(), name: file.name),
      ),
    );
    if (!mounted) return;
    if (picked.length > remaining) {
      _showError(
        'Only $remaining more photo${remaining == 1 ? '' : 's'} can be added.',
      );
    }

    final scrollController = ScrollController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            images.length == 1 ? 'Add this photo?' : 'Add these photos?',
          ),
          content: SizedBox(
            height: 132,
            width: double.maxFinite,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Scrollbar(
                    controller: scrollController,
                    thumbVisibility: images.length > 3,
                    scrollbarOrientation: ScrollbarOrientation.bottom,
                    child: ListView.separated(
                      controller: scrollController,
                      scrollDirection: Axis.horizontal,
                      itemCount: images.length,
                      padding: const EdgeInsets.only(bottom: 10),
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) => GestureDetector(
                        onTap: () async {
                          final position = await _openPositionEditor(
                            imageBytes: images[index].bytes,
                            initial: images[index].position,
                          );
                          if (position != null) {
                            setDialogState(
                              () => images[index].position = position,
                            );
                          }
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            images[index].bytes,
                            width: 80,
                            height: 96,
                            fit: BoxFit.cover,
                            alignment: Alignment(
                              images[index].position.x,
                              images[index].position.y,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Click a photo to edit it',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    scrollController.dispose();
    if (confirmed != true || !mounted) return;
    setState(() => _pendingImages.addAll(images));
  }

  Future<ImagePosition?> _openPositionEditor({
    Uint8List? imageBytes,
    String? imageUrl,
    required ImagePosition initial,
  }) {
    return showDialog<ImagePosition>(
      context: context,
      builder: (context) => _ImagePositionEditor(
        imageBytes: imageBytes,
        imageUrl: imageUrl,
        initial: initial,
      ),
    );
  }

  Future<List<String>> _uploadPendingImages() async {
    final repo = ref.read(uploadRepositoryProvider);
    final urls = <String>[];
    for (final image in _pendingImages) {
      urls.add(await repo.uploadImage(image.bytes, filename: image.name));
    }
    return urls;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final uploadedUrls = await _uploadPendingImages();
      final allImages = [..._imageUrls, ...uploadedUrls];
      final allPositions = [
        ..._imagePositions,
        ..._pendingImages.map((image) => image.position),
      ];
      final title = _titleController.text.trim();
      final description = _descriptionController.text.trim();
      // Backend rejects more than 2 decimal places, so round before sending.
      final price = double.parse(
        double.parse(_priceController.text.trim()).toStringAsFixed(2),
      );
      final category = _selectedCategory ?? itemCategories.last;

      final repo = ref.read(itemsRepositoryProvider);
      if (_isEditing) {
        await repo.updateItem(
          widget.item!.id,
          ItemUpdate(
            title: title,
            description: description.isEmpty ? null : description,
            price: price,
            images: allImages,
            imagePositions: allPositions,
            category: category,
          ),
        );
      } else {
        await repo.createItem(
          ItemCreate(
            title: title,
            description: description.isEmpty ? null : description,
            price: price,
            images: allImages,
            imagePositions: allPositions,
            category: category,
          ),
        );
      }
      ref.invalidate(myProfileProvider);
      await ref.read(feedControllerProvider.notifier).refresh();
      if (mounted) context.pop();
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('Failed to save item: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit item' : 'New item')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildImagePicker(),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                  maxLength: 255,
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.length < 3) return 'At least 3 characters';
                    return null;
                  },
                ),
                TextFormField(
                  controller: _descriptionController,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.accent500,
                        width: 1.5,
                      ),
                    ),
                  ),
                  maxLength: 2000,
                  maxLines: 4,
                ),
                TextFormField(
                  controller: _priceController,
                  decoration: InputDecoration(
                    labelText: 'Price',
                    suffix: Text(
                      somSign,
                      style: TextStyle(fontFamily: somFontFamily),
                    ),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    final parsed = double.tryParse(value?.trim() ?? '');
                    if (parsed == null || parsed <= 0) {
                      return 'Enter a valid price';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Text('Category', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                Builder(
                  builder: (context) {
                    final colorScheme = Theme.of(context).colorScheme;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: itemCategories.map((category) {
                        final selected = _selectedCategory == category;
                        return ChoiceChip(
                          label: Text(category),
                          selected: selected,
                          showCheckmark: false,
                          backgroundColor: colorScheme.secondaryContainer,
                          selectedColor: AppColors.accent500,
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: selected
                                  ? AppColors.accent500
                                  : colorScheme.outline,
                            ),
                          ),
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? Colors.white
                                : colorScheme.onSecondaryContainer,
                          ),
                          onSelected: (isSelected) => setState(
                            () => _selectedCategory = isSelected
                                ? category
                                : null,
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isEditing ? 'Save changes' : 'Publish'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImagePicker() {
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          ..._imageUrls.asMap().entries.map(
            (entry) => _ImageThumb(
              imageUrl: entry.value,
              position: _imagePositions[entry.key],
              onEdit: () async {
                final position = await _openPositionEditor(
                  imageUrl: entry.value,
                  initial: _imagePositions[entry.key],
                );
                if (position != null && mounted) {
                  setState(() => _imagePositions[entry.key] = position);
                }
              },
              onRemove: () => setState(() {
                _imageUrls.removeAt(entry.key);
                _imagePositions.removeAt(entry.key);
              }),
            ),
          ),
          ..._pendingImages.map(
            (file) => _ImageThumb(
              imageBytes: file.bytes,
              position: file.position,
              onEdit: () async {
                final position = await _openPositionEditor(
                  imageBytes: file.bytes,
                  initial: file.position,
                );
                if (position != null && mounted) {
                  setState(() => file.position = position);
                }
              },
              onRemove: () => setState(() => _pendingImages.remove(file)),
            ),
          ),
          if (_imageUrls.length + _pendingImages.length < _maxImages)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 80,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: _pickImages,
                      borderRadius: BorderRadius.circular(8),
                      child: const Center(
                        child: Icon(Icons.add_a_photo_outlined),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PendingImage {
  _PendingImage({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
  ImagePosition position = const ImagePosition();
}

class _ImageThumb extends StatelessWidget {
  const _ImageThumb({
    this.imageUrl,
    this.imageBytes,
    required this.position,
    required this.onEdit,
    required this.onRemove,
  });

  final String? imageUrl;
  final Uint8List? imageBytes;
  final ImagePosition position;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 80,
      margin: const EdgeInsets.only(right: 8),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 80,
              height: 96,
              child: GestureDetector(
                onTap: onEdit,
                child: imageUrl != null
                    ? Image.network(
                        imageUrl!,
                        fit: BoxFit.cover,
                        alignment: Alignment(position.x, position.y),
                      )
                    : Image.memory(
                        imageBytes!,
                        fit: BoxFit.cover,
                        alignment: Alignment(position.x, position.y),
                      ),
              ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: GestureDetector(
              onTap: onRemove,
              child: const CircleAvatar(
                radius: 10,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImagePositionEditor extends StatefulWidget {
  const _ImagePositionEditor({
    this.imageUrl,
    this.imageBytes,
    required this.initial,
  });

  final String? imageUrl;
  final Uint8List? imageBytes;
  final ImagePosition initial;

  @override
  State<_ImagePositionEditor> createState() => _ImagePositionEditorState();
}

class _ImagePositionEditorState extends State<_ImagePositionEditor> {
  late double _x = widget.initial.x;
  late double _y = widget.initial.y;

  void _move(DragUpdateDetails details) {
    setState(() {
      _x = (_x - details.delta.dx / 120).clamp(-1.0, 1.0);
      _y = (_y - details.delta.dy / 120).clamp(-1.0, 1.0);
    });
  }

  Widget _image() => widget.imageUrl != null
      ? Image.network(
          widget.imageUrl!,
          fit: BoxFit.cover,
          alignment: Alignment(_x, _y),
        )
      : Image.memory(
          widget.imageBytes!,
          fit: BoxFit.cover,
          alignment: Alignment(_x, _y),
        );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Position photo'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: GestureDetector(
          onPanUpdate: _move,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Drag to position the photo inside both frames',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: AspectRatio(
                    aspectRatio: 2,
                    child: Stack(
                      fit: StackFit.expand,
                      alignment: Alignment.center,
                      children: [
                        _image(),
                        IgnorePointer(
                          child: DecoratedBox(
                            key: const Key('item-page-frame'),
                            decoration: BoxDecoration(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                        Center(
                          child: FractionallySizedBox(
                            heightFactor: 0.81,
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Stack(
                                  key: const Key('feed-frame'),
                                  fit: StackFit.expand,
                                  children: [
                                    _image(),
                                    IgnorePointer(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Colors.black45,
                                              blurRadius: 5,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Positioned(
                          top: 8,
                          left: 10,
                          child: _FrameLabel('Item page'),
                        ),
                        const Align(
                          alignment: Alignment(0, -0.64),
                          child: _FrameLabel('Feed'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, ImagePosition(x: _x, y: _y)),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class _FrameLabel extends StatelessWidget {
  const _FrameLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w800,
        shadows: const [
          Shadow(color: Colors.black87, blurRadius: 4),
          Shadow(color: Colors.black87, offset: Offset(1, 1)),
        ],
      ),
    );
  }
}
