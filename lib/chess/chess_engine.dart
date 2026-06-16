import 'dart:math';
import 'chess_piece.dart';

class ChessEngine {
  // Initialize a standard 10x9 board
  static List<List<ChessPiece?>> createInitialBoard() {
    final List<List<ChessPiece?>> board = List.generate(
      10,
      (_) => List.filled(9, null),
    );

    // --- Black Pieces (Top side, rows 0-4) ---
    board[0][0] = const ChessPiece(
      id: 'b_r1',
      type: ChessPieceType.rook,
      color: ChessColor.black,
    );
    board[0][1] = const ChessPiece(
      id: 'b_n1',
      type: ChessPieceType.knight,
      color: ChessColor.black,
    );
    board[0][2] = const ChessPiece(
      id: 'b_b1',
      type: ChessPieceType.bishop,
      color: ChessColor.black,
    );
    board[0][3] = const ChessPiece(
      id: 'b_a1',
      type: ChessPieceType.advisor,
      color: ChessColor.black,
    );
    board[0][4] = const ChessPiece(
      id: 'b_k',
      type: ChessPieceType.king,
      color: ChessColor.black,
    );
    board[0][5] = const ChessPiece(
      id: 'b_a2',
      type: ChessPieceType.advisor,
      color: ChessColor.black,
    );
    board[0][6] = const ChessPiece(
      id: 'b_b2',
      type: ChessPieceType.bishop,
      color: ChessColor.black,
    );
    board[0][7] = const ChessPiece(
      id: 'b_n2',
      type: ChessPieceType.knight,
      color: ChessColor.black,
    );
    board[0][8] = const ChessPiece(
      id: 'b_r2',
      type: ChessPieceType.rook,
      color: ChessColor.black,
    );

    board[2][1] = const ChessPiece(
      id: 'b_c1',
      type: ChessPieceType.cannon,
      color: ChessColor.black,
    );
    board[2][7] = const ChessPiece(
      id: 'b_c2',
      type: ChessPieceType.cannon,
      color: ChessColor.black,
    );

    for (int col = 0; col < 9; col += 2) {
      board[3][col] = ChessPiece(
        id: 'b_p${col ~/ 2 + 1}',
        type: ChessPieceType.pawn,
        color: ChessColor.black,
      );
    }

    // --- Red Pieces (Bottom side, rows 5-9) ---
    board[9][0] = const ChessPiece(
      id: 'r_r1',
      type: ChessPieceType.rook,
      color: ChessColor.red,
    );
    board[9][1] = const ChessPiece(
      id: 'r_n1',
      type: ChessPieceType.knight,
      color: ChessColor.red,
    );
    board[9][2] = const ChessPiece(
      id: 'r_b1',
      type: ChessPieceType.bishop,
      color: ChessColor.red,
    );
    board[9][3] = const ChessPiece(
      id: 'r_a1',
      type: ChessPieceType.advisor,
      color: ChessColor.red,
    );
    board[9][4] = const ChessPiece(
      id: 'r_k',
      type: ChessPieceType.king,
      color: ChessColor.red,
    );
    board[9][5] = const ChessPiece(
      id: 'r_a2',
      type: ChessPieceType.advisor,
      color: ChessColor.red,
    );
    board[9][6] = const ChessPiece(
      id: 'r_b2',
      type: ChessPieceType.bishop,
      color: ChessColor.red,
    );
    board[9][7] = const ChessPiece(
      id: 'r_n2',
      type: ChessPieceType.knight,
      color: ChessColor.red,
    );
    board[9][8] = const ChessPiece(
      id: 'r_r2',
      type: ChessPieceType.rook,
      color: ChessColor.red,
    );

    board[7][1] = const ChessPiece(
      id: 'r_c1',
      type: ChessPieceType.cannon,
      color: ChessColor.red,
    );
    board[7][7] = const ChessPiece(
      id: 'r_c2',
      type: ChessPieceType.cannon,
      color: ChessColor.red,
    );

    for (int col = 0; col < 9; col += 2) {
      board[6][col] = ChessPiece(
        id: 'r_p${col ~/ 2 + 1}',
        type: ChessPieceType.pawn,
        color: ChessColor.red,
      );
    }

    return board;
  }

  // Deep copy a board
  static List<List<ChessPiece?>> copyBoard(List<List<ChessPiece?>> board) {
    return List.generate(
      10,
      (r) => List.generate(9, (c) => board[r][c]?.copy()),
    );
  }

