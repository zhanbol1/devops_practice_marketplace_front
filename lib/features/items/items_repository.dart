import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../models/item.dart';

enum ItemSortBy { dateDesc, priceAsc, priceDesc }

extension on ItemSortBy {
  String get apiValue => switch (this) {
    ItemSortBy.dateDesc => 'date_desc',
    ItemSortBy.priceAsc => 'price_asc',
    ItemSortBy.priceDesc => 'price_desc',
  };
}

class ItemsQuery {
  final String? search;
  final String? category;
  final double? priceMin;
  final double? priceMax;
  final ItemSortBy sortBy;
  final int limit;
  final int offset;

  const ItemsQuery({
    this.search,
    this.category,
    this.priceMin,
    this.priceMax,
    this.sortBy = ItemSortBy.dateDesc,
    this.limit = 20,
    this.offset = 0,
  });

  ItemsQuery copyWith({int? offset}) => ItemsQuery(
    search: search,
    category: category,
    priceMin: priceMin,
    priceMax: priceMax,
    sortBy: sortBy,
    limit: limit,
    offset: offset ?? this.offset,
  );

  Map<String, dynamic> toQueryParams() => {
    if (search != null && search!.isNotEmpty) 'q': search,
    if (category != null && category!.isNotEmpty) 'category': category,
    if (priceMin != null) 'price_min': priceMin,
    if (priceMax != null) 'price_max': priceMax,
    'sort_by': sortBy.apiValue,
    'limit': limit,
    'offset': offset,
  };
}

class ItemsRepository {
  ItemsRepository(this._dio);

  final Dio _dio;

  Future<List<Item>> listItems(ItemsQuery query) async {
    try {
      final response = await _dio.get(
        '/items',
        queryParameters: query.toQueryParams(),
      );
      return (response.data as List<dynamic>)
          .map((e) => Item.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Item> getItem(String itemId) async {
    try {
      final response = await _dio.get('/items/$itemId');
      return Item.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Item> createItem(ItemCreate item) async {
    try {
      final response = await _dio.post('/items', data: item.toJson());
      return Item.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Item> updateItem(String itemId, ItemUpdate update) async {
    try {
      final response = await _dio.put('/items/$itemId', data: update.toJson());
      return Item.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> deleteItem(String itemId) async {
    try {
      await _dio.delete('/items/$itemId');
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> addFavorite(String itemId) async {
    try {
      await _dio.post('/items/$itemId/favorite');
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> removeFavorite(String itemId) async {
    try {
      await _dio.delete('/items/$itemId/favorite');
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<Item>> listFavorites({int limit = 10, int offset = 0}) async {
    try {
      final response = await _dio.get(
        '/profiles/me/favorites',
        queryParameters: {'limit': limit, 'offset': offset},
      );
      return (response.data as List<dynamic>)
          .map((e) => Item.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}

final itemsRepositoryProvider = Provider<ItemsRepository>((ref) {
  return ItemsRepository(ref.watch(apiClientProvider));
});
