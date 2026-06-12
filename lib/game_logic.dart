class Point {
  final int x;
  final int y;
  Point(this.x, this.y);
}

class GameLogic {
  static const int boardSize = 15;
  List<List<int>> board;
  List<Point> moveHistory;
  int currentPlayer; // 1 for black, 2 for white
  bool gameActive;
  List<Point>? winningLine;

  GameLogic()
    : board = List.generate(boardSize, (_) => List.filled(boardSize, 0)),
      moveHistory = [],
      currentPlayer = 1,
      gameActive = true,
      winningLine = null;

  void reset() {
    for (int i = 0; i < boardSize; i++) {
      for (int j = 0; j < boardSize; j++) {
        board[i][j] = 0;
      }
    }
    moveHistory.clear();
    currentPlayer = 1;
    gameActive = true;
    winningLine = null;
  }

  bool makeMove(int row, int col) {
    if (!gameActive ||
        row < 0 ||
        row >= boardSize ||
        col < 0 ||
        col >= boardSize) {
      return false;
    }
    if (board[row][col] == 0) {
      board[row][col] = currentPlayer;
      moveHistory.add(Point(row, col));
      return true;
    }
    return false;
  }

  bool checkWin(int row, int col) {
    if (row < 0 || row >= boardSize || col < 0 || col >= boardSize) {
      return false;
    }

    final player = board[row][col];
    if (player == 0) return false;

    // Directions: Horizontal, Vertical, Diagonal /, Diagonal \
    final directions = [
      [
        [0, 1],
        [0, -1],
      ],
      [
        [1, 0],
        [-1, 0],
      ],
      [
        [1, 1],
        [-1, -1],
      ],
      [
        [1, -1],
        [-1, 1],
      ],
    ];

    for (var dir in directions) {
      List<Point> line = [Point(row, col)];
      for (var d in dir) {
        int r = row + d[0];
        int c = col + d[1];
        while (r >= 0 &&
            r < boardSize &&
            c >= 0 &&
            c < boardSize &&
            board[r][c] == player) {
          line.add(Point(r, c));
          r += d[0];
          c += d[1];
        }
      }
      if (line.length >= 5) {
        line.sort((a, b) {
          if (a.x != b.x) return a.x.compareTo(b.x);
          return a.y.compareTo(b.y);
        });
        winningLine = line;
        return true;
      }
    }
    return false;
  }

  void switchPlayer() {
    currentPlayer = currentPlayer == 1 ? 2 : 1;
  }

  void executeUndo() {
    if (moveHistory.isNotEmpty) {
      final lastMove = moveHistory.removeLast();
      board[lastMove.x][lastMove.y] = 0;
      switchPlayer();
      gameActive = true;
      winningLine = null;
    }
  }
}