  // Generate all pseudo-legal moves for a piece at (r, c)
  static List<ChessPosition> getPseudoLegalMovesForPiece(
    List<List<ChessPiece?>> board,
    int r,
    int c, {
    bool canCaptureOwn = false,
  }) {
    final List<ChessPosition> moves = [];
    final piece = board[r][c];
    if (piece == null) return moves;

    final color = piece.color;
    final type = piece.type;

    bool isOpponentOrEmpty(int tr, int tc) {
      if (tr < 0 || tr >= 10 || tc < 0 || tc >= 9) return false;
      final targetPiece = board[tr][tc];
      return targetPiece == null || canCaptureOwn || targetPiece.color != color;
    }

    switch (type) {
      case ChessPieceType.king:
        // Move 1 step orthogonally in Palace
        final offsets = [
          [-1, 0],
          [1, 0],
          [0, -1],
          [0, 1],
        ];
        for (final offset in offsets) {
          final tr = r + offset[0];
          final tc = c + offset[1];
          // Check Palace bounds
          if (tc >= 3 && tc <= 5) {
            if (color == ChessColor.red && tr >= 7 && tr <= 9) {
              if (isOpponentOrEmpty(tr, tc)) moves.add(ChessPosition(tr, tc));
            } else if (color == ChessColor.black && tr >= 0 && tr <= 2) {
              if (isOpponentOrEmpty(tr, tc)) moves.add(ChessPosition(tr, tc));
            }
          }
        }
        // Flying General (King faces King directly on same column with no pieces in between)
        // Find other King
        int otherKingRow = -1;
        int otherKingCol = -1;
        for (int row = 0; row < 10; row++) {
          for (int col = 3; col <= 5; col++) {
            final p = board[row][col];
            if (p != null &&
                p.type == ChessPieceType.king &&
                p.color != color) {
              otherKingRow = row;
              otherKingCol = col;
              break;
            }
          }
        }
        if (otherKingCol == c) {
          // Check if there are any pieces between them
          final startRow = min(r, otherKingRow);
          final endRow = max(r, otherKingRow);
          bool hasObstacle = false;
          for (int row = startRow + 1; row < endRow; row++) {
            if (board[row][c] != null) {
              hasObstacle = true;
              break;
            }
          }
          if (!hasObstacle) {
            moves.add(ChessPosition(otherKingRow, otherKingCol));
          }
        }
        break;

      case ChessPieceType.advisor:
        // Move 1 step diagonally in Palace
        final offsets = [
          [-1, -1],
          [-1, 1],
          [1, -1],
          [1, 1],
        ];
        for (final offset in offsets) {
          final tr = r + offset[0];
          final tc = c + offset[1];
          // Check Palace bounds
          if (tc >= 3 && tc <= 5) {
            if (color == ChessColor.red && tr >= 7 && tr <= 9) {
              if (isOpponentOrEmpty(tr, tc)) moves.add(ChessPosition(tr, tc));
            } else if (color == ChessColor.black && tr >= 0 && tr <= 2) {
              if (isOpponentOrEmpty(tr, tc)) moves.add(ChessPosition(tr, tc));
            }
          }
        }
        break;

      case ChessPieceType.bishop:
        // Move 2 steps diagonally, cannot cross river, cannot be blocked (塞象眼)
        final offsets = [
          [-2, -2],
          [-2, 2],
          [2, -2],
          [2, 2],
        ];
        for (final offset in offsets) {
          final tr = r + offset[0];
          final tc = c + offset[1];

          // River boundary
          if (color == ChessColor.red && tr < 5) continue;
          if (color == ChessColor.black && tr > 4) continue;

          if (tr >= 0 && tr < 10 && tc >= 0 && tc < 9) {
            // Check eye blocking (塞象眼)
            final er = r + offset[0] ~/ 2;
            final ec = c + offset[1] ~/ 2;
            if (board[er][ec] == null) {
              if (isOpponentOrEmpty(tr, tc)) moves.add(ChessPosition(tr, tc));
            }
          }
        }
        break;

      case ChessPieceType.knight:
        // Move in L-shape, check blocking (蹩马腿)
        // Offset list format: [row_offset, col_offset, block_row_offset, block_col_offset]
        final movesOffsets = [
          [-2, -1, -1, 0], // Up-Left
          [-2, 1, -1, 0], // Up-Right
          [2, -1, 1, 0], // Down-Left
          [2, 1, 1, 0], // Down-Right
          [-1, -2, 0, -1], // Left-Up
          [1, -2, 0, -1], // Left-Down
          [-1, 2, 0, 1], // Right-Up
          [1, 2, 0, 1], // Right-Down
        ];

        for (final offset in movesOffsets) {
          final tr = r + offset[0];
          final tc = c + offset[1];
          final br = r + offset[2];
          final bc = c + offset[3];

          if (tr >= 0 && tr < 10 && tc >= 0 && tc < 9) {
            // Check if knight foot is blocked (蹩马腿)
            if (board[br][bc] == null) {
              if (isOpponentOrEmpty(tr, tc)) moves.add(ChessPosition(tr, tc));
            }
          }
        }
        break;

      case ChessPieceType.rook:
        // Move orthogonally, stop at first obstacle
        final directions = [
          [-1, 0],
          [1, 0],
          [0, -1],
          [0, 1],
        ];
        for (final dir in directions) {
          int tr = r + dir[0];
          int tc = c + dir[1];
          while (tr >= 0 && tr < 10 && tc >= 0 && tc < 9) {
            final targetPiece = board[tr][tc];
            if (targetPiece == null) {
              moves.add(ChessPosition(tr, tc));
            } else {
              if (canCaptureOwn || targetPiece.color != color) {
                moves.add(ChessPosition(tr, tc));
              }
              break; // Hit obstacle
            }
            tr += dir[0];
            tc += dir[1];
          }
        }
        break;

      case ChessPieceType.cannon:
        // Move orthogonally. Normal move: like rook. Capture move: must jump over exactly 1 piece
        final directions = [
          [-1, 0],
          [1, 0],
          [0, -1],
          [0, 1],
        ];
        for (final dir in directions) {
          int tr = r + dir[0];
          int tc = c + dir[1];
          bool hasJumped = false;
          while (tr >= 0 && tr < 10 && tc >= 0 && tc < 9) {
            final targetPiece = board[tr][tc];
            if (!hasJumped) {
              if (targetPiece == null) {
                moves.add(ChessPosition(tr, tc));
              } else {
                hasJumped = true; // First piece encountered (cannon mount)
              }
            } else {
              // Looking for capture
              if (targetPiece != null) {
                if (canCaptureOwn || targetPiece.color != color) {
                  moves.add(ChessPosition(tr, tc));
                }
                break; // Stop after first piece after mount
              }
            }
            tr += dir[0];
            tc += dir[1];
          }
        }
        break;

      case ChessPieceType.pawn:
        // Move 1 step forward. After crossing river, can also move left/right. Cannot move backward.
        if (color == ChessColor.red) {
          // Red moves up (negative row index)
          final tr = r - 1;
          if (tr >= 0) {
            if (isOpponentOrEmpty(tr, c)) moves.add(ChessPosition(tr, c));
          }
          // If crossed river (row < 5)
          if (r < 5) {
            if (c - 1 >= 0 && isOpponentOrEmpty(r, c - 1)) {
              moves.add(ChessPosition(r, c - 1));
            }
            if (c + 1 < 9 && isOpponentOrEmpty(r, c + 1)) {
              moves.add(ChessPosition(r, c + 1));
            }
          }
        } else {
          // Black moves down (positive row index)
          final tr = r + 1;
          if (tr < 10) {
            if (isOpponentOrEmpty(tr, c)) moves.add(ChessPosition(tr, c));
          }
          // If crossed river (row >= 5)
          if (r >= 5) {
            if (c - 1 >= 0 && isOpponentOrEmpty(r, c - 1)) {
              moves.add(ChessPosition(r, c - 1));
            }
            if (c + 1 < 9 && isOpponentOrEmpty(r, c + 1)) {
              moves.add(ChessPosition(r, c + 1));
            }
          }
        }
        break;
    }

    return moves;
  }

