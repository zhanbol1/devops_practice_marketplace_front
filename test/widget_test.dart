import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:marketplace/core/theme.dart';
import 'package:marketplace/core/app_viewport.dart';
import 'package:marketplace/features/auth/login_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    // Supply font assets in memory so the theme test needs no network.
    const weights = [
      'Thin',
      'ExtraLight',
      'Light',
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
      'Black',
    ];
    final manifest = <String, Object>{
      for (final family in ['WorkSans', 'Unbounded'])
        for (final weight in weights)
          '$family-$weight.ttf': [
            {'asset': '$family-$weight.ttf'},
          ],
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (message) async {
          final key = String.fromCharCodes(message!.buffer.asUint8List());
          if (key == 'AssetManifest.bin') {
            return const StandardMessageCodec().encodeMessage(manifest);
          }
          return ByteData(0);
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    GoogleFonts.config.allowRuntimeFetching = true;
  });

  test(
    'buildAppTheme produces usable light and dark Material 3 themes',
    () async {
      for (final brightness in Brightness.values) {
        final theme = buildAppTheme(brightness);
        expect(theme.useMaterial3, isTrue);
        expect(theme.brightness, brightness);
        expect(theme.colorScheme.brightness, brightness);
        final overlays = theme.appBarTheme.systemOverlayStyle!;
        final systemBarColor = brightness == Brightness.dark
            ? AppColors.darkBg
            : Colors.white;
        expect(overlays.statusBarColor, systemBarColor);
        expect(overlays.systemNavigationBarColor, systemBarColor);
        expect(overlays.systemNavigationBarDividerColor, systemBarColor);
        expect(
          overlays.statusBarIconBrightness,
          brightness == Brightness.dark ? Brightness.light : Brightness.dark,
        );
        expect(
          overlays.systemNavigationBarIconBrightness,
          brightness == Brightness.dark ? Brightness.light : Brightness.dark,
        );
      }
      await GoogleFonts.pendingFonts();
    },
  );
  testWidgets('forms stay centered on desktop and fit a phone screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    for (final width in [1920.0, 360.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: AppViewport(child: LoginScreen())),
        ),
      );
      await tester.pumpAndSettle();
      final emailField = find.byType(TextFormField).first;
      final fieldRect = tester.getRect(emailField);
      expect(fieldRect.width, width > 440 ? 392 : width - 48);
      expect(fieldRect.center.dx, width / 2);
      final loginContext = tester.element(find.byType(LoginScreen));
      expect(MediaQuery.sizeOf(loginContext).width, width > 720 ? 720 : width);
      expect(tester.takeException(), isNull);

      expect(find.text('Send login code'), findsOneWidget);
      expect(find.text('UCA Marketplace'), findsOneWidget);
      expect(find.text('Sign in with your UCA email'), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
      for (final field in find.byType(TextFormField).evaluate()) {
        expect(
          tester.getSize(find.byWidget(field.widget)).width,
          fieldRect.width,
        );
      }
      // Reset form state before testing the next viewport.
      await tester.pumpWidget(const SizedBox.shrink());
    }
    await GoogleFonts.pendingFonts();
  });
}
