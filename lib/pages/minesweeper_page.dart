import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:vector_math/vector_math_64.dart' as vmath;
import '../models/match_record.dart';
import '../services/match_record_store.dart';
import '../widgets/custom_toast.dart';

enum MinesweeperDifficulty { beginner, intermediate, expert }

class MinesweeperPage extends StatefulWidget {
  const MinesweeperPage({super.key});

  @override
  State<MinesweeperPage> createState() => _MinesweeperPageState();
}

class _MinesweeperPageState extends State<MinesweeperPage> {
  // Difficulty parameters
  MinesweeperDifficulty _difficulty = MinesweeperDifficulty.beginner;
  int _rows = 9;
  int _cols = 9;
  int _totalMinesCount = 10;

  // Game board state
  late List<List<bool>> _mines; // true if mine present
  late List<List<bool>> _revealed; // true if cell is revealed
  late List<List<bool>> _flagged; // true if cell is flagged
  late List<List<int>> _adjacentMinesCount; // count of adjacent mines

  // Game state
  bool _gameActive = true;
  bool _hasWon = false;
  bool _isFirstClick = true;
  int? _explodedRow;
  int? _explodedCol;

  // Timer & Flags count
  int _elapsedSeconds = 0;
  Timer? _timer;
  int _flagsCount = 0;
  int _placedMinesCount = 0;
  bool _matchRecorded = false;

  // UI state
  String _faceEmoji = '🙂';
  bool _flagMode = false;
  final TransformationController _transformationController =
      TransformationController();

  @override
  void initState() {
    super.initState();
    _initGameData();
    _transformationController.addListener(_onTransformationChanged);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _transformationController.removeListener(_onTransformationChanged);
    _transformationController.dispose();
    super.dispose();
  }

  void _onTransformationChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  // Initialize board dimensions and reset states
  void _initGameData() {
    _matchRecorded = false;
    switch (_difficulty) {
      case MinesweeperDifficulty.beginner:
        _rows = 9;
        _cols = 9;
        _totalMinesCount = 10;
        break;
      case MinesweeperDifficulty.intermediate:
        _rows = 16;
        _cols = 16;
        _totalMinesCount = 40;
        break;
      case MinesweeperDifficulty.expert:
        _rows = 16;
        _cols = 30;
        _totalMinesCount = 99;
        break;
    }

    _mines = List.generate(_rows, (_) => List.filled(_cols, false));
    _revealed = List.generate(_rows, (_) => List.filled(_cols, false));
    _flagged = List.generate(_rows, (_) => List.filled(_cols, false));
    _adjacentMinesCount = List.generate(_rows, (_) => List.filled(_cols, 0));

    _gameActive = true;
    _hasWon = false;
    _isFirstClick = true;
    _explodedRow = null;
    _explodedCol = null;
    _flagsCount = 0;
    _placedMinesCount = 0;
    _faceEmoji = '🙂';
    _elapsedSeconds = 0;
    _flagMode = false;
    _transformationController.value = Matrix4.identity();

    _timer?.cancel();
    _timer = null;
  }

  // Generate mines after the first tap to ensure 3x3 safety around (firstRow, firstCol)
  void _generateMines(int firstRow, int firstCol) {
    int minesPlaced = 0;
    final random = math.Random();

    int safeCells = 0;
    for (int r = firstRow - 1; r <= firstRow + 1; r++) {
      for (int c = firstCol - 1; c <= firstCol + 1; c++) {
        if (r >= 0 && r < _rows && c >= 0 && c < _cols) {
          safeCells++;
        }
      }
    }
    final availableCells = math.max(0, _rows * _cols - safeCells);
    final targetMineCount = math.min(_totalMinesCount, availableCells);
    _placedMinesCount = targetMineCount;

    while (minesPlaced < targetMineCount) {
      int r = random.nextInt(_rows);
      int c = random.nextInt(_cols);

      // Ensure no mine is generated within the 3x3 grid centered on first click
      if ((r - firstRow).abs() <= 1 && (c - firstCol).abs() <= 1) {
        continue;
      }

      if (!_mines[r][c]) {
        _mines[r][c] = true;
        minesPlaced++;
      }
    }
    _calculateAdjacentMinesCount();
  }

