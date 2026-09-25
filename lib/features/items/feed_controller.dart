import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/item.dart';
import 'items_repository.dart';

class FeedState {
  final List<Item> items;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? error;
  final String searchQuery;
  final String? category;

  const FeedState({
    this.items = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
    this.searchQuery = '',
    this.category,
  });

  FeedState copyWith({
    List<Item>? items,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
    bool clearError = false,
    String? searchQuery,
    String? category,
    bool clearCategory = false,
  }) => FeedState(
    items: items ?? this.items,
    isLoading: isLoading ?? this.isLoading,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    hasMore: hasMore ?? this.hasMore,
    error: clearError ? null : (error ?? this.error),
    searchQuery: searchQuery ?? this.searchQuery,
    category: clearCategory ? null : (category ?? this.category),
  );
}

class FeedController extends Notifier<FeedState> {
  static const _pageSize = 20;

  @override
  FeedState build() {
    Future.microtask(refresh);
    return const FeedState();
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final items = await ref
          .read(itemsRepositoryProvider)
          .listItems(
            ItemsQuery(
              search: state.searchQuery,
              category: state.category,
              limit: _pageSize,
            ),
          );
      state = state.copyWith(
        items: items,
        isLoading: false,
        hasMore: items.length == _pageSize,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final more = await ref
          .read(itemsRepositoryProvider)
          .listItems(
            ItemsQuery(
              search: state.searchQuery,
              category: state.category,
              limit: _pageSize,
              offset: state.items.length,
            ),
          );
      state = state.copyWith(
        items: [...state.items, ...more],
        isLoadingMore: false,
        hasMore: more.length == _pageSize,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  void search(String query) {
    state = state.copyWith(searchQuery: query);
    refresh();
  }

  void filterByCategory(String? category) {
    state = category == null
        ? state.copyWith(clearCategory: true)
        : state.copyWith(category: category);
    refresh();
  }
}

final feedControllerProvider = NotifierProvider<FeedController, FeedState>(
  FeedController.new,
);
