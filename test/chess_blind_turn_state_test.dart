import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/chess/blind_chess_turn.dart';
import 'package:gomoku/chess/chess_piece.dart';

void main() {
  group('BlindChessTurnState', () {
    test('first player receives the color they flip first', () {
      final afterFlip = const BlindChessTurnState().assignFromFlip(
        ChessColor.black,
      );

      expect(afterFlip.colorForPlayer(1), ChessColor.black);
      expect(afterFlip.colorForPlayer(2), ChessColor.red);
      expect(afterFlip.activeColor, ChessColor.black);

      final nextTurn = afterFlip.advance();
      expect(nextTurn.activePlayer, 2);
      expect(nextTurn.activeColor, ChessColor.red);
    });

    test('second player receives the color they flip if they act first', () {
      final secondPlayerTurn = const BlindChessTurnState().advance();
      final afterFlip = secondPlayerTurn.assignFromFlip(ChessColor.red);

      expect(afterFlip.colorForPlayer(1), ChessColor.black);
      expect(afterFlip.colorForPlayer(2), ChessColor.red);
      expect(afterFlip.activeColor, ChessColor.red);
    });

    test('later flips do not change assigned colors', () {
      final assigned = const BlindChessTurnState()
          .assignFromFlip(ChessColor.red)
          .advance();
      final afterLaterFlip = assigned.assignFromFlip(ChessColor.black);

      expect(afterLaterFlip.colorForPlayer(1), ChessColor.red);
      expect(afterLaterFlip.colorForPlayer(2), ChessColor.black);
      expect(afterLaterFlip.activePlayer, 2);
    });
  });
}