  // Pre-calculate adjacent mine counts
  void _calculateAdjacentMinesCount() {
    for (int r = 0; r < _rows; r++) {
      for (int c = 0; c < _cols; c++) {
        if (_mines[r][c]) continue;
        int count = 0;
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            int nr = r + dr;
            int nc = c + dc;
            if (nr >= 0 && nr < _rows && nc >= 0 && nc < _cols) {
              if (_mines[nr][nc]) {
                count++;
              }
            }
          }
        }
        _adjacentMinesCount[r][c] = count;
      }
    }
  }

  // Timer logic
  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !_gameActive) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_elapsedSeconds < 999) {
          _elapsedSeconds++;
        } else {
          timer.cancel();
        }
      });
    });
  }

  // Set difficulty and reload game
  void _changeDifficulty(MinesweeperDifficulty difficulty) {
    if (_difficulty == difficulty) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _difficulty = difficulty;
      _initGameData();
    });
  }

  // Toggle flag state of a cell
  void _toggleFlag(int row, int col) {
    if (!_gameActive || _revealed[row][col]) return;

    HapticFeedback.lightImpact();
    setState(() {
      _flagged[row][col] = !_flagged[row][col];
      if (_flagged[row][col]) {
        _flagsCount++;
      } else {
        _flagsCount--;
      }
    });
  }

  // BFS flood-fill reveal safe empty cells
  void _revealSafeCells(int startRow, int startCol) {
    final List<List<int>> queue = [
      [startRow, startCol],
    ];
    _revealed[startRow][startCol] = true;

    int head = 0;
    while (head < queue.length) {
      final current = queue[head++];
      final r = current[0];
      final c = current[1];

      if (_adjacentMinesCount[r][c] == 0) {
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            int nr = r + dr;
            int nc = c + dc;
            if (nr >= 0 && nr < _rows && nc >= 0 && nc < _cols) {
              if (!_revealed[nr][nc] && !_flagged[nr][nc] && !_mines[nr][nc]) {
                _revealed[nr][nc] = true;
                queue.add([nr, nc]);
              }
            }
          }
        }
      }
    }
  }

  // Count adjacent flags around a cell
  int _countAdjacentFlags(int r, int c) {
    int count = 0;
    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        int nr = r + dr;
        int nc = c + dc;
        if (nr >= 0 && nr < _rows && nc >= 0 && nc < _cols) {
          if (_flagged[nr][nc]) {
            count++;
          }
        }
      }
    }
    return count;
  }

  // Chord operation: reveal surrounding cells if surrounding flags equal cell number
  void _handleChord(int r, int c) {
    if (!_revealed[r][c] || _adjacentMinesCount[r][c] == 0) return;

    final flagsCount = _countAdjacentFlags(r, c);
    if (flagsCount != _adjacentMinesCount[r][c]) return;

    bool hitMine = false;
    List<List<int>> cellsToReveal = [];

    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        int nr = r + dr;
        int nc = c + dc;
        if (nr >= 0 && nr < _rows && nc >= 0 && nc < _cols) {
          if (!_revealed[nr][nc] && !_flagged[nr][nc]) {
            if (_mines[nr][nc]) {
              hitMine = true;
              _explodedRow = nr;
              _explodedCol = nc;
            } else {
              cellsToReveal.add([nr, nc]);
            }
          }
        }
      }
    }

    HapticFeedback.lightImpact();
    setState(() {
      if (hitMine) {
        _gameOver(false);
      } else {
        for (var cell in cellsToReveal) {
          _revealSafeCells(cell[0], cell[1]);
        }
        _checkWinCondition();
      }
    });
  }

  // Handle cell click (directly dig or flag depending on flagMode)
  void _handleCellTap(int row, int col) {
    if (!_gameActive) return;

    // Chord click if already revealed
    if (_revealed[row][col]) {
      _handleChord(row, col);
      return;
    }

    if (_flagMode) {
      _toggleFlag(row, col);
    } else {
      _digCell(row, col);
    }
  }

  void _digCell(int row, int col) {
    if (!_gameActive || _revealed[row][col] || _flagged[row][col]) return;

    setState(() {
      if (_isFirstClick) {
        _isFirstClick = false;
        _generateMines(row, col);
        _startTimer();
      }

      if (_mines[row][col]) {
        _explodedRow = row;
        _explodedCol = col;
        _gameOver(false);
      } else {
        HapticFeedback.lightImpact();
        _revealSafeCells(row, col);
        _checkWinCondition();
      }
    });
  }

  // Game over state handler
  void _gameOver(bool won) {
    _gameActive = false;
    _timer?.cancel();
    _hasWon = won;
    _recordMatch(won);
    if (won) {
      _faceEmoji = '😎';
      // Automatically flag all unflagged mines on win
      for (int r = 0; r < _rows; r++) {
        for (int c = 0; c < _cols; c++) {
          if (_mines[r][c] && !_flagged[r][c]) {
            _flagged[r][c] = true;
          }
        }
      }
      _flagsCount = _placedMinesCount;
      HapticFeedback.heavyImpact();
      CustomToast.showSuccess(context, '恭喜你！赢得了本局扫雷胜利！🏆');
    } else {
      _faceEmoji = '😵';
      HapticFeedback.vibrate();
      CustomToast.showError(context, '踩雷了！游戏结束 💣');
    }
  }

  void _recordMatch(bool won) {
    if (_matchRecorded) return;
    _matchRecorded = true;
    unawaited(
      MatchRecordStore.instance.addRecord(
        gameType: 'minesweeper',
        gameTitle: '经典扫雷',
        mode: _difficultyLabel(_difficulty),
        result: won ? MatchResult.win : MatchResult.loss,
        detail: '${_rows}x$_cols · $_placedMinesCount 雷',
        durationSeconds: _elapsedSeconds,
      ),
    );
  }

  String _difficultyLabel(MinesweeperDifficulty difficulty) {
    return switch (difficulty) {
      MinesweeperDifficulty.beginner => '初级',
      MinesweeperDifficulty.intermediate => '中级',
      MinesweeperDifficulty.expert => '高级',
    };
  }

  // Check if win condition is met (all non-mine cells are revealed)
  void _checkWinCondition() {
    int unrevealedSafeCells = 0;
    for (int r = 0; r < _rows; r++) {
      for (int c = 0; c < _cols; c++) {
        if (!_mines[r][c] && !_revealed[r][c]) {
          unrevealedSafeCells++;
        }
      }
    }
    if (unrevealedSafeCells == 0) {
      _gameOver(true);
    }
  }

  // Restart current board difficulty
  void _restartGame() {
    HapticFeedback.mediumImpact();
    setState(() {
      _initGameData();
    });
  }

  @override
  Widget build(BuildContext context) {
    final totalMines = _isFirstClick ? _totalMinesCount : _placedMinesCount;
    final remainingMines = totalMines - _flagsCount;
    final displayMines = remainingMines.clamp(-99, 999);
    final displayTime = _elapsedSeconds.clamp(0, 999);

    return Scaffold(
      backgroundColor: const Color(0xFFECEFF1),
      appBar: AppBar(
        title: const Text(
          '经典单人扫雷',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF37474F),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF37474F)),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: _showInstructionsDialog,
            tooltip: '游戏说明',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Difficulty Selector Bar
            _buildDifficultySelector(),

            const SizedBox(height: 12),

            // Scoreboard (LED indicators + Smiley)
            _buildScoreboard(displayMines, displayTime),

            const SizedBox(height: 16),

            // Board Container
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth <= 50 ||
                        constraints.maxHeight <= 50) {
                      return const SizedBox.shrink();
                    }

                    // Base cellular calculations: scale is calculated dynamically to fit
                    double scale = constraints.maxWidth / (_cols * 28.0);
                    final double scaleHeight =
                        constraints.maxHeight / (_rows * 28.0);
                    if (scale > scaleHeight) {
                      scale = scaleHeight;
                    }

                    // Cap scale to prevent overly large tiles on huge screens
                    if (scale > 1.8) scale = 1.8;
                    if (scale < 0.6) scale = 0.6;

                    final double displayCellSize = 28.0 * scale;
                    final double displayWidth = _cols * displayCellSize;
                    final double displayHeight = _rows * displayCellSize;

                    double currentScale = _transformationController.value
                        .getMaxScaleOnAxis();
                    if (currentScale <= 0) currentScale = 1.0;

                    final vmath.Vector3 translation = _transformationController
                        .value
                        .getTranslation();
                    final double tx = translation.x;
                    final double ty = translation.y;

                    final double left = -tx / currentScale;
                    final double top = -ty / currentScale;
                    final double right = (displayWidth - tx) / currentScale;
                    final double bottom = (displayHeight - ty) / currentScale;

                    final Rect visibleRect = Rect.fromLTRB(
                      left,
                      top,
                      right,
                      bottom,
                    );

                    return Center(
                      child: Container(
                        width: displayWidth,
                        height: displayHeight,
                        decoration: BoxDecoration(
                          color: const Color(0xFFB0BEC5),
                          border: Border.all(
                            color: const Color(0xFF37474F),
                            width: 3.0,
                          ), // Strong retro sharp frame
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipRect(
                          child: InteractiveViewer(
                            transformationController: _transformationController,
                            maxScale: 3.5,
                            minScale: 0.4,
                            constrained: false,
                            boundaryMargin: const EdgeInsets.all(150),
                            child: GestureDetector(
                              onTapDown: (details) {
                                if (_gameActive && !_hasWon) {
                                  setState(() {
                                    _faceEmoji = '😮';
                                  });
                                }
                              },
                              onTapCancel: () {
                                if (_gameActive && !_hasWon) {
                                  setState(() {
                                    _faceEmoji = '🙂';
                                  });
                                }
                              },
                              onTapUp: (details) {
                                if (_gameActive && !_hasWon) {
                                  setState(() {
                                    _faceEmoji = '🙂';
                                  });
                                }

                                final double x = details.localPosition.dx;
                                final double y = details.localPosition.dy;

                                final int col = (x / displayCellSize).floor();
                                final int row = (y / displayCellSize).floor();

                                if (row >= 0 &&
                                    row < _rows &&
                                    col >= 0 &&
                                    col < _cols) {
                                  _handleCellTap(row, col);
                                }
                              },
                              onSecondaryTapUp: (details) {
                                if (_gameActive && !_hasWon) {
                                  final double x = details.localPosition.dx;
                                  final double y = details.localPosition.dy;

                                  final int col = (x / displayCellSize).floor();
                                  final int row = (y / displayCellSize).floor();

                                  if (row >= 0 &&
                                      row < _rows &&
                                      col >= 0 &&
                                      col < _cols) {
                                    _toggleFlag(row, col);
                                  }
                                }
                              },
                              onLongPressStart: (details) {
                                if (_gameActive && !_hasWon) {
                                  final double x = details.localPosition.dx;
                                  final double y = details.localPosition.dy;

                                  final int col = (x / displayCellSize).floor();
                                  final int row = (y / displayCellSize).floor();

                                  if (row >= 0 &&
                                      row < _rows &&
                                      col >= 0 &&
                                      col < _cols) {
                                    _toggleFlag(row, col);
                                  }
                                }
                              },
                              child: CustomPaint(
                                size: Size(displayWidth, displayHeight),
                                painter: MinesweeperBoardPainter(
                                  mines: _mines,
                                  revealed: _revealed,
                                  flagged: _flagged,
                                  adjacentMinesCount: _adjacentMinesCount,
                                  cellSize: displayCellSize,
                                  visibleRect: visibleRect,
                                  scale: currentScale,
                                  gameActive: _gameActive,
                                  explodedRow: _explodedRow,
                                  explodedCol: _explodedCol,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Controls panel
            _buildControlsBar(),

            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  // Difficulty selection bar widgets
  Widget _buildDifficultySelector() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24.0),
      padding: const EdgeInsets.all(4.0),
      decoration: BoxDecoration(
        color: const Color(0xFFCFD8DC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _buildDiffOption(MinesweeperDifficulty.beginner, '初级 (9x9)'),
          _buildDiffOption(MinesweeperDifficulty.intermediate, '中级 (16x16)'),
          _buildDiffOption(MinesweeperDifficulty.expert, '高级 (16x30)'),
        ],
      ),
    );
  }

  Widget _buildDiffOption(MinesweeperDifficulty diff, String label) {
    final bool isSelected = _difficulty == diff;
    return Expanded(
      child: GestureDetector(
        onTap: () => _changeDifficulty(diff),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF37474F) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : const Color(0xFF546E7A),
            ),
          ),
        ),
      ),
    );
  }

  // Monospace digital led-style display for counters & Smiley in center
  Widget _buildScoreboard(int mines, int time) {
    String minesStr = mines.toString();
    if (mines >= 0) {
      minesStr = mines.toString().padLeft(3, '0');
    } else {
      // Negative flag count
      minesStr = '-${mines.abs().toString().padLeft(2, '0')}';
    }

    String timeStr = time.toString().padLeft(3, '0');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
        decoration: BoxDecoration(
          color: const Color(0xFFB0BEC5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFCFD8DC), width: 3),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Mines remaining LED
            _buildLedCounter(minesStr, Colors.redAccent, '剩余地雷'),

            // Retro Smiley Face button
            GestureDetector(
              onTap: _restartGame,
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFFECEFF1),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 4,
                      offset: const Offset(0, 3),
                    ),
                  ],
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Center(
                  child: Text(_faceEmoji, style: const TextStyle(fontSize: 28)),
                ),
              ),
            ),

            // Time elapsed LED
            _buildLedCounter(timeStr, Colors.amber.shade700, '所用时间'),
          ],
        ),
      ),
    );
  }

  Widget _buildLedCounter(String text, Color color, String label) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF1A237E), // Deep dark background
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF37474F), width: 1.5),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              letterSpacing: 2.0,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFF546E7A),
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildControlsBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 240,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: _flagMode
                        ? const Color(0xFFE74C3C)
                        : const Color(0xFF78909C),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 3,
                  ),
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    setState(() {
                      _flagMode = !_flagMode;
                    });
                  },
                  icon: Icon(
                    _flagMode
                        ? Icons.flag_rounded
                        : Icons.outlined_flag_rounded,
                  ),
                  label: Text(
                    _flagMode ? '插旗模式: 开启' : '插旗模式: 关闭',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFCFD8DC).withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCFD8DC)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFF78909C),
                  size: 18,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '提示: 直接点击方块即可翻开。开启上方【插旗模式】后，点击方块则为插旗标记。',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF546E7A),
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '电脑端快捷键: 右键直接插旗。双击已揭开的数字可快速清理周围安全区。',
            style: TextStyle(
              fontSize: 10,
              color: Color(0xFF90A4AE),
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // Info popup description
  void _showInstructionsDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            '经典扫雷规则与操作',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: const [
                Text(
                  '【游戏玩法】',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF37474F),
                  ),
                ),
                SizedBox(height: 4),
                Text('1. 避开所有地雷，找出全部安全区域即可获胜。'),
                Text('2. 翻开的数字代表该格子周围8个相邻格子中包含的地雷总数。'),
                Text('3. 第一次点击任何格子都保证绝对安全且开局展开。'),
                SizedBox(height: 12),
                Text(
                  '【操作指南】',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF37474F),
                  ),
                ),
                SizedBox(height: 4),
                Text('• 翻开方块：在【插旗模式: 关闭】下，直接点击任意未翻开的方块即可翻开。'),
                Text(
                  '• 插旗标记：开启【插旗模式】后，点击方块可插旗标记。也可以通过长按方块（手机端）或鼠标右键（电脑端）直接插旗。',
                ),
                Text('• 快速展开(Chord)：点击已翻开的数字，且它周围插旗数正好等于该数字时，会自动展开周围其他安全格。'),
                Text('• 缩放与拖动：用两根手指在屏幕上捏合可以进行放大缩小，单指拖动可以平移。'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                '我知道了',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }
}