  static bool isForbiddenBlindCapture(ChessPiece piece, ChessPiece? target) {
    return target != null &&
        target.color == piece.color &&
        target.type == ChessPieceType.king;
  }

  static List<ChessPosition> getBlindMovesForPiece(
    List<List<ChessPiece?>> board,
    int r,
    int c, {
    bool Function(int row, int col)? isHidden,
    bool preventSelfCheck = true,
  }) {
    final piece = board[r][c];
    if (piece == null) return const [];

    final rawMoves = <ChessPosition>[];
    if (piece.type == ChessPieceType.king) {
      const offsets = [
        [-1, 0],
        [1, 0],
        [0, -1],
        [0, 1],
      ];
      rawMoves.addAll(
        offsets
            .map((offset) => ChessPosition(r + offset[0], c + offset[1]))
            .where((move) {
              if (move.row < 0 ||
                  move.row >= 10 ||
                  move.col < 0 ||
                  move.col >= 9) {
                return false;
              }
              final target = board[move.row][move.col];
              return !isForbiddenBlindCapture(piece, target);
            }),
      );
    } else {
      rawMoves.addAll(
        getPseudoLegalMovesForPiece(board, r, c, canCaptureOwn: true).where((
          move,
        ) {
          final target = board[move.row][move.col];
          return !isForbiddenBlindCapture(piece, target);
        }),
      );
    }

    if (!preventSelfCheck) {
      return rawMoves;
    }

    return rawMoves.where((move) {
      final target = board[move.row][move.col];
      if (target != null &&
          target.color != piece.color &&
          target.type == ChessPieceType.king) {
        return true;
      }
      return !wouldLeaveBlindKingInCheck(
        board,
        ChessPosition(r, c),
        move,
        piece.color,
        isHidden: isHidden,
      );
    }).toList();
  }

  static bool wouldLeaveBlindKingInCheck(
    List<List<ChessPiece?>> board,
    ChessPosition from,
    ChessPosition to,
    ChessColor movingColor, {
    bool Function(int row, int col)? isHidden,
  }) {
    final movingPiece = board[from.row][from.col];
    if (movingPiece == null) return false;

    final simulatedBoard = copyBoard(board);
    simulatedBoard[to.row][to.col] = movingPiece;
    simulatedBoard[from.row][from.col] = null;
    final originalHidden = isHidden ?? (_, _) => false;
    bool simulatedHidden(int row, int col) {
      if ((row == from.row && col == from.col) ||
          (row == to.row && col == to.col)) {
        return false;
      }
      return originalHidden(row, col);
    }

    final opponentColor = movingColor == ChessColor.red
        ? ChessColor.black
        : ChessColor.red;

    return findBlindCheckedKingPosition(
          simulatedBoard,
          opponentColor,
          isHidden: simulatedHidden,
        ) !=
        null;
  }

  static ChessPosition? findBlindCheckedKingPosition(
    List<List<ChessPiece?>> board,
    ChessColor attackingColor, {
    bool Function(int row, int col)? isHidden,
  }) {
    final defendingColor = attackingColor == ChessColor.red
        ? ChessColor.black
        : ChessColor.red;
    final isPieceHidden = isHidden ?? (_, _) => false;

    ChessPosition? kingPosition;
    for (var row = 0; row < 10; row++) {
      for (var col = 0; col < 9; col++) {
        if (isPieceHidden(row, col)) continue;
        final piece = board[row][col];
        if (piece != null &&
            piece.type == ChessPieceType.king &&
            piece.color == defendingColor) {
          kingPosition = ChessPosition(row, col);
          break;
        }
      }
      if (kingPosition != null) break;
    }
    if (kingPosition == null) return null;

    for (var row = 0; row < 10; row++) {
      for (var col = 0; col < 9; col++) {
        if (isPieceHidden(row, col)) continue;
        final piece = board[row][col];
        if (piece == null || piece.color != attackingColor) continue;
        final moves = getBlindMovesForPiece(
          board,
          row,
          col,
          isHidden: isHidden,
          preventSelfCheck: false,
        );
        if (moves.contains(kingPosition)) {
          return kingPosition;
        }
      }
    }
    return null;
  }

