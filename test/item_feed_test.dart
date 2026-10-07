import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:marketplace/features/items/create_item_screen.dart';
import 'package:marketplace/core/currency.dart';
import 'package:marketplace/features/items/feed_controller.dart';
import 'package:marketplace/features/items/items_repository.dart';
import 'package:marketplace/features/items/widgets/item_card.dart';
import 'package:marketplace/models/item.dart';

Item listing(String id, {String? description}) => Item(
  id: id,
  sellerId: 'seller',
  title: 'Listing $id',
  description: description,
  price: 100,
  images: const [],
  status: ItemStatus.active,
  createdAt: DateTime.now(),
  updatedAt: DateTime.now(),
);

class FakeItemsRepository extends ItemsRepository {
  FakeItemsRepository() : super(Dio());
  final items = [listing('old')];

  @override
  Future<List<Item>> listItems(ItemsQuery query) async => List.of(items);

  @override
  Future<Item> createItem(ItemCreate item) async {
    final created = listing('new', description: item.description);
    items.insert(0, created);
    return created;
  }
}

void main() {
  testWidgets('feed cards omit descriptions and fit compactly at all widths', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final item = listing(
      'test',
      description: List.filled(100, 'description').join(' '),
    );
    for (final width in [320.0, 360.0, 720.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const ItemCardGridDelegate(),
                itemCount: 1,
                itemBuilder: (_, _) => ItemCard(item: item, onTap: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(item.description!), findsNothing);
      expect(find.text(item.title), findsOneWidget);
      expect(find.byType(SomPrice), findsOneWidget);
    }
  });

  testWidgets('publishing refreshes an already loaded feed before returning', (
    tester,
  ) async {
    final repository = FakeItemsRepository();
    final container = ProviderContainer(
      overrides: [itemsRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    container.read(feedControllerProvider);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(container.read(feedControllerProvider).items.single.id, 'old');
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/new'),
              child: const Text('Create'),
            ),
          ),
        ),
        GoRoute(path: '/new', builder: (_, _) => const CreateItemScreen()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'New listing');
    await tester.enterText(find.byType(TextFormField).at(2), '100');
    await tester.ensureVisible(find.text('Publish'));
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();
    expect(find.text('Create'), findsOneWidget);
    expect(
      container.read(feedControllerProvider).items.map((item) => item.id),
      ['new', 'old'],
    );
  });
}
