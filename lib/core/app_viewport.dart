import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Keeps the mobile layout readable on wide browser windows.
class AppViewport extends StatelessWidget {
  const AppViewport({super.key, required this.child});

  final Widget child;
  static const maxWidth = 720.0;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(constraints.maxWidth, maxWidth);
          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              height: constraints.maxHeight,
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(size: Size(width, constraints.maxHeight)),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}