  // Check if the King of a specific color is under attack
  static bool isKingInCheck(ChessColor color, List<List<ChessPiece?>> board) {
    // Find King's position
    int kr = -1;
    int kc = -1;
    for (int r = 0; r < 10; r++) {
      for (int c = 3; c <= 5; c++) {
        final p = board[r][c];
        if (p != null && p.type == ChessPieceType.king && p.color == color) {
          kr = r;
          kc = c;
          break;
        }
      }
      if (kr != -1) {
        break;
      }
    }

    if (kr == -1) {
      return false; // King captured (or not on board in custom test)
    }

    // 1. Check orthogonal lines (Rooks, Cannons, Flying General)
    final directions = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ];
    for (final dir in directions) {
      int tr = kr + dir[0];
      int tc = kc + dir[1];
      int obstacleCount = 0;
      while (tr >= 0 && tr < 10 && tc >= 0 && tc < 9) {
        final p = board[tr][tc];
        if (p != null) {
          if (obstacleCount == 0) {
            // First obstacle
            if (p.color != color) {
              if (p.type == ChessPieceType.rook ||
                  p.type == ChessPieceType.king) {
                // Opponent Rook or King faces ours
                return true;
              }
            }
            obstacleCount++;
          } else if (obstacleCount == 1) {
            // Second obstacle
            if (p.color != color && p.type == ChessPieceType.cannon) {
              return true;
            }
            break; // Stop looking along this direction
          }
        }
        tr += dir[0];
        tc += dir[1];
      }
    }

    // 2. Check Knights (tr, tc is the opponent Knight position, br, bc is the blocking spot)
    final knightOffsets = [
      [
        -2,
        -1,
        -1,
        -1,
      ], // Knight is at (kr - 2, kc - 1). Blocking spot is (kr - 1, kc - 1)
      [
        -2,
        1,
        -1,
        1,
      ], // Knight is at (kr - 2, kc + 1). Blocking spot is (kr - 1, kc + 1)
      [
        2,
        -1,
        1,
        -1,
      ], // Knight is at (kr + 2, kc - 1). Blocking spot is (kr + 1, kc - 1)
      [
        2,
        1,
        1,
        1,
      ], // Knight is at (kr + 2, kc + 1). Blocking spot is (kr + 1, kc + 1)
      [
        -1,
        -2,
        -1,
        -1,
      ], // Knight is at (kr - 1, kc - 2). Blocking spot is (kr - 1, kc - 1)
      [
        1,
        -2,
        1,
        -1,
      ], // Knight is at (kr + 1, kc - 2). Blocking spot is (kr + 1, kc - 1)
      [
        -1,
        2,
        -1,
        1,
      ], // Knight is at (kr - 1, kc + 2). Blocking spot is (kr - 1, kc + 1)
      [
        1,
        2,
        1,
        1,
      ], // Knight is at (kr + 1, kc + 2). Blocking spot is (kr + 1, kc + 1)
    ];
    for (final offset in knightOffsets) {
      final tr = kr + offset[0];
      final tc = kc + offset[1];
      final br = kr + offset[2];
      final bc = kc + offset[3];

      if (tr >= 0 && tr < 10 && tc >= 0 && tc < 9) {
        final p = board[tr][tc];
        if (p != null && p.color != color && p.type == ChessPieceType.knight) {
          // Check if knight is blocked
          if (board[br][bc] == null) {
            return true;
          }
        }
      }
    }

    // 3. Check Pawns
    if (color == ChessColor.red) {
      // Opponent is Black. Black pawns attack moving down or sideways
      final checkCoords = [
        [kr - 1, kc],
        [kr, kc - 1],
        [kr, kc + 1],
      ];
      for (final coord in checkCoords) {
        final r = coord[0];
        final c = coord[1];
        if (r >= 0 && r < 10 && c >= 0 && c < 9) {
          final p = board[r][c];
          if (p != null &&
              p.color == ChessColor.black &&
              p.type == ChessPieceType.pawn) {
            return true;
          }
        }
      }
    } else {
      // Opponent is Red. Red pawns attack moving up or sideways
      final checkCoords = [
        [kr + 1, kc],
        [kr, kc - 1],
        [kr, kc + 1],
      ];
      for (final coord in checkCoords) {
        final r = coord[0];
        final c = coord[1];
        if (r >= 0 && r < 10 && c >= 0 && c < 9) {
          final p = board[r][c];
          if (p != null &&
              p.color == ChessColor.red &&
              p.type == ChessPieceType.pawn) {
            return true;
          }
        }
      }
    }

