import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxo/game_mode.dart';
import 'package:oxo/game_screen.dart';
import 'package:oxo/p2p_service.dart';
import 'package:oxo/score_storage.dart';

void main() {
  setUp(() {
    P2PService.instance.resetForTest();
    ScoreStorage.clearInMemoryForTest();
  });

  test('ScoreStorage saves, loads, and resets score buckets', () {
    expect(ScoreStorage.load(ScoreStorage.classicBotBucket).hasAnyScore, isFalse);

    ScoreStorage.save(
      ScoreStorage.classicBotBucket,
      const ScoreRecord(left: 3, right: 2, draw: 1),
    );

    final loaded = ScoreStorage.load(ScoreStorage.classicBotBucket);
    expect(loaded.left, 3);
    expect(loaded.right, 2);
    expect(loaded.draw, 1);

    // Other buckets remain independent
    expect(ScoreStorage.load(ScoreStorage.ultimateBotBucket).hasAnyScore, isFalse);

    ScoreStorage.reset(ScoreStorage.classicBotBucket);
    expect(ScoreStorage.load(ScoreStorage.classicBotBucket).hasAnyScore, isFalse);
  });

  testWidgets('GameScreen persists scores across remounts and supports resetting scores', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    P2PService.instance.createRoom(customCode: 'SCR001');

    await tester.pumpWidget(
      const MaterialApp(
        home: GameScreen(
          gameMode: GameMode.onlineMultiplayer,
          playerSymbol: 'X',
          initialRule: BoardRule.classic,
          roomCode: 'SCR001',
          isOnlineHost: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // X wins via top row [0, 1, 2]
    await tester.tap(find.byKey(const ValueKey('cell_0')));
    await tester.pump(const Duration(milliseconds: 50));
    P2PService.instance.simulateIncomingMessageForTest('cell_tap', <String, dynamic>{'index': 3});
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const ValueKey('cell_1')));
    await tester.pump(const Duration(milliseconds: 50));
    P2PService.instance.simulateIncomingMessageForTest('cell_tap', <String, dynamic>{'index': 4});
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const ValueKey('cell_2')));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('🎉 You Won!'), findsOneWidget);

    // Rebuild a fresh GameScreen instance and verify score YOU = 1 is restored
    await tester.pumpWidget(const SizedBox.shrink());
    P2PService.instance.createRoom(customCode: 'SCR001');
    await tester.pumpWidget(
      const MaterialApp(
        home: GameScreen(
          gameMode: GameMode.onlineMultiplayer,
          playerSymbol: 'X',
          initialRule: BoardRule.classic,
          roomCode: 'SCR001',
          isOnlineHost: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('1'), findsOneWidget);
    expect(find.byKey(const ValueKey('reset_scores_button')), findsOneWidget);

    // Reset persisted scores
    await tester.tap(find.byKey(const ValueKey('reset_scores_button')));
    await tester.pump();

    expect(find.text('1'), findsNothing);
    expect(find.byKey(const ValueKey('reset_scores_button')), findsNothing);
    expect(ScoreStorage.load(ScoreStorage.classicOnlineBucket).hasAnyScore, isFalse);
  });
}
