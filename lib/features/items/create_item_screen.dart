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
  final List<({Uint8List bytes, String name})> _pendingImages = [];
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
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty || !mounted) return;

    final images = await Future.wait(
      picked.map(
        (file) async => (bytes: await file.readAsBytes(), name: file.name),
      ),
    );
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          picked.length == 1 ? 'Add this photo?' : 'Add these photos?',
        ),
        content: SizedBox(
          height: 96,
          width: double.maxFinite,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: picked.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) => ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(
                images[index].bytes,
                width: 80,
                height: 96,
                fit: BoxFit.cover,
              ),
            ),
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
    );
    if (confirmed != true || !mounted) return;
    setState(() => _pendingImages.addAll(images));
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
          ..._imageUrls.map(
            (url) => _ImageThumb(
              imageUrl: url,
              onRemove: () => setState(() => _imageUrls.remove(url)),
            ),
          ),
          ..._pendingImages.map(
            (file) => _ImageThumb(
              imageBytes: file.bytes,
              onRemove: () => setState(() => _pendingImages.remove(file)),
            ),
          ),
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

class _ImageThumb extends StatelessWidget {
  const _ImageThumb({this.imageUrl, this.imageBytes, required this.onRemove});

  final String? imageUrl;
  final Uint8List? imageBytes;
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
                onTap: () => _openPreview(context),
                child: imageUrl != null
                    ? Image.network(imageUrl!, fit: BoxFit.cover)
                    : Image.memory(imageBytes!, fit: BoxFit.cover),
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

  void _openPreview(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: imageUrl != null
                  ? Image.network(imageUrl!)
                  : Image.memory(imageBytes!),
            ),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
