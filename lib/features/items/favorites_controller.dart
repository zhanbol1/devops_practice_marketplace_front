import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../models/item.dart';
import 'items_repository.dart';

/// Tracks favorited item ids so any screen can show filled/outline heart
/// state and toggle it optimistically.
class FavoritesController extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final items = await ref
        .watch(itemsRepositoryProvider)
        .listFavorites(limit: 100);
    return items.map((e) => e.id).toSet();
  }

  Future<void> toggle(String itemId) async {
    final repo = ref.read(itemsRepositoryProvider);
    final current = state.valueOrNull ?? const <String>{};
    final isFavorited = current.contains(itemId);
    final optimistic = Set<String>.from(current);
    isFavorited ? optimistic.remove(itemId) : optimistic.add(itemId);
    state = AsyncData(optimistic);
    try {
      if (isFavorited) {
        await repo.removeFavorite(itemId);
      } else {
        await repo.addFavorite(itemId);
      }
    } on ApiException {
      state = AsyncData(current);
      rethrow;
    }
  }
}

final favoritesControllerProvider =
    AsyncNotifierProvider<FavoritesController, Set<String>>(
      FavoritesController.new,
    );

final favoriteItemsProvider = FutureProvider.autoDispose<List<Item>>((
  ref,
) async {
  return ref.watch(itemsRepositoryProvider).listFavorites(limit: 100);
});
