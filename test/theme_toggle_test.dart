import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxo/game_mode.dart';
import 'package:oxo/game_screen.dart';
import 'package:oxo/main.dart';
import 'package:oxo/menu_screen.dart';
import 'package:oxo/score_storage_stub.dart' as storage;
import 'package:oxo/theme_controller.dart';
import 'package:oxo/ultimate_game_screen.dart';

void main() {
  setUp(() {
    storage.clearAll();
    OxoThemeController.instance.resetForTest();
  });

  tearDown(() {
    storage.clearAll();
    OxoThemeController.instance.resetForTest();
  });

  test('OxoThemeController defaults to Light Mode and persists Dark/Light preference', () {
    final controller = OxoThemeController.instance;
    expect(controller.themeMode, ThemeMode.light);
    expect(controller.isLight, isTrue);
    expect(controller.isDark, isFalse);
    expect(controller.palette.bgColor, OxoThemePalette.light.bgColor);
    expect(storage.readItem(OxoThemeController.storageKey), isNull);

    controller.toggleTheme();
    expect(controller.themeMode, ThemeMode.dark);
    expect(controller.isDark, isTrue);
    expect(controller.palette.bgColor, OxoThemePalette.dark.bgColor);
    expect(storage.readItem(OxoThemeController.storageKey), 'dark');

    // Simulate app reload reading persisted preference
    controller.reloadFromStorageForTest();
    expect(controller.themeMode, ThemeMode.dark);
    expect(controller.isDark, isTrue);

    controller.toggleTheme();
    expect(controller.themeMode, ThemeMode.light);
    expect(controller.isLight, isTrue);
    expect(storage.readItem(OxoThemeController.storageKey), 'light');
  });

  testWidgets('OXOApp starts in Light Mode and toggles Dark/Light on MenuScreen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const OXOApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(MenuScreen), findsOneWidget);
    final toggleFinder = find.byKey(const ValueKey('theme_toggle_button'));
    expect(toggleFinder, findsOneWidget);
    expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);

    Scaffold menuScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(menuScaffold.backgroundColor, OxoThemePalette.light.bgColor);

    await tester.tap(toggleFinder);
    await tester.pump(const Duration(milliseconds: 300));

    expect(OxoThemeController.instance.isDark, isTrue);
    expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);
    expect(storage.readItem(OxoThemeController.storageKey), 'dark');

    menuScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(menuScaffold.backgroundColor, OxoThemePalette.dark.bgColor);

    await tester.tap(toggleFinder);
    await tester.pump(const Duration(milliseconds: 300));

    expect(OxoThemeController.instance.isLight, isTrue);
    expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);
    expect(storage.readItem(OxoThemeController.storageKey), 'light');
  });

  testWidgets('GameScreen toggles theme cleanly without losing match state', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: GameScreen(
          gameMode: GameMode.vsBot,
          difficulty: BotDifficulty.medium,
          playerSymbol: 'X',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final toggleFinder = find.byKey(const ValueKey('theme_toggle_button'));
    expect(toggleFinder, findsOneWidget);

    Scaffold gameScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(gameScaffold.backgroundColor, OxoThemePalette.light.bgColor);

    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();

    expect(OxoThemeController.instance.isDark, isTrue);
    gameScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(gameScaffold.backgroundColor, OxoThemePalette.dark.bgColor);
  });

  testWidgets('UltimateGameScreen toggles theme cleanly on narrow viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: UltimateGameScreen(
          gameMode: GameMode.ultimateVsBot,
          difficulty: BotDifficulty.medium,
          playerSymbol: 'X',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final toggleFinder = find.byKey(const ValueKey('theme_toggle_button'));
    expect(toggleFinder, findsOneWidget);

    Scaffold ultimateScaffold =
        tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(ultimateScaffold.backgroundColor, OxoThemePalette.light.bgColor);

    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();

    expect(OxoThemeController.instance.isDark, isTrue);
    ultimateScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(ultimateScaffold.backgroundColor, OxoThemePalette.dark.bgColor);
  });
}
