import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/chess/chess_engine.dart';
import 'package:gomoku/chess/chess_piece.dart';

void main() {
  group('standard chess king safety', () {
    test('legal moves cannot expose own king to check', () {
      final board = List<List<ChessPiece?>>.generate(
        10,
        (_) => List.filled(9, null),
      );
      board[0][4] = const ChessPiece(
        id: 'b_rook',
        type: ChessPieceType.rook,
        color: ChessColor.black,
      );
      board[5][4] = const ChessPiece(
        id: 'r_rook',
        type: ChessPieceType.rook,
        color: ChessColor.red,
      );
      board[9][4] = const ChessPiece(
        id: 'r_king',
        type: ChessPieceType.king,
        color: ChessColor.red,
      );

      final pseudoMoves = ChessEngine.getPseudoLegalMovesForPiece(board, 5, 4);
      final legalMoves = ChessEngine.getLegalMoves(board, ChessColor.red);

      expect(pseudoMoves, contains(const ChessPosition(5, 3)));
      expect(
        legalMoves.any(
          (move) =>
              move.from == const ChessPosition(5, 4) &&
              move.to == const ChessPosition(5, 3),
        ),
        isFalse,
      );
    });
  });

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

    test('blind moves do not allow capturing own king', () {
      final board = List<List<ChessPiece?>>.generate(
        10,
        (_) => List.filled(9, null),
      );
      board[4][4] = const ChessPiece(
        id: 'r_rook',
        type: ChessPieceType.rook,
        color: ChessColor.red,
      );
      board[4][5] = const ChessPiece(
        id: 'r_pawn',
        type: ChessPieceType.pawn,
        color: ChessColor.red,
      );
      board[4][2] = const ChessPiece(
        id: 'r_king',
        type: ChessPieceType.king,
        color: ChessColor.red,
      );

      final blindMoves = ChessEngine.getBlindMovesForPiece(board, 4, 4);

      expect(blindMoves, contains(const ChessPosition(4, 5)));
      expect(blindMoves, isNot(contains(const ChessPosition(4, 2))));
    });

    test('blind king can move one step outside the palace', () {
      final board = List<List<ChessPiece?>>.generate(
        10,
        (_) => List.filled(9, null),
      );
      board[4][4] = const ChessPiece(
        id: 'r_king',
        type: ChessPieceType.king,
        color: ChessColor.red,
      );
      board[4][5] = const ChessPiece(
        id: 'r_pawn',
        type: ChessPieceType.pawn,
        color: ChessColor.red,
      );

      final standardMoves = ChessEngine.getPseudoLegalMovesForPiece(
        board,
        4,
        4,
        canCaptureOwn: true,
      );
      final blindMoves = ChessEngine.getBlindMovesForPiece(board, 4, 4);

      expect(standardMoves, isEmpty);
      expect(
        blindMoves,
        containsAll(const [
          ChessPosition(3, 4),
          ChessPosition(5, 4),
          ChessPosition(4, 3),
          ChessPosition(4, 5),
        ]),
      );
    });

    test('blind check detection only uses revealed pieces', () {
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
        id: 'b_king',
        type: ChessPieceType.king,
        color: ChessColor.black,
      );

      expect(
        ChessEngine.findBlindCheckedKingPosition(board, ChessColor.red),
        const ChessPosition(4, 6),
      );
      expect(
        ChessEngine.findBlindCheckedKingPosition(
          board,
          ChessColor.red,
          isHidden: (row, col) => row == 4 && col == 6,
        ),
        isNull,
      );
      expect(
        ChessEngine.findBlindCheckedKingPosition(
          board,
          ChessColor.red,
          isHidden: (row, col) => row == 4 && col == 4,
        ),
        isNull,
      );
    });

    test('blind check detection works for either attacking color', () {
      final board = List<List<ChessPiece?>>.generate(
        10,
        (_) => List.filled(9, null),
      );
      board[5][4] = const ChessPiece(
        id: 'b_rook',
        type: ChessPieceType.rook,
        color: ChessColor.black,
      );
      board[5][1] = const ChessPiece(
        id: 'r_king',
        type: ChessPieceType.king,
        color: ChessColor.red,
      );

      expect(
        ChessEngine.findBlindCheckedKingPosition(board, ChessColor.black),
        const ChessPosition(5, 1),
      );
      expect(
        ChessEngine.findBlindCheckedKingPosition(board, ChessColor.red),
        isNull,
      );
    });

    test('blind moves cannot expose own king to a revealed attack', () {
      final board = List<List<ChessPiece?>>.generate(
        10,
        (_) => List.filled(9, null),
      );
      board[4][0] = const ChessPiece(
        id: 'b_rook',
        type: ChessPieceType.rook,
        color: ChessColor.black,
      );
      board[4][2] = const ChessPiece(
        id: 'r_rook',
        type: ChessPieceType.rook,
        color: ChessColor.red,
      );
      board[4][4] = const ChessPiece(
        id: 'r_king',
        type: ChessPieceType.king,
        color: ChessColor.red,
      );

      final blindMoves = ChessEngine.getBlindMovesForPiece(board, 4, 2);

      expect(blindMoves, isNot(contains(const ChessPosition(3, 2))));
      expect(blindMoves, contains(const ChessPosition(4, 1)));
      expect(blindMoves, contains(const ChessPosition(4, 0)));
    });

    test(
      'hidden attackers do not make a blind move count as exposing check',
      () {
        final board = List<List<ChessPiece?>>.generate(
          10,
          (_) => List.filled(9, null),
        );
        board[4][0] = const ChessPiece(
          id: 'b_rook',
          type: ChessPieceType.rook,
          color: ChessColor.black,
        );
        board[4][2] = const ChessPiece(
          id: 'r_rook',
          type: ChessPieceType.rook,
          color: ChessColor.red,
        );
        board[4][4] = const ChessPiece(
          id: 'r_king',
          type: ChessPieceType.king,
          color: ChessColor.red,
        );

        final blindMoves = ChessEngine.getBlindMovesForPiece(
          board,
          4,
          2,
          isHidden: (row, col) => row == 4 && col == 0,
        );

        expect(blindMoves, contains(const ChessPosition(3, 2)));
      },
    );
  });
}
