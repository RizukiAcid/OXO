import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxo/game_logic.dart';
import 'package:oxo/game_mode.dart';
import 'package:oxo/game_screen.dart';
import 'package:oxo/menu_screen.dart';
import 'package:oxo/p2p_service.dart';
import 'package:oxo/score_storage.dart';
import 'package:oxo/ultimate_game_logic.dart';
import 'package:oxo/ultimate_game_screen.dart';

void main() {
  setUp(() {
    P2PService.instance.resetForTest();
    ScoreStorage.clearInMemoryForTest();
  });

  test('P2PService generates 6-character alphanumeric room keys and invite URLs', () {
    final code = P2PService.generateRoomCode();
    expect(code.length, 6);
    expect(RegExp(r'^[A-Z0-9]{6}$').hasMatch(code), isTrue);

    final inviteUrl = P2PService.instance.buildInviteUrl('K7M9P2');
    expect(inviteUrl.contains('room=K7M9P2'), isTrue);
  });

  test('GameLogic and UltimateGameLogic serialize and restore state snapshots accurately', () {
    final g1 = GameLogic(rule: BoardRule.fifo);
    g1.play(0); // X
    g1.play(4); // O
    g1.play(1); // X

    final snapshot = g1.toSyncMap();
    final g2 = GameLogic();
    g2.applySyncMap(snapshot);

    expect(g2.rule, BoardRule.fifo);
    expect(g2.board[0], 'X');
    expect(g2.board[4], 'O');
    expect(g2.board[1], 'X');
    expect(g2.currentPlayer, 'O');
    expect(g2.queueX.toList(), [0, 1]);
    expect(g2.queueO.toList(), [4]);

    final u1 = UltimateGameLogic();
    u1.play(4, 2); // X in center board, top-right cell
    final uSnap = u1.toSyncMap();
    final u2 = UltimateGameLogic();
    u2.applySyncMap(uSnap);

    expect(u2.localBoards[4][2], 'X');
    expect(u2.activeBoardIndex, 2);
    expect(u2.currentPlayer, 'O');
  });

  testWidgets('MenuScreen opens Online PvP lobby, generates 6-char room key, and launches match on peer connect', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: MenuScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Online PvP'), findsOneWidget);

    await tester.ensureVisible(find.text('Online PvP'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Online PvP'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Online PvP Room'), findsOneWidget);
    expect(find.byKey(const ValueKey('generated_room_code')), findsOneWidget);

    final codeTextWidget =
        tester.widget<Text>(find.byKey(const ValueKey('generated_room_code')));
    final generatedCode = codeTextWidget.data!;
    expect(generatedCode.length, 6);
    expect(RegExp(r'^[A-Z0-9]{6}$').hasMatch(generatedCode), isTrue);

    // Select 3-Piece FIFO variant for the online room
    await tester.ensureVisible(find.byKey(const ValueKey('online_variant_fifo')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('online_variant_fifo')));
    await tester.pump(const Duration(milliseconds: 200));

    // Simulate remote peer connecting to this room code
    P2PService.instance.simulatePeerConnectedForTest();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Verify GameScreen launched in Online PvP FIFO mode as Host (X)
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('ONLINE • $generatedCode • FIFO'), findsOneWidget);
    expect(find.text('YOU (X)'), findsOneWidget);
    expect(find.text('RIVAL (O)'), findsOneWidget);
  });

  testWidgets('Online PvP GameScreen enforces turn locking, syncs remote moves, and handles rematch & disconnect', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    P2PService.instance.createRoom(customCode: 'ABC123');

    await tester.pumpWidget(
      const MaterialApp(
        home: GameScreen(
          gameMode: GameMode.onlineMultiplayer,
          playerSymbol: 'X',
          initialRule: BoardRule.classic,
          roomCode: 'ABC123',
          isOnlineHost: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('ONLINE • ABC123'), findsOneWidget);
    expect(find.text('Your turn (X)'), findsOneWidget);

    // Local Host (X) plays cell 0
    await tester.tap(find.byKey(const ValueKey('cell_0')));
    await tester.pump(const Duration(milliseconds: 200));

    // Now it's O's turn (Remote Opponent)
    expect(find.text("Opponent's turn (O)..."), findsOneWidget);

    // Local Host attempts to tap cell 1 during opponent's turn -> blocked!
    await tester.tap(find.byKey(const ValueKey('cell_1')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cell_1')),
        matching: find.text('O'),
      ),
      findsNothing,
    );

    // Remote opponent (O) sends cell_tap on cell 4
    P2PService.instance.simulateIncomingMessageForTest(
      'cell_tap',
      <String, dynamic>{'index': 4},
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cell_4')),
        matching: find.text('O'),
      ),
      findsOneWidget,
    );
    expect(find.text('Your turn (X)'), findsOneWidget);

    // Simulate rematch event from opponent -> swaps symbols (X becomes O)
    P2PService.instance.simulateIncomingMessageForTest(
      'rematch',
      <String, dynamic>{},
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('YOU (O)'), findsOneWidget);
    expect(find.text('RIVAL (X)'), findsOneWidget);

    // Simulate opponent disconnecting
    P2PService.instance.simulatePeerLeftForTest();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Opponent disconnected from room'), findsOneWidget);
  });

  testWidgets('Online PvP UltimateGameScreen syncs 9x9 moves between peers', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    P2PService.instance.createRoom(customCode: 'ULT999');

    await tester.pumpWidget(
      const MaterialApp(
        home: UltimateGameScreen(
          gameMode: GameMode.ultimateOnlineMultiplayer,
          playerSymbol: 'X',
          roomCode: 'ULT999',
          isOnlineHost: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('ONLINE • ULT999'), findsOneWidget);
    expect(find.text('Your turn (X)'), findsOneWidget);

    // Simulate remote move when it's O's turn after X plays
    P2PService.instance.simulateIncomingMessageForTest(
      'ultimate_tap',
      <String, dynamic>{'board': 0, 'cell': 4},
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text("Opponent's turn (O)..."), findsOneWidget);
  });
}
