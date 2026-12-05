import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxo/game_screen.dart';
import 'package:oxo/menu_screen.dart';
import 'package:oxo/ultimate_game_screen.dart';

void main() {
  testWidgets('Main menu shows VS Bot and Online PvP without Local Multiplayer', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: MenuScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Verify VS Bot and Online PvP are shown and Local Multiplayer is removed
    expect(find.text('VS Bot'), findsOneWidget);
    expect(find.text('Online PvP'), findsOneWidget);
    expect(find.text('Local Multiplayer'), findsNothing);

    // Verify separate Ultimate cards do not exist on main menu
    expect(find.text('Ultimate TTT'), findsNothing);
    expect(find.text('Ultimate TTT vs Bot'), findsNothing);
  });

  testWidgets('VS Bot launches Classic 3x3 GameScreen cleanly', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: MenuScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('VS Bot'));
    await tester.pump(const Duration(milliseconds: 600));

    await tester.ensureVisible(find.text('Start Match'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Start Match'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('VS BOT (BALANCED • X)'), findsOneWidget);
  });

  testWidgets('VS Bot allows selecting Classic or Ultimate variant', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: MenuScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Tap VS Bot
    await tester.tap(find.text('VS Bot'));
    await tester.pump(const Duration(milliseconds: 600));

    // Verify GAME VARIANT section exists
    expect(find.text('GAME VARIANT'), findsOneWidget);
    expect(find.text('Classic'), findsOneWidget);
    expect(find.text('Ultimate'), findsOneWidget);

    // Select Ultimate variant
    await tester.ensureVisible(find.text('Ultimate'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Ultimate'));
    await tester.pump(const Duration(milliseconds: 200));

    // Start match
    await tester.ensureVisible(find.text('Start Match'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Start Match'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Verify UltimateGameScreen launched
    expect(find.byType(UltimateGameScreen), findsOneWidget);
  });
}