// Canvas painter for high-performance responsive grid drawing
class MinesweeperBoardPainter extends CustomPainter {
  final List<List<bool>> mines;
  final List<List<bool>> revealed;
  final List<List<bool>> flagged;
  final List<List<int>> adjacentMinesCount;
  final double cellSize;
  final Rect visibleRect;
  final double scale;
  final bool gameActive;
  final int? explodedRow;
  final int? explodedCol;

  MinesweeperBoardPainter({
    required this.mines,
    required this.revealed,
    required this.flagged,
    required this.adjacentMinesCount,
    required this.cellSize,
    required this.visibleRect,
    required this.scale,
    required this.gameActive,
    required this.explodedRow,
    required this.explodedCol,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final int rows = mines.length;
    final int cols = mines[0].length;

    final cellPaint = Paint();
    final gridPaint = Paint()
      ..color =
          const Color(0xFF78909C) // Crisp, dark grid line color
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    // 1. Draw flat board background
    final bgPaint = Paint()..color = const Color(0xFF78909C);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, cols * cellSize, rows * cellSize),
      bgPaint,
    );

    // 2. Draw outer boundary lines (retro sharp frame around the grid)
    final outerPaint = Paint()
      ..color = const Color(0xFF37474F)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, cols * cellSize, rows * cellSize),
      outerPaint,
    );

    int startRow = 0;
    int endRow = rows - 1;
    int startCol = 0;
    int endCol = cols - 1;

    if (visibleRect.isFinite && !visibleRect.isEmpty) {
      startRow = (visibleRect.top / cellSize).floor().clamp(0, rows - 1);
      endRow = (visibleRect.bottom / cellSize).ceil().clamp(0, rows - 1);
      startCol = (visibleRect.left / cellSize).floor().clamp(0, cols - 1);
      endCol = (visibleRect.right / cellSize).ceil().clamp(0, cols - 1);
    }

    final bool drawBevel = scale >= 0.35;

    for (int r = startRow; r <= endRow; r++) {
      for (int c = startCol; c <= endCol; c++) {
        final double left = c * cellSize;
        final double top = r * cellSize;
        final rect = Rect.fromLTWH(left, top, cellSize, cellSize);

        final isRevealed = revealed[r][c];
        final isFlagged = flagged[r][c];
        final isMine = mines[r][c];

        if (!isRevealed) {
          // Exploded Mine Red Cell
          if (!gameActive && r == explodedRow && c == explodedCol) {
            cellPaint.color = Colors.red.shade400;
            canvas.drawRect(rect, cellPaint);
            _drawMineIcon(canvas, left, top, cellSize);
            canvas.drawRect(rect, gridPaint);
          }
          // Flagged Cell
          else if (isFlagged) {
            // Unrevealed background
            cellPaint.color = const Color(0xFFECEFF1);
            canvas.drawRect(rect, cellPaint);
            if (drawBevel) {
              _drawBevel(
                canvas,
                left,
                top,
                cellSize,
                2.5,
                Colors.white,
                const Color(0xFF90A4AE),
              );
            }

            // Wrong Flag (flagged cell, but actually not a mine and game over)
            if (!gameActive && !isMine) {
              _drawFlagIcon(
                canvas,
                left,
                top,
                cellSize,
                color: const Color(0xFFE74C3C),
              );
              _drawCrossOver(canvas, left, top, cellSize);
            } else {
              // Standard correct flag
              _drawFlagIcon(
                canvas,
                left,
                top,
                cellSize,
                color: const Color(0xFFE74C3C),
              );
            }
          }
          // Normal unrevealed block
          else {
            cellPaint.color = const Color(0xFFECEFF1);
            canvas.drawRect(rect, cellPaint);
            if (drawBevel) {
              _drawBevel(
                canvas,
                left,
                top,
                cellSize,
                2.5,
                Colors.white,
                const Color(0xFF90A4AE),
              );
            }

            // Game over reveal remaining mines
            if (!gameActive && isMine) {
              _drawMineIcon(canvas, left, top, cellSize);
            }
          }
        } else {
          // Revealed Safe Cell (recessed, darker grey contrast)
          cellPaint.color = const Color(0xFFCFD8DC);
          canvas.drawRect(rect, cellPaint);
          canvas.drawRect(rect, gridPaint);

          // Render mine if revealed (only happens when we debug/expose)
          if (isMine) {
            _drawMineIcon(canvas, left, top, cellSize);
          } else {
            final adjCount = adjacentMinesCount[r][c];
            if (adjCount > 0) {
              final textPainter = TextPainter(
                text: TextSpan(
                  text: '$adjCount',
                  style: TextStyle(
                    fontSize: cellSize * 0.6,
                    fontWeight: FontWeight.w900,
                    color: _getNumberColor(adjCount),
                  ),
                ),
                textDirection: TextDirection.ltr,
              );
              textPainter.layout();
              textPainter.paint(
                canvas,
                Offset(
                  left + (cellSize - textPainter.width) / 2,
                  top + (cellSize - textPainter.height) / 2,
                ),
              );
            }
          }
        }
      }
    }
  }

  // Bevel drawing helper - draws pixel-perfect 3D corners using paths
  void _drawBevel(
    Canvas canvas,
    double left,
    double top,
    double size,
    double thickness,
    Color lightColor,
    Color darkColor,
  ) {
    final lightPaint = Paint()
      ..color = lightColor
      ..style = PaintingStyle.fill;
    final darkPaint = Paint()
      ..color = darkColor
      ..style = PaintingStyle.fill;

    // Top-Left Bevel Path
    final pathLight = Path()
      ..moveTo(left, top)
      ..lineTo(left + size, top)
      ..lineTo(left + size - thickness, top + thickness)
      ..lineTo(left + thickness, top + thickness)
      ..lineTo(left + thickness, top + size - thickness)
      ..lineTo(left, top + size)
      ..close();
    canvas.drawPath(pathLight, lightPaint);

    // Bottom-Right Bevel Path
    final pathDark = Path()
      ..moveTo(left + size, top)
      ..lineTo(left + size, top + size)
      ..lineTo(left, top + size)
      ..lineTo(left + thickness, top + size - thickness)
      ..lineTo(left + size - thickness, top + size - thickness)
      ..lineTo(left + size - thickness, top + thickness)
      ..close();
    canvas.drawPath(pathDark, darkPaint);
  }

  // Standard classic vector flag
  void _drawFlagIcon(
    Canvas canvas,
    double left,
    double top,
    double size, {
    required Color color,
  }) {
    final double w = size;
    final double h = size;
    final polePaint = Paint()
      ..color = const Color(0xFF37474F)
      ..strokeWidth = size * 0.08
      ..style = PaintingStyle.stroke;

    // Flagpole
    canvas.drawLine(
      Offset(left + w * 0.35, top + h * 0.85),
      Offset(left + w * 0.35, top + h * 0.2),
      polePaint,
    );

    // Flag triangle
    final flagPath = Path()
      ..moveTo(left + w * 0.35, top + h * 0.2)
      ..lineTo(left + w * 0.78, top + h * 0.35)
      ..lineTo(left + w * 0.35, top + h * 0.5)
      ..close();

    final flagPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(flagPath, flagPaint);

    // Base support
    canvas.drawLine(
      Offset(left + w * 0.2, top + h * 0.85),
      Offset(left + w * 0.6, top + h * 0.85),
      polePaint,
    );
  }

  // Cross lines to show wrong flag guess
  void _drawCrossOver(Canvas canvas, double left, double top, double size) {
    final w = size;
    final h = size;
    final xPaint = Paint()
      ..color = const Color(0xFFE74C3C)
      ..strokeWidth = size * 0.1
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(left + w * 0.2, top + h * 0.2),
      Offset(left + w * 0.8, top + h * 0.8),
      xPaint,
    );
    canvas.drawLine(
      Offset(left + w * 0.8, top + h * 0.2),
      Offset(left + w * 0.2, top + h * 0.8),
      xPaint,
    );
  }

  // Draw 3D Spherical Mine with Spikes
  void _drawMineIcon(Canvas canvas, double left, double top, double size) {
    final double w = size;
    final double h = size;
    final center = Offset(left + w * 0.5, top + h * 0.5);
    final double radius = size * 0.26;

    final spikePaint = Paint()
      ..color = const Color(0xFF212121)
      ..strokeWidth = size * 0.08
      ..strokeCap = StrokeCap.round;

    final bodyPaint = Paint()
      ..color = const Color(0xFF212121)
      ..style = PaintingStyle.fill;

    // 8 directional spikes
    for (int i = 0; i < 8; i++) {
      double angle = i * math.pi / 4;
      double dx1 = math.cos(angle) * (radius * 0.6);
      double dy1 = math.sin(angle) * (radius * 0.6);
      double dx2 = math.cos(angle) * (radius * 1.35);
      double dy2 = math.sin(angle) * (radius * 1.35);
      canvas.drawLine(
        center + Offset(dx1, dy1),
        center + Offset(dx2, dy2),
        spikePaint,
      );
    }

    // Sphere body
    canvas.drawCircle(center, radius, bodyPaint);

    // Spherical specular highlight dot
    final highlightPaint = Paint()..color = Colors.white.withValues(alpha: 0.8);
    canvas.drawCircle(
      center + Offset(-radius * 0.35, -radius * 0.35),
      radius * 0.2,
      highlightPaint,
    );
  }

  // Classic styling colors
  Color _getNumberColor(int count) {
    switch (count) {
      case 1:
        return const Color(0xFF0D47A1); // Deep Blue
      case 2:
        return const Color(0xFF1B5E20); // Deep Green
      case 3:
        return const Color(0xFFB71C1C); // Bold Red
      case 4:
        return const Color(0xFF4A148C); // Bold Purple
      case 5:
        return const Color(0xFFE65100); // Deep Orange
      case 6:
        return const Color(0xFF006064); // Dark Teal
      case 7:
        return const Color(0xFF212121); // Charcoal Black
      case 8:
        return const Color(0xFF78909C); // Slate Blue Grey
      default:
        return const Color(0xFF546E7A);
    }
  }

  @override
  bool shouldRepaint(covariant MinesweeperBoardPainter oldDelegate) {
    return true;
  }
}
