import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketplace/core/theme.dart';

void main() {
  test('buildAppTheme produces a usable Material 3 theme', () {
    final theme = buildAppTheme(Brightness.light);
    expect(theme.useMaterial3, isTrue);
  });
}
