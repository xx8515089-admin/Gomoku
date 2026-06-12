import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/game_logic.dart';

void main() {
  group('GameLogic', () {
    test('rejects out-of-bounds and occupied moves', () {
      final logic = GameLogic();

      expect(logic.makeMove(-1, 0), isFalse);
      expect(logic.makeMove(0, -1), isFalse);
      expect(logic.makeMove(GameLogic.boardSize, 0), isFalse);
      expect(logic.makeMove(0, GameLogic.boardSize), isFalse);

      expect(logic.makeMove(7, 7), isTrue);
      expect(logic.makeMove(7, 7), isFalse);
    });

    test('checkWin is safe for invalid coordinates', () {
      final logic = GameLogic();

      expect(logic.checkWin(-1, 0), isFalse);
      expect(logic.checkWin(0, -1), isFalse);
      expect(logic.checkWin(GameLogic.boardSize, 0), isFalse);
      expect(logic.checkWin(0, GameLogic.boardSize), isFalse);
    });

    test('detects a five-stone line and records the winning line', () {
      final logic = GameLogic();

      for (var col = 3; col < 8; col++) {
        expect(logic.makeMove(7, col), isTrue);
      }

      expect(logic.checkWin(7, 5), isTrue);
      expect(logic.winningLine, isNotNull);
      expect(logic.winningLine, hasLength(5));
    });

    test('undo removes the last move and restores active play', () {
      final logic = GameLogic();

      expect(logic.makeMove(0, 0), isTrue);
      logic.switchPlayer();
      expect(logic.makeMove(0, 1), isTrue);
      logic.gameActive = false;

      logic.executeUndo();

      expect(logic.board[0][1], 0);
      expect(logic.currentPlayer, 1);
      expect(logic.gameActive, isTrue);
      expect(logic.winningLine, isNull);
    });
  });
}
