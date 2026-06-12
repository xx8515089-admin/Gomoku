import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/chess/chess_engine.dart';
import 'package:gomoku/chess/chess_piece.dart';

void main() {
  group('blind chess movement support', () {
    test('pseudo moves can optionally include own pieces as captures', () {
      final board = List<List<ChessPiece?>>.generate(
        10,
        (_) => List.filled(9, null),
      );
      board[4][4] = const ChessPiece(
        id: 'r_rook',
        type: ChessPieceType.rook,
        color: ChessColor.red,
      );
      board[4][6] = const ChessPiece(
        id: 'r_pawn',
        type: ChessPieceType.pawn,
        color: ChessColor.red,
      );

      final standardMoves = ChessEngine.getPseudoLegalMovesForPiece(
        board,
        4,
        4,
      );
      final blindMoves = ChessEngine.getPseudoLegalMovesForPiece(
        board,
        4,
        4,
        canCaptureOwn: true,
      );

      expect(standardMoves, isNot(contains(const ChessPosition(4, 6))));
      expect(blindMoves, contains(const ChessPosition(4, 6)));
    });

    test('cannon can optionally capture an own piece after one screen', () {
      final board = List<List<ChessPiece?>>.generate(
        10,
        (_) => List.filled(9, null),
      );
      board[4][1] = const ChessPiece(
        id: 'r_cannon',
        type: ChessPieceType.cannon,
        color: ChessColor.red,
      );
      board[4][3] = const ChessPiece(
        id: 'b_screen',
        type: ChessPieceType.pawn,
        color: ChessColor.black,
      );
      board[4][5] = const ChessPiece(
        id: 'r_target',
        type: ChessPieceType.knight,
        color: ChessColor.red,
      );

      final standardMoves = ChessEngine.getPseudoLegalMovesForPiece(
        board,
        4,
        1,
      );
      final blindMoves = ChessEngine.getPseudoLegalMovesForPiece(
        board,
        4,
        1,
        canCaptureOwn: true,
      );

      expect(standardMoves, isNot(contains(const ChessPosition(4, 5))));
      expect(blindMoves, contains(const ChessPosition(4, 5)));
    });
  });
}
