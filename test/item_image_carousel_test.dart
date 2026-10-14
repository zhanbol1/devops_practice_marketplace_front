import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/features/items/item_detail_screen.dart';

void main() {
  testWidgets('carousel arrows navigate forward and back', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              ItemImageCarousel(
                images: [
                  'https://example.invalid/first.png',
                  'https://example.invalid/second.png',
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final carouselSize = tester.getSize(find.byType(ItemImageCarousel));
    expect(carouselSize.height, carouselSize.width);
    expect(find.byKey(const Key('carousel-next')), findsOneWidget);
    expect(find.byKey(const Key('carousel-previous')), findsNothing);

    await tester.tap(find.byKey(const Key('carousel-next')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    expect(find.byKey(const Key('carousel-next')), findsNothing);
    expect(find.byKey(const Key('carousel-previous')), findsOneWidget);

    await tester.tap(find.byKey(const Key('carousel-previous')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    expect(find.byKey(const Key('carousel-next')), findsOneWidget);
    expect(find.byKey(const Key('carousel-previous')), findsNothing);
  });
}