    return false;
  }

  // Get all strictly legal moves for a color (moves that do not leave one's King in check)
  static List<ChessMove> getLegalMoves(
    List<List<ChessPiece?>> board,
    ChessColor color,
  ) {
    final List<ChessMove> legalMoves = [];

    for (int r = 0; r < 10; r++) {
      for (int c = 0; c < 9; c++) {
        final piece = board[r][c];
        if (piece == null || piece.color != color) continue;

        final pseudoMoves = getPseudoLegalMovesForPiece(board, r, c);
        for (final target in pseudoMoves) {
          // Simulate the move
          final simulatedBoard = copyBoard(board);
          final captured = simulatedBoard[target.row][target.col];
          simulatedBoard[target.row][target.col] = simulatedBoard[r][c];
          simulatedBoard[r][c] = null;

          // Check if King is in check after the move
          if (!isKingInCheck(color, simulatedBoard)) {
            legalMoves.add(
              ChessMove(
                from: ChessPosition(r, c),
                to: target,
                piece: piece,
                capturedPiece: captured,
              ),
            );
          }
        }
      }
    }

    return legalMoves;
  }

  // --- AI ENGINE IMPLEMENTATION ---

  // Base piece values for heuristic evaluation
  static int getPieceBaseValue(ChessPieceType type) {
    switch (type) {
      case ChessPieceType.king:
        return 10000;
      case ChessPieceType.advisor:
        return 200;
      case ChessPieceType.bishop:
        return 200;
      case ChessPieceType.knight:
        return 400;
      case ChessPieceType.rook:
        return 900;
      case ChessPieceType.cannon:
        return 450;
      case ChessPieceType.pawn:
        return 30;
    }
  }

  // Position evaluation tables from Red's perspective (Red home is row 9, Black home is row 0)
  // For Black evaluation, we flip the row index (9 - row)
  static final List<List<int>> pawnPosTable = [
    [0, 3, 6, 9, 12, 9, 6, 3, 0], // Row 0 (Opponent back rank)
    [90, 90, 110, 120, 120, 120, 110, 90, 90], // Row 1
    [70, 90, 100, 110, 110, 110, 100, 90, 70], // Row 2
    [50, 70, 80, 90, 90, 90, 80, 70, 50], // Row 3
    [30, 50, 60, 70, 70, 70, 60, 50, 30], // Row 4 (River crossed)
    [0, 0, 0, 0, 0, 0, 0, 0, 0], // Row 5 (River boundary)
    [0, 0, 0, 0, 0, 0, 0, 0, 0], // Row 6
    [0, 0, 0, 0, 0, 0, 0, 0, 0], // Row 7
    [0, 0, 0, 0, 0, 0, 0, 0, 0], // Row 8
    [0, 0, 0, 0, 0, 0, 0, 0, 0], // Row 9 (Home rank)
  ];

  static final List<List<int>> knightPosTable = [
    [-5, 5, 10, 15, 10, 15, 10, 5, -5],
    [5, 10, 15, 25, 20, 25, 15, 10, 5],
    [10, 15, 20, 30, 25, 30, 20, 15, 10],
    [10, 15, 20, 25, 20, 25, 20, 15, 10],
    [5, 10, 15, 20, 15, 20, 15, 10, 5],
    [0, 5, 10, 15, 10, 15, 10, 5, 0],
    [0, 0, 5, 10, 10, 10, 5, 0, 0],
    [-5, 0, 5, 5, 5, 5, 5, 0, -5],
    [-5, -5, 0, 5, 0, 5, 0, -5, -5],
    [-10, -5, -5, -5, -5, -5, -5, -5, -10],
  ];

  static final List<List<int>> cannonPosTable = [
    [0, 3, 6, 10, 12, 10, 6, 3, 0],
    [5, 10, 10, 15, 15, 15, 10, 10, 5],
    [5, 10, 10, 12, 12, 12, 10, 10, 5],
    [0, 5, 5, 10, 10, 10, 5, 5, 0],
    [-2, 2, 2, 5, 5, 5, 2, 2, -2],
    [-5, 0, 0, 0, 5, 0, 0, 0, -5],
    [-5, 0, 0, 0, 0, 0, 0, 0, -5],
    [-5, 5, 0, 5, 0, 5, 0, 5, -5],
    [-5, 0, 0, 0, 0, 0, 0, 0, -5],
    [-5, -5, 0, 0, 0, 0, 0, -5, -5],
  ];

  static final List<List<int>> rookPosTable = [
    [10, 15, 15, 20, 25, 20, 15, 15, 10],
    [15, 20, 20, 25, 30, 25, 20, 20, 15],
    [10, 15, 15, 20, 25, 20, 15, 15, 10],
    [10, 15, 15, 20, 25, 20, 15, 15, 10],
    [5, 10, 10, 15, 20, 15, 10, 10, 5],
    [5, 10, 10, 15, 20, 15, 10, 10, 5],
    [0, 5, 5, 10, 15, 10, 5, 5, 0],
    [-5, 0, 0, 5, 10, 5, 0, 0, -5],
    [-5, 0, 0, 0, 5, 0, 0, 0, -5],
    [-5, -5, 0, 0, 0, 0, 0, -5, -5],
  ];

  // Evaluate the board configuration static score
  static int evaluateBoard(List<List<ChessPiece?>> board, ChessColor turn) {
    int redScore = 0;
    int blackScore = 0;

    for (int r = 0; r < 10; r++) {
      for (int c = 0; c < 9; c++) {
        final p = board[r][c];
        if (p == null) continue;

        final baseVal = getPieceBaseValue(p.type);
        int posScore = 0;

        if (p.color == ChessColor.red) {
          // Red perspective: row index is normal
          switch (p.type) {
            case ChessPieceType.pawn:
              posScore = pawnPosTable[r][c];
              break;
            case ChessPieceType.knight:
              posScore = knightPosTable[r][c];
              break;
            case ChessPieceType.cannon:
              posScore = cannonPosTable[r][c];
              break;
            case ChessPieceType.rook:
              posScore = rookPosTable[r][c];
              break;
            default:
              break;
          }
          redScore += baseVal + posScore;
        } else {
          // Black perspective: row index is flipped (9 - r), col index is normal
          final flippedRow = 9 - r;
          switch (p.type) {
            case ChessPieceType.pawn:
              posScore = pawnPosTable[flippedRow][c];
              break;
            case ChessPieceType.knight:
              posScore = knightPosTable[flippedRow][c];
              break;
            case ChessPieceType.cannon:
              posScore = cannonPosTable[flippedRow][c];
              break;
            case ChessPieceType.rook:
              posScore = rookPosTable[flippedRow][c];
              break;
            default:
              break;
          }
          blackScore += baseVal + posScore;
        }
      }
    }

    return turn == ChessColor.red
        ? (redScore - blackScore)
        : (blackScore - redScore);
  }

  // Sort moves to optimize alpha-beta pruning (MVV-LVA)
  static List<ChessMove> sortMoves(List<ChessMove> moves) {
    moves.sort((a, b) {
      int scoreA = 0;
      int scoreB = 0;

      if (a.capturedPiece != null) {
        scoreA =
            10 * getPieceBaseValue(a.capturedPiece!.type) -
            getPieceBaseValue(a.piece.type);
      }
      if (b.capturedPiece != null) {
        scoreB =
            10 * getPieceBaseValue(b.capturedPiece!.type) -
            getPieceBaseValue(b.piece.type);
      }

      // Add a slight preference for pawns advancing or pieces moving from positional tables
      return scoreB.compareTo(scoreA);
    });
    return moves;
  }

  // Alpha-Beta Minimax Search
  static int _alphaBeta(
    List<List<ChessPiece?>> board,
    int depth,
    int alpha,
    int beta,
    bool isMaximizing,
    ChessColor aiColor,
  ) {
    final activeColor = isMaximizing
        ? aiColor
        : (aiColor == ChessColor.red ? ChessColor.black : ChessColor.red);
    final legalMoves = getLegalMoves(board, activeColor);

    // Terminal nodes
    if (legalMoves.isEmpty) {
      if (isKingInCheck(activeColor, board)) {
        // Checkmate: losing side gets a massive penalty
        return isMaximizing ? -20000 - depth : 20000 + depth;
      } else {
        // Stalemate: in Chinese Chess, stalemate is a loss for the stalemated player
        return isMaximizing ? -20000 - depth : 20000 + depth;
      }
    }

    if (depth == 0) {
      return evaluateBoard(board, aiColor);
    }

    final sortedMoves = sortMoves(legalMoves);

    if (isMaximizing) {
      int maxEval = -99999999;
      for (final move in sortedMoves) {
        // Simulate
        final temp = board[move.to.row][move.to.col];
        board[move.to.row][move.to.col] = board[move.from.row][move.from.col];
        board[move.from.row][move.from.col] = null;

        final eval = _alphaBeta(board, depth - 1, alpha, beta, false, aiColor);

        // Undo
        board[move.from.row][move.from.col] = board[move.to.row][move.to.col];
        board[move.to.row][move.to.col] = temp;

        maxEval = max(maxEval, eval);
        alpha = max(alpha, eval);
        if (beta <= alpha) {
          break; // Beta cutoff
        }
      }
      return maxEval;
    } else {
      int minEval = 99999999;
      for (final move in sortedMoves) {
        // Simulate
        final temp = board[move.to.row][move.to.col];
        board[move.to.row][move.to.col] = board[move.from.row][move.from.col];
        board[move.from.row][move.from.col] = null;

        final eval = _alphaBeta(board, depth - 1, alpha, beta, true, aiColor);

        // Undo
        board[move.from.row][move.from.col] = board[move.to.row][move.to.col];
        board[move.to.row][move.to.col] = temp;

        minEval = min(minEval, eval);
        beta = min(beta, eval);
        if (beta <= alpha) {
          break; // Alpha cutoff
        }
      }
      return minEval;
    }
  }

  // Find the best move for AI
  static ChessMove? findBestMove(
    List<List<ChessPiece?>> board,
    ChessColor aiColor,
    int difficulty,
  ) {
    int searchDepth = 2; // Default Medium
    if (difficulty == 1) {
      searchDepth = 1; // Easy
    } else if (difficulty == 3) {
      searchDepth = 3; // Hard
    }

    final legalMoves = getLegalMoves(board, aiColor);
    if (legalMoves.isEmpty) return null;

    final sortedMoves = sortMoves(legalMoves);

    // If it's easy and we have random chances, let's add a bit of randomness
    if (difficulty == 1 && sortedMoves.length > 1) {
      // Pick a random move with 30% chance, otherwise pick a decent move
      final rand = Random();
      if (rand.nextDouble() < 0.3) {
        return sortedMoves[rand.nextInt(sortedMoves.length)];
      }
    }

    ChessMove? bestMove;
    int bestValue = -99999999;

    // Create a mutable copy of the board to perform in-place simulation/undo
    final tempBoard = copyBoard(board);

    for (final move in sortedMoves) {
      // Simulate
      final temp = tempBoard[move.to.row][move.to.col];
      tempBoard[move.to.row][move.to.col] =
          tempBoard[move.from.row][move.from.col];
      tempBoard[move.from.row][move.from.col] = null;

      final value = _alphaBeta(
        tempBoard,
        searchDepth - 1,
        -99999999,
        99999999,
        false,
        aiColor,
      );

      // Undo
      tempBoard[move.from.row][move.from.col] =
          tempBoard[move.to.row][move.to.col];
      tempBoard[move.to.row][move.to.col] = temp;

      if (value > bestValue) {
        bestValue = value;
        bestMove = move;
      }
    }

    return bestMove;
  }

  // Identify the checkmate technique (杀法)
  static String getCheckmateType(
    List<List<ChessPiece?>> board,
    ChessColor winningColor,
  ) {
    // 1. Find losing King position
    final losingColor = winningColor == ChessColor.red
        ? ChessColor.black
        : ChessColor.red;
    int kr = -1;
    int kc = -1;
    for (int r = 0; r < 10; r++) {
      for (int c = 3; c <= 5; c++) {
        final p = board[r][c];
        if (p != null &&
            p.type == ChessPieceType.king &&
            p.color == losingColor) {
          kr = r;
          kc = c;
          break;
        }
      }
      if (kr != -1) break;
    }
    if (kr == -1) return '绝杀无解';

    // 2. Identify all checking pieces
    final List<ChessPosition> checkingPos = [];
    for (int r = 0; r < 10; r++) {
      for (int c = 0; c < 9; c++) {
        final p = board[r][c];
        if (p != null && p.color == winningColor) {
          final pseudoMoves = getPseudoLegalMovesForPiece(board, r, c);
          if (pseudoMoves.any((pos) => pos.row == kr && pos.col == kc)) {
            checkingPos.add(ChessPosition(r, c));
          }
        }
      }
    }

    if (checkingPos.isEmpty) return '困毙'; // Stalemate

    // Get the types of checking pieces
    final types = checkingPos
        .map((pos) => board[pos.row][pos.col]!.type)
        .toList();
    final positions = checkingPos;

    // Check 1: 白脸将 (Flying General checkmate)
    if (types.contains(ChessPieceType.king)) {
      return '白脸将';
    }

    // Check 2: 重炮 (Double Cannons)
    // If a Cannon is checking and the mount is another Cannon of the same color
    for (final pos in positions) {
      final p = board[pos.row][pos.col]!;
      if (p.type == ChessPieceType.cannon) {
        // Find the mount
        final dirR = (kr - pos.row).sign;
        final dirC = (kc - pos.col).sign;
        int tr = pos.row + dirR;
        int tc = pos.col + dirC;
        ChessPiece? mount;
        while (tr != kr || tc != kc) {
          if (board[tr][tc] != null) {
            mount = board[tr][tc];
            break;
          }
          tr += dirR;
          tc += dirC;
        }
        if (mount != null &&
            mount.type == ChessPieceType.cannon &&
            mount.color == winningColor) {
          return '重炮';
        }
      }
    }

    // Check 3: 马后炮 (Knight-backed Cannon)
    // If a Cannon is checking and the mount is a Knight of the same color
    for (final pos in positions) {
      final p = board[pos.row][pos.col]!;
      if (p.type == ChessPieceType.cannon) {
        final dirR = (kr - pos.row).sign;
        final dirC = (kc - pos.col).sign;
        int tr = pos.row + dirR;
        int tc = pos.col + dirC;
        ChessPiece? mount;
        while (tr != kr || tc != kc) {
          if (board[tr][tc] != null) {
            mount = board[tr][tc];
            break;
          }
          tr += dirR;
          tc += dirC;
        }
        if (mount != null &&
            mount.type == ChessPieceType.knight &&
            mount.color == winningColor) {
          return '马后炮';
        }
      }
    }

    // Check 4: 双车错 (Double Rooks)
    // If we have Rook checking and there is another Rook of winningColor on board
    if (types.contains(ChessPieceType.rook)) {
      // Find if there is another Rook of winningColor
      int rookCount = 0;
      for (int r = 0; r < 10; r++) {
        for (int c = 0; c < 9; c++) {
          final p = board[r][c];
          if (p != null &&
              p.type == ChessPieceType.rook &&
              p.color == winningColor) {
            rookCount++;
          }
        }
      }
      if (rookCount >= 2) {
        return '双车错';
      }
    }

    // Check 5: 卧槽马 (Crouching Tiger Knight)
    // Knight at (2,2)/(2,6) (losing is Black) or (7,2)/(7,6) (losing is Red)
    for (final pos in positions) {
      final p = board[pos.row][pos.col]!;
      if (p.type == ChessPieceType.knight) {
        if (losingColor == ChessColor.black) {
          if ((pos.row == 2 && pos.col == 2) ||
              (pos.row == 2 && pos.col == 6)) {
            return '卧槽马';
          }
        } else {
          if ((pos.row == 7 && pos.col == 2) ||
              (pos.row == 7 && pos.col == 6)) {
            return '卧槽马';
          }
        }
      }
    }

    // Check 6: 挂角马 (Corner Knight)
    // Knight at (2,3)/(2,5) (losing is Black) or (7,3)/(7,5) (losing is Red)
    for (final pos in positions) {
      final p = board[pos.row][pos.col]!;
      if (p.type == ChessPieceType.knight) {
        if (losingColor == ChessColor.black) {
          if ((pos.row == 2 && pos.col == 3) ||
              (pos.row == 2 && pos.col == 5)) {
            return '挂角马';
          }
        } else {
          if ((pos.row == 7 && pos.col == 3) ||
              (pos.row == 7 && pos.col == 5)) {
            return '挂角马';
          }
        }
      }
    }

    // Check 7: 钓鱼马 (Fishing Knight)
    // Knight is at (2,2)/(2,6)/(1,2)/(1,6) (losing is Black) or (7,2)/(7,6)/(8,2)/(8,6) (losing is Red)
    // and checks or restricts King.
    bool hasFishingKnight = false;
    for (int r = 0; r < 10; r++) {
      for (int c = 0; c < 9; c++) {
        final p = board[r][c];
        if (p != null &&
            p.type == ChessPieceType.knight &&
            p.color == winningColor) {
          if (losingColor == ChessColor.black) {
            if ((r == 2 && c == 2) ||
                (r == 2 && c == 6) ||
                (r == 1 && c == 2) ||
                (r == 1 && c == 6)) {
              hasFishingKnight = true;
            }
          } else {
            if ((r == 7 && c == 2) ||
                (r == 7 && c == 6) ||
                (r == 8 && c == 2) ||
                (r == 8 && c == 6)) {
              hasFishingKnight = true;
            }
          }
        }
      }
    }
    if (hasFishingKnight &&
        (types.contains(ChessPieceType.rook) ||
            types.contains(ChessPieceType.cannon) ||
            types.contains(ChessPieceType.pawn))) {
      return '钓鱼马';
    }

    // Check 8: 铁门栓 (Iron Gate Bolt)
    // Rook checks on central file (col 4) and is supported by Cannon or Pawn, and King is blocked by own advisors
    for (final pos in positions) {
      final p = board[pos.row][pos.col]!;
      if (p.type == ChessPieceType.rook && pos.col == 4) {
        // Check if supported by a Cannon or Pawn of winningColor
        bool isSupported = false;
        for (int r = 0; r < 10; r++) {
          final supportPiece = board[r][4];
          if (supportPiece != null &&
              supportPiece.color == winningColor &&
              r != pos.row) {
            if (supportPiece.type == ChessPieceType.cannon ||
                supportPiece.type == ChessPieceType.pawn) {
              isSupported = true;
              break;
            }
          }
        }
        if (isSupported) {
          return '铁门栓';
        }
      }
    }

    // Check 9: 闷杀 / 闷宫 (Smothered Mate)
    // If the King is blocked by its own pieces in the Palace
    final List<ChessPosition> palaceMoves = [];
    final offsets = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ];
    for (final offset in offsets) {
      final tr = kr + offset[0];
      final tc = kc + offset[1];
      if (tc >= 3 && tc <= 5) {
        if (losingColor == ChessColor.red && tr >= 7 && tr <= 9) {
          palaceMoves.add(ChessPosition(tr, tc));
        }
        if (losingColor == ChessColor.black && tr >= 0 && tr <= 2) {
          palaceMoves.add(ChessPosition(tr, tc));
        }
      }
    }
    bool allPalaceBlockedByFriendly = true;
    for (final pm in palaceMoves) {
      final occupant = board[pm.row][pm.col];
      if (occupant == null || occupant.color != losingColor) {
        allPalaceBlockedByFriendly = false;
        break;
      }
    }
    if (allPalaceBlockedByFriendly &&
        (types.contains(ChessPieceType.cannon) ||
            types.contains(ChessPieceType.knight))) {
      return '闷杀';
    }

    // Check 10: 夹车炮 (Sandwich Cannon)
    if (types.contains(ChessPieceType.cannon) &&
        types.contains(ChessPieceType.rook)) {
      return '夹车炮';
    }

    // Check 11: 五步臣 / 兵/卒绝杀
    if (types.contains(ChessPieceType.pawn)) {
      return '兵卒绝杀';
    }

    return '绝杀无解';
  }

  // Generate standard Chinese Chess notation for a move
  static String getMoveNotation(
    List<List<ChessPiece?>> board,
    ChessPosition from,
    ChessPosition to,
  ) {
    final piece = board[from.row][from.col];
    if (piece == null) return '';

    final isRed = piece.color == ChessColor.red;
    final pieceChar = piece.displayName;

    final List<String> chineseNums = [
      '零',
      '一',
      '二',
      '三',
      '四',
      '五',
      '六',
      '七',
      '八',
      '九',
    ];
    final List<String> arabicNums = [
      '0',
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
    ];

    // 1. From File
    String fromFileStr;
    if (isRed) {
      final file = 9 - from.col;
      fromFileStr = file >= 1 && file <= 9 ? chineseNums[file] : '';
    } else {
      final file = from.col + 1;
      fromFileStr = file >= 1 && file <= 9 ? arabicNums[file] : '';
    }

    // 2. Move Type
    String moveType;
    if (to.row == from.row) {
      moveType = '平';
    } else if (isRed) {
      moveType = to.row < from.row ? '进' : '退';
    } else {
      moveType = to.row > from.row ? '进' : '退';
    }

    // 3. To File / Distance
    String toOrDistStr = '';
    final isDiagonal =
        piece.type == ChessPieceType.knight ||
        piece.type == ChessPieceType.bishop ||
        piece.type == ChessPieceType.advisor;

    if (moveType == '平' || isDiagonal) {
      // Use target file
      if (isRed) {
        final file = 9 - to.col;
        toOrDistStr = file >= 1 && file <= 9 ? chineseNums[file] : '';
      } else {
        final file = to.col + 1;
        toOrDistStr = file >= 1 && file <= 9 ? arabicNums[file] : '';
      }
    } else {
      // Straight move - use distance
      final dist = (to.row - from.row).abs();
      if (isRed) {
        toOrDistStr = dist >= 1 && dist <= 9 ? chineseNums[dist] : '';
      } else {
        toOrDistStr = dist >= 1 && dist <= 9 ? arabicNums[dist] : '';
      }
    }

    return '$pieceChar$fromFileStr$moveType$toOrDistStr';
  }
}
