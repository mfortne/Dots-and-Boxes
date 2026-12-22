import 'package:dots_and_boxes/logic/ai_player.dart';
import 'package:dots_and_boxes/logic/game_engine.dart';
import 'package:dots_and_boxes/main.dart';
import 'package:dots_and_boxes/models/game_models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('HomeScreen renders setup controls', (WidgetTester tester) async {
    await tester.pumpWidget(const DotsAndBoxesApp());
    expect(find.text('Dots & Boxes'), findsOneWidget);
    expect(find.text('5 × 5'), findsOneWidget);
    expect(find.text('10 × 10'), findsOneWidget);
    expect(find.text('20 × 20'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Start Game'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Start Game'), findsOneWidget);
  });

  test('GameEngine completes a box and keeps turn', () {
    final engine = GameEngine(rows: 2, cols: 2);
    expect(engine.claimEdge(const Edge(isHorizontal: true, row: 0, col: 0)), 0);
    expect(engine.currentPlayer, 2);
    expect(engine.claimEdge(const Edge(isHorizontal: true, row: 1, col: 0)), 0);
    expect(engine.currentPlayer, 1);
    expect(engine.claimEdge(const Edge(isHorizontal: false, row: 0, col: 0)), 0);
    expect(engine.currentPlayer, 2);
    // Completing the 4th side scores 1 and keeps player 2's turn
    expect(engine.claimEdge(const Edge(isHorizontal: false, row: 0, col: 1)), 1);
    expect(engine.player2Score, 1);
    expect(engine.currentPlayer, 2);
  });

  test('AiPlayer always returns a valid unclaimed edge', () {
    final engine = GameEngine(rows: 3, cols: 3);
    final ai = AiPlayer();
    for (final diff in AiDifficulty.values) {
      final move = ai.chooseMove(engine, diff);
      expect(engine.isEdgeClaimed(move), isFalse);
      engine.claimEdge(move);
    }
  });
}
