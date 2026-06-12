import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:vector_math/vector_math_64.dart' as vmath;
import '../models/match_record.dart';
import '../services/match_record_store.dart';
import '../widgets/custom_toast.dart';

class TwoPlayerMinesweeperPage extends StatefulWidget {
  const TwoPlayerMinesweeperPage({super.key});

  @override
  State<TwoPlayerMinesweeperPage> createState() =>
      _TwoPlayerMinesweeperPageState();
}

class _TwoPlayerMinesweeperPageState extends State<TwoPlayerMinesweeperPage> {
  bool _isPlaying = false;

  // Settings
  int _gameDurationMinutes = 10; // -1 means unlimited
  int _turnDurationSeconds = 15;
  int _mineCount = 1500;
  final int _rows = 96;
  final int _cols = 96;

  @override
  Widget build(BuildContext context) {
    if (!_isPlaying) {
      return TwoPlayerMinesweeperSetup(
        onStartGame: (gameMinutes, turnSeconds, mines) {
          setState(() {
            _gameDurationMinutes = gameMinutes;
            _turnDurationSeconds = turnSeconds;
            _mineCount = mines;
            _isPlaying = true;
          });
        },
        rows: _rows,
        cols: _cols,
      );
    } else {
      return TwoPlayerMinesweeperGame(
        gameDurationMinutes: _gameDurationMinutes,
        turnDurationSeconds: _turnDurationSeconds,
        mineCount: _mineCount,
        rows: _rows,
        cols: _cols,
        onExit: () {
          setState(() {
            _isPlaying = false;
          });
        },
      );
    }
  }
}

// ==========================================
// 1. GAME SETUP / SETTINGS VIEW
// ==========================================
class TwoPlayerMinesweeperSetup extends StatefulWidget {
  final Function(int gameMinutes, int turnSeconds, int mines) onStartGame;
  final int rows;
  final int cols;

  const TwoPlayerMinesweeperSetup({
    super.key,
    required this.onStartGame,
    required this.rows,
    required this.cols,
  });

  @override
  State<TwoPlayerMinesweeperSetup> createState() =>
      _TwoPlayerMinesweeperSetupState();
}

class _TwoPlayerMinesweeperSetupState extends State<TwoPlayerMinesweeperSetup> {
  int _selectedGameMinutes = 10; // 3, 5, 10, 15, -1 (unlimited)
  int _selectedTurnSeconds = 15; // 10, 15, 30, 60
  int _selectedMines = 1500; // 1000, 1500, 1800, 2000

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF14171E),
      appBar: AppBar(
        title: const Text(
          '两人排雷对战',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 22,
            letterSpacing: 1.2,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          // Background glowing decorations
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE74C3C).withValues(alpha: 0.15),
                    blurRadius: 80,
                    spreadRadius: 80,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            right: -50,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF3498DB).withValues(alpha: 0.15),
                    blurRadius: 90,
                    spreadRadius: 90,
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 550),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Dual logo header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFE74C3C,
                              ).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(
                                  0xFFE74C3C,
                                ).withValues(alpha: 0.5),
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.flag_rounded,
                              color: Color(0xFFE74C3C),
                              size: 36,
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16.0),
                            child: Text(
                              'VS',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                color: Colors.grey,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF3498DB,
                              ).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(
                                  0xFF3498DB,
                                ).withValues(alpha: 0.5),
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.flag_rounded,
                              color: Color(0xFF3498DB),
                              size: 36,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        '双人排雷对战系统',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '在 96x96 的巨幅地图上，用智慧和策略战胜对手！',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF90A4AE),
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Settings Panel Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E222B).withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.1),
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '对战参数设定',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const Divider(height: 24, color: Colors.white12),

                            // Map size indicator
                            _buildSettingInfoRow(
                              '地图大小',
                              '${widget.rows} × ${widget.cols} (${widget.rows * widget.cols}格)',
                            ),
                            const SizedBox(height: 20),

                            // Game Duration
                            const Text(
                              '游戏总时长',
                              style: TextStyle(
                                fontSize: 14,
                                color: Color(0xFF90A4AE),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _buildChoiceChip<int>(
                                  '3 分钟',
                                  3,
                                  _selectedGameMinutes,
                                  (val) => setState(
                                    () => _selectedGameMinutes = val,
                                  ),
                                ),
                                _buildChoiceChip<int>(
                                  '5 分钟',
                                  5,
                                  _selectedGameMinutes,
                                  (val) => setState(
                                    () => _selectedGameMinutes = val,
                                  ),
                                ),
                                _buildChoiceChip<int>(
                                  '10 分钟',
                                  10,
                                  _selectedGameMinutes,
                                  (val) => setState(
                                    () => _selectedGameMinutes = val,
                                  ),
                                ),
                                _buildChoiceChip<int>(
                                  '15 分钟',
                                  15,
                                  _selectedGameMinutes,
                                  (val) => setState(
                                    () => _selectedGameMinutes = val,
                                  ),
                                ),
                                _buildChoiceChip<int>(
                                  '无限制',
                                  -1,
                                  _selectedGameMinutes,
                                  (val) => setState(
                                    () => _selectedGameMinutes = val,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // Turn Duration
                            const Text(
                              '每回合行动时长',
                              style: TextStyle(
                                fontSize: 14,
                                color: Color(0xFF90A4AE),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _buildChoiceChip<int>(
                                  '10 秒',
                                  10,
                                  _selectedTurnSeconds,
                                  (val) => setState(
                                    () => _selectedTurnSeconds = val,
                                  ),
                                ),
                                _buildChoiceChip<int>(
                                  '15 秒',
                                  15,
                                  _selectedTurnSeconds,
                                  (val) => setState(
                                    () => _selectedTurnSeconds = val,
                                  ),
                                ),
                                _buildChoiceChip<int>(
                                  '30 秒',
                                  30,
                                  _selectedTurnSeconds,
                                  (val) => setState(
                                    () => _selectedTurnSeconds = val,
                                  ),
                                ),
                                _buildChoiceChip<int>(
                                  '60 秒',
                                  60,
                                  _selectedTurnSeconds,
                                  (val) => setState(
                                    () => _selectedTurnSeconds = val,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // Mine count
                            const Text(
                              '雷区地雷数',
                              style: TextStyle(
                                fontSize: 14,
                                color: Color(0xFF90A4AE),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _buildChoiceChip<int>(
                                  '1000 颗',
                                  1000,
                                  _selectedMines,
                                  (val) => setState(() => _selectedMines = val),
                                ),
                                _buildChoiceChip<int>(
                                  '1500 颗',
                                  1500,
                                  _selectedMines,
                                  (val) => setState(() => _selectedMines = val),
                                ),
                                _buildChoiceChip<int>(
                                  '1800 颗',
                                  1800,
                                  _selectedMines,
                                  (val) => setState(() => _selectedMines = val),
                                ),
                                _buildChoiceChip<int>(
                                  '2000 颗',
                                  2000,
                                  _selectedMines,
                                  (val) => setState(() => _selectedMines = val),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Game Rules Card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E222B).withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.05),
                            width: 1.0,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.gavel_rounded,
                                  color: Colors.amber,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  '对战规则说明',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildRuleItem(
                              '🚩 插旗是雷：',
                              '标记正确 +1 分并保留行动权；标记错误 -1 分，该格翻开并换手机会。',
                            ),
                            const SizedBox(height: 8),
                            _buildRuleItem(
                              '💣 直接挖开：',
                              '点击空白格子正常展开，回合结束换手；若挖到雷，-1 分，雷格翻开并换手。',
                            ),
                            const SizedBox(height: 8),
                            _buildRuleItem(
                              '⏳ 行动时间：',
                              '在回合行动时限内未操作，将自动判定超时并强制换手给对手。',
                            ),
                            const SizedBox(height: 8),
                            _buildRuleItem(
                              '🏆 胜负条件：',
                              '地雷扫完或总时间归零时结算分高者胜；任何一方可点击“认输”认负。',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Start Battle Button
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.heavyImpact();
                          widget.onStartGame(
                            _selectedGameMinutes,
                            _selectedTurnSeconds,
                            _selectedMines,
                          );
                        },
                        child: Container(
                          height: 56,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFE74C3C), Color(0xFFE67E22)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFFE74C3C,
                                ).withValues(alpha: 0.4),
                                blurRadius: 15,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Text(
                              '开始巅峰对决',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFF90A4AE),
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildChoiceChip<T>(
    String label,
    T value,
    T groupValue,
    Function(T) onTap,
  ) {
    final bool isSelected = value == groupValue;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap(value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE74C3C) : const Color(0xFF2C323E),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFFE74C3C) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : const Color(0xFF90A4AE),
          ),
        ),
      ),
    );
  }

  Widget _buildRuleItem(String prefix, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          prefix,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        Expanded(
          child: Text(
            desc,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF90A4AE),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

// ==========================================
// 2. GAMEPLAY BOARD & STATE VIEW
// ==========================================
class TwoPlayerMinesweeperGame extends StatefulWidget {
  final int gameDurationMinutes;
  final int turnDurationSeconds;
  final int mineCount;
  final int rows;
  final int cols;
  final VoidCallback onExit;

  const TwoPlayerMinesweeperGame({
    super.key,
    required this.gameDurationMinutes,
    required this.turnDurationSeconds,
    required this.mineCount,
    required this.rows,
    required this.cols,
    required this.onExit,
  });

  @override
  State<TwoPlayerMinesweeperGame> createState() =>
      _TwoPlayerMinesweeperGameState();
}

class _TwoPlayerMinesweeperGameState extends State<TwoPlayerMinesweeperGame> {
  // Game board states
  late List<List<bool>> _mines; // true if mine is present
  late List<List<bool>> _revealed; // true if revealed
  late List<List<int>> _flaggedBy; // 0: none, 1: Player 1, 2: Player 2
  late List<List<int>> _adjacentCount; // adjacent mines count

  // Game flow states
  bool _gameActive = true;
  bool _isFirstClick = true;
  int _activePlayer = 1; // 1: Player A (Red), 2: Player B (Blue)
  int _scoreP1 = 0;
  int _scoreP2 = 0;
  int _flaggedMinesCount = 0;
  int _placedMineCount = 0;
  int? _explodedRow;
  int? _explodedCol;

  // Timers
  Timer? _gameTimer;
  int _totalSecondsRemaining = 600; // Total game timer
  int _turnSecondsRemaining = 15; // Active turn timer
  bool _matchRecorded = false;

  // Controls UI
  bool _isFlagMode = false; // Toggle between Dig (false) and Flag (true)
  final TransformationController _transformationController =
      TransformationController();

  // Floating score popups
  final List<FloatingEffect> _floatingEffects = [];

  @override
  void initState() {
    super.initState();
    _initBoard();
    _startTimers();
    _transformationController.addListener(_onTransformationChanged);
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _notificationTimer?.cancel();
    _transformationController.removeListener(_onTransformationChanged);
    _transformationController.dispose();
    super.dispose();
  }

  void _onTransformationChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _initBoard() {
    _matchRecorded = false;
    _mines = List.generate(widget.rows, (_) => List.filled(widget.cols, false));
    _revealed = List.generate(
      widget.rows,
      (_) => List.filled(widget.cols, false),
    );
    _flaggedBy = List.generate(widget.rows, (_) => List.filled(widget.cols, 0));
    _adjacentCount = List.generate(
      widget.rows,
      (_) => List.filled(widget.cols, 0),
    );

    _gameActive = true;
    _isFirstClick = true;
    _activePlayer = 1;
    _scoreP1 = 0;
    _scoreP2 = 0;
    _flaggedMinesCount = 0;
    _placedMineCount = 0;
    _explodedRow = null;
    _explodedCol = null;
    _floatingEffects.clear();

    _totalSecondsRemaining = widget.gameDurationMinutes > 0
        ? widget.gameDurationMinutes * 60
        : 0; // if -1, counts up from 0
    _turnSecondsRemaining = widget.turnDurationSeconds;
    _transformationController.value = Matrix4.identity();
  }

  void _generateMines(int firstRow, int firstCol) {
    int minesPlaced = 0;
    final random = math.Random();

    int safeCells = 0;
    for (int r = firstRow - 1; r <= firstRow + 1; r++) {
      for (int c = firstCol - 1; c <= firstCol + 1; c++) {
        if (r >= 0 && r < widget.rows && c >= 0 && c < widget.cols) {
          safeCells++;
        }
      }
    }
    final availableCells = math.max(0, widget.rows * widget.cols - safeCells);
    final targetMineCount = math.min(widget.mineCount, availableCells);
    _placedMineCount = targetMineCount;

    while (minesPlaced < targetMineCount) {
      int r = random.nextInt(widget.rows);
      int c = random.nextInt(widget.cols);

      // 3x3 safe zone centered at the first click
      if ((r - firstRow).abs() <= 1 && (c - firstCol).abs() <= 1) {
        continue;
      }

      if (!_mines[r][c]) {
        _mines[r][c] = true;
        minesPlaced++;
      }
    }

    // Calculate adjacent mine counts
    for (int r = 0; r < widget.rows; r++) {
      for (int c = 0; c < widget.cols; c++) {
        if (_mines[r][c]) continue;
        int count = 0;
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            int nr = r + dr;
            int nc = c + dc;
            if (nr >= 0 && nr < widget.rows && nc >= 0 && nc < widget.cols) {
              if (_mines[nr][nc]) {
                count++;
              }
            }
          }
        }
        _adjacentCount[r][c] = count;
      }
    }
  }

  void _startTimers() {
    _gameTimer?.cancel();
    _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !_gameActive) {
        timer.cancel();
        return;
      }

      setState(() {
        // 1. Handle overall game timer
        if (widget.gameDurationMinutes > 0) {
          if (_totalSecondsRemaining > 0) {
            _totalSecondsRemaining--;
          } else {
            _endGame(reason: '时间到，总时长结束！');
          }
        } else {
          // Unlimited counts up
          _totalSecondsRemaining++;
        }

        // 2. Handle turn timer
        if (_turnSecondsRemaining > 1) {
          _turnSecondsRemaining--;
        } else {
          // Timeout! Switch turn.
          HapticFeedback.vibrate();
          _showTurnSplashNotification(
            '玩家${_activePlayer == 1 ? '甲' : '乙'} 超时换手！',
          );
          _switchTurn();
        }
      });
    });
  }

  void _switchTurn() {
    setState(() {
      _activePlayer = _activePlayer == 1 ? 2 : 1;
      _turnSecondsRemaining = widget.turnDurationSeconds;
    });
  }

  // Visual text animation helper
  void _addFloatingEffect(int row, int col, String text, Color color) {
    setState(() {
      _floatingEffects.add(
        FloatingEffect(
          row: row,
          col: col,
          text: text,
          color: color,
          createdAt: DateTime.now(),
        ),
      );
    });
    // Remove after 1.2s
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) {
        setState(() {
          _floatingEffects.removeWhere(
            (e) =>
                DateTime.now().difference(e.createdAt).inMilliseconds >= 1200,
          );
        });
      }
    });
  }

  // Splash screen message when turn changes
  String _turnNotificationMsg = '';
  Timer? _notificationTimer;
  void _showTurnSplashNotification(String message) {
    setState(() {
      _turnNotificationMsg = message;
    });
    _notificationTimer?.cancel();
    _notificationTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() {
          _turnNotificationMsg = '';
        });
      }
    });
  }

  // Action: Dig Cell
  void _digCell(int r, int c) {
    if (!_gameActive || _revealed[r][c] || _flaggedBy[r][c] != 0) return;

    if (_isFirstClick) {
      _isFirstClick = false;
      _generateMines(r, c);
    }

    setState(() {
      if (_mines[r][c]) {
        // Hit Mine! Direct Loss!
        HapticFeedback.vibrate();
        _explodedRow = r;
        _explodedCol = c;
        _revealed[r][c] = true;

        final opponent = _activePlayer == 1 ? 2 : 1;
        CustomToast.showError(
          context,
          '玩家${_activePlayer == 1 ? '甲' : '乙'} 踩雷引爆！游戏结束 💣',
        );
        _endGame(
          reason: '玩家${_activePlayer == 1 ? '甲' : '乙'} 触雷，直接落败！',
          winnerForce: opponent,
        );
      } else {
        // Safe Cell!
        HapticFeedback.lightImpact();
        _revealSafeCells(r, c);
        _checkWinCondition();
        _switchTurn();
      }
    });
  }

  // Action: Flag Cell (to mark as a mine)
  void _toggleFlag(int r, int c) {
    if (!_gameActive || _revealed[r][c] || _flaggedBy[r][c] != 0) return;

    if (_isFirstClick) {
      // First click cannot be flag, must be a safe dig to open board
      CustomToast.showError(context, '首个动作必须挖开以生成安全的开局空间！');
      return;
    }

    setState(() {
      if (_mines[r][c]) {
        // Correct Flag!
        // Player gets 1 point. Cell remains flagged. Player keeps turn!
        HapticFeedback.heavyImpact();
        _flaggedBy[r][c] = _activePlayer;
        _flaggedMinesCount++;

        if (_activePlayer == 1) {
          _scoreP1++;
          _addFloatingEffect(r, c, '+1 分', const Color(0xFFECF0F1));
        } else {
          _scoreP2++;
          _addFloatingEffect(r, c, '+1 分', const Color(0xFFECF0F1));
        }

        CustomToast.showSuccess(
          context,
          '玩家${_activePlayer == 1 ? '甲' : '乙'} 成功排雷！+1分 🚩 (继续行动)',
        );
        // Reset turn timer since they continue their turn
        _turnSecondsRemaining = widget.turnDurationSeconds;
        _checkWinCondition();
      } else {
        // Incorrect Flag!
        // Player loses 1 point. Cell is revealed as safe (showing count or expanding). Turn switches!
        HapticFeedback.vibrate();
        if (_activePlayer == 1) {
          _scoreP1 = math.max(0, _scoreP1 - 1);
          _addFloatingEffect(r, c, '-1 分', const Color(0xFFFF4B4B));
        } else {
          _scoreP2 = math.max(0, _scoreP2 - 1);
          _addFloatingEffect(r, c, '-1 分', const Color(0xFF3385FF));
        }

        CustomToast.showError(context, '标记错误！不是地雷。-1分 ❌');
        _revealSafeCells(r, c);
        _checkWinCondition();
        _switchTurn();
      }
    });
  }

  // Flood-fill for safe cells (standard BFS)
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

      // If the cell has 0 adjacent mines, expand its neighbors
      if (_adjacentCount[r][c] == 0) {
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            int nr = r + dr;
            int nc = c + dc;
            if (nr >= 0 && nr < widget.rows && nc >= 0 && nc < widget.cols) {
              // Ensure we don't reveal mines, and only reveal unrevealed cells that are not flagged
              if (!_revealed[nr][nc] &&
                  _flaggedBy[nr][nc] == 0 &&
                  !_mines[nr][nc]) {
                _revealed[nr][nc] = true;
                queue.add([nr, nc]);
              }
            }
          }
        }
      }
    }
  }

  // Quick chord expansion: double click/tap on number
  void _handleChord(int r, int c) {
    if (!_revealed[r][c] || _adjacentCount[r][c] == 0) return;

    // Count adjacent flags
    int flagsCount = 0;
    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        int nr = r + dr;
        int nc = c + dc;
        if (nr >= 0 && nr < widget.rows && nc >= 0 && nc < widget.cols) {
          if (_flaggedBy[nr][nc] != 0) {
            flagsCount++;
          }
        }
      }
    }

    if (flagsCount != _adjacentCount[r][c]) {
      CustomToast.showError(context, '标记的雷数与数字不符，无法使用快速展开！');
      return;
    }

    // Reveal all unflagged surrounding cells
    bool hitMine = false;
    List<List<int>> cellsToReveal = [];

    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        int nr = r + dr;
        int nc = c + dc;
        if (nr >= 0 && nr < widget.rows && nc >= 0 && nc < widget.cols) {
          if (!_revealed[nr][nc] && _flaggedBy[nr][nc] == 0) {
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

    setState(() {
      if (hitMine) {
        // Exploded! Direct Loss!
        HapticFeedback.vibrate();
        _revealed[_explodedRow!][_explodedCol!] = true;

        final opponent = _activePlayer == 1 ? 2 : 1;
        CustomToast.showError(
          context,
          '玩家${_activePlayer == 1 ? '甲' : '乙'} 快速展开踩雷引爆！游戏结束 💣',
        );
        _endGame(
          reason: '玩家${_activePlayer == 1 ? '甲' : '乙'} 快速展开触雷，直接落败！',
          winnerForce: opponent,
        );
      } else {
        HapticFeedback.lightImpact();
        for (var cell in cellsToReveal) {
          _revealSafeCells(cell[0], cell[1]);
        }
        _checkWinCondition();
        _switchTurn();
      }
    });
  }

  // General tap dispatcher
  void _handleCellTap(int row, int col) {
    if (!_gameActive) return;

    if (_revealed[row][col]) {
      // If already revealed and has numbers, try chord action
      _handleChord(row, col);
      return;
    }

    if (_isFlagMode) {
      _toggleFlag(row, col);
    } else {
      _digCell(row, col);
    }
  }

  // Count remaining hidden safe cells or unflagged mines to check game completion
  void _checkWinCondition() {
    int unrevealedSafeCells = 0;
    int unflaggedMines = 0;

    for (int r = 0; r < widget.rows; r++) {
      for (int c = 0; c < widget.cols; c++) {
        if (_mines[r][c]) {
          if (_flaggedBy[r][c] == 0) {
            unflaggedMines++;
          }
        } else {
          if (!_revealed[r][c]) {
            unrevealedSafeCells++;
          }
        }
      }
    }

    // Win if all mines correctly found, or all safe cells are revealed
    if (unflaggedMines == 0 || unrevealedSafeCells == 0) {
      _endGame(reason: '所有地雷已被排除或全部安全格已翻开！');
    }
  }

  void _recordMatch(int winner, String reason) {
    if (_matchRecorded) return;
    _matchRecorded = true;
    final elapsedSeconds = widget.gameDurationMinutes > 0
        ? widget.gameDurationMinutes * 60 - _totalSecondsRemaining
        : null;
    final result = winner == 0 ? MatchResult.draw : MatchResult.completed;
    final winnerText = switch (winner) {
      1 => '玩家甲胜利',
      2 => '玩家乙胜利',
      _ => '双方平局',
    };

    unawaited(
      MatchRecordStore.instance.addRecord(
        gameType: 'minesweeper',
        gameTitle: '双人扫雷',
        mode: '同屏双人',
        result: result,
        detail: '$winnerText · $reason',
        durationSeconds: elapsedSeconds,
      ),
    );
  }

  void _endGame({required String reason, int? winnerForce}) {
    setState(() {
      _gameActive = false;
      _gameTimer?.cancel();
    });

    int winner = 0; // 0: Draw, 1: Player A, 2: Player B
    if (winnerForce != null) {
      winner = winnerForce;
    } else {
      if (_scoreP1 > _scoreP2) {
        winner = 1;
      } else if (_scoreP2 > _scoreP1) {
        winner = 2;
      }
    }

    _recordMatch(winner, reason);

    // Render winner modal
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final textP1Style = TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: winner == 1 ? const Color(0xFFFF4B4B) : Colors.white70,
        );
        final textP2Style = TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: winner == 2 ? const Color(0xFF3385FF) : Colors.white70,
        );

        String winText = '握手言和，平局！🤝';
        Color winColor = Colors.amber;
        if (winner == 1) {
          winText = '🏆 玩家甲 (Player A) 荣获胜利！';
          winColor = const Color(0xFFE74C3C);
        } else if (winner == 2) {
          winText = '🏆 玩家乙 (Player B) 荣获胜利！';
          winColor = const Color(0xFF3498DB);
        }

        return AlertDialog(
          backgroundColor: const Color(0xFF1E222B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: winColor.withValues(alpha: 0.5), width: 2),
          ),
          title: const Text(
            '战局结算',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
              fontSize: 20,
            ),
            textAlign: TextAlign.center,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                winText,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: winColor,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                '结束原因: $reason',
                style: const TextStyle(fontSize: 12, color: Color(0xFF90A4AE)),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              // Scores
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 16,
                  horizontal: 24,
                ),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Text('玩家甲', style: textP1Style),
                        const SizedBox(height: 6),
                        Text(
                          '$_scoreP1 分',
                          style: textP1Style.copyWith(fontSize: 22),
                        ),
                      ],
                    ),
                    const Text(
                      'VS',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    Column(
                      children: [
                        Text('玩家乙', style: textP2Style),
                        const SizedBox(height: 6),
                        Text(
                          '$_scoreP2 分',
                          style: textP2Style.copyWith(fontSize: 22),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actionsPadding: const EdgeInsets.only(
            bottom: 20,
            left: 16,
            right: 16,
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2C323E),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                widget.onExit();
              },
              child: const Text('返回大厅'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: winColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                setState(() {
                  _initBoard();
                  _startTimers();
                });
              },
              child: const Text('再来一局'),
            ),
          ],
        );
      },
    );
  }

  void _showConcedeConfirmDialog() {
    if (!_gameActive) return;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E222B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            '放弃对决',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: Text(
            '确定要认输吗？\n当前行动玩家：玩家${_activePlayer == 1 ? '甲' : '乙'}。认输后对手将直接获胜！',
            style: const TextStyle(color: Color(0xFF90A4AE)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('继续战斗', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE74C3C),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                // Opponent wins
                _endGame(
                  reason: '玩家${_activePlayer == 1 ? '甲' : '乙'} 认输。',
                  winnerForce: _activePlayer == 1 ? 2 : 1,
                );
              },
              child: const Text('确定认输', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  String _formatTime(int totalSeconds) {
    if (widget.gameDurationMinutes < 0) {
      // Counts up
      final int m = totalSeconds ~/ 60;
      final int s = totalSeconds % 60;
      return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    } else {
      // Counts down
      final int m = totalSeconds ~/ 60;
      final int s = totalSeconds % 60;
      return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final int totalMines = _isFirstClick ? widget.mineCount : _placedMineCount;
    final int remainingMines = totalMines - _flaggedMinesCount;

    return Scaffold(
      backgroundColor: const Color(0xFF14171E),
      body: SafeArea(
        child: Column(
          children: [
            // HUD Top Panel
            _buildHudPanel(remainingMines),

            // Main Arena
            Expanded(
              child: Stack(
                children: [
                  // Board Container
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.0,
                      vertical: 4.0,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth <= 50 ||
                            constraints.maxHeight <= 50) {
                          return const SizedBox.shrink();
                        }

                        // Grid rendering sizing
                        double scale =
                            constraints.maxWidth / (widget.cols * 28.0);
                        final double scaleHeight =
                            constraints.maxHeight / (widget.rows * 28.0);
                        if (scale > scaleHeight) {
                          scale = scaleHeight;
                        }

                        // Zoom boundaries: 96x96 requires a lot of zoom range
                        if (scale > 2.0) scale = 2.0;
                        if (scale < 0.2) scale = 0.2;

                        final double displayCellSize = 28.0 * scale;
                        final double displayWidth =
                            widget.cols * displayCellSize;
                        final double displayHeight =
                            widget.rows * displayCellSize;

                        double currentScale = _transformationController.value
                            .getMaxScaleOnAxis();
                        if (currentScale <= 0) currentScale = 1.0;

                        final vmath.Vector3 translation =
                            _transformationController.value.getTranslation();
                        final double tx = translation.x;
                        final double ty = translation.y;

                        final double left = -tx / currentScale;
                        final double top = -ty / currentScale;
                        final double right = (displayWidth - tx) / currentScale;
                        final double bottom =
                            (displayHeight - ty) / currentScale;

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
                              color: const Color(0xFF2C323E),
                              border: Border.all(
                                color: Colors.white10,
                                width: 2.0,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black38,
                                  blurRadius: 16,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipRect(
                              child: InteractiveViewer(
                                transformationController:
                                    _transformationController,
                                maxScale: 4.5,
                                minScale: 0.15,
                                constrained: false,
                                boundaryMargin: const EdgeInsets.all(500),
                                child: GestureDetector(
                                  onTapUp: (details) {
                                    final double x = details.localPosition.dx;
                                    final double y = details.localPosition.dy;

                                    final int col = (x / displayCellSize)
                                        .floor();
                                    final int row = (y / displayCellSize)
                                        .floor();

                                    if (row >= 0 &&
                                        row < widget.rows &&
                                        col >= 0 &&
                                        col < widget.cols) {
                                      _handleCellTap(row, col);
                                    }
                                  },
                                  onSecondaryTapUp: (details) {
                                    // Right click directly flags
                                    final double x = details.localPosition.dx;
                                    final double y = details.localPosition.dy;

                                    final int col = (x / displayCellSize)
                                        .floor();
                                    final int row = (y / displayCellSize)
                                        .floor();

                                    if (row >= 0 &&
                                        row < widget.rows &&
                                        col >= 0 &&
                                        col < widget.cols) {
                                      _toggleFlag(row, col);
                                    }
                                  },
                                  onLongPressStart: (details) {
                                    // Long press directly flags (mobile)
                                    final double x = details.localPosition.dx;
                                    final double y = details.localPosition.dy;

                                    final int col = (x / displayCellSize)
                                        .floor();
                                    final int row = (y / displayCellSize)
                                        .floor();

                                    if (row >= 0 &&
                                        row < widget.rows &&
                                        col >= 0 &&
                                        col < widget.cols) {
                                      _toggleFlag(row, col);
                                    }
                                  },
                                  child: Stack(
                                    children: [
                                      CustomPaint(
                                        size: Size(displayWidth, displayHeight),
                                        painter: TwoPlayerMinesweeperPainter(
                                          mines: _mines,
                                          revealed: _revealed,
                                          flaggedBy: _flaggedBy,
                                          adjacentMinesCount: _adjacentCount,
                                          cellSize: displayCellSize,
                                          visibleRect: visibleRect,
                                          scale: currentScale,
                                          gameActive: _gameActive,
                                          explodedRow: _explodedRow,
                                          explodedCol: _explodedCol,
                                        ),
                                      ),
                                      // Render floating score indicators on top of canvas
                                      ..._floatingEffects.map((effect) {
                                        final double topPos =
                                            effect.row * displayCellSize;
                                        final double leftPos =
                                            effect.col * displayCellSize;
                                        return Positioned(
                                          top: topPos - 12,
                                          left: leftPos,
                                          child: FloatingTextWidget(
                                            effect: effect,
                                          ),
                                        );
                                      }),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // Giant turn alert splash text
                  if (_turnNotificationMsg.isNotEmpty)
                    IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.amber.withValues(alpha: 0.5),
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            _turnNotificationMsg,
                            style: const TextStyle(
                              color: Colors.amber,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Controls panel at bottom
            _buildControlsBar(),
          ],
        ),
      ),
    );
  }

  // HUD panel showing game timer, mine counts, and both players' dashboard
  Widget _buildHudPanel(int remainingMines) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E222B),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: Column(
        children: [
          // Middle timer and mines count HUD row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Mines counter
              Row(
                children: [
                  const Icon(
                    Icons.brightness_7_rounded,
                    color: Colors.amber,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '剩余雷: $remainingMines',
                    style: const TextStyle(
                      color: Colors.amber,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),

              // Game Title / Mode
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.flash_on_rounded,
                      color: Colors.redAccent,
                      size: 14,
                    ),
                    SizedBox(width: 4),
                    Text(
                      '对决模式 96x96',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              // Game timer
              Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    color: Colors.greenAccent,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _formatTime(_totalSecondsRemaining),
                    style: const TextStyle(
                      color: Colors.greenAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Double player scorecards
          Row(
            children: [
              // Player 1 (Red) Card
              Expanded(
                child: _buildPlayerCard(
                  name: '玩家甲 (Player A)',
                  score: _scoreP1,
                  isActive: _activePlayer == 1,
                  color: const Color(0xFFE74C3C),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE74C3C), Color(0xFFC0392B)],
                  ),
                  turnTimeLeft: _turnSecondsRemaining,
                  totalTurnTime: widget.turnDurationSeconds,
                ),
              ),
              const SizedBox(width: 12),
              // Player 2 (Blue) Card
              Expanded(
                child: _buildPlayerCard(
                  name: '玩家乙 (Player B)',
                  score: _scoreP2,
                  isActive: _activePlayer == 2,
                  color: const Color(0xFF3498DB),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF3498DB), Color(0xFF2980B9)],
                  ),
                  turnTimeLeft: _turnSecondsRemaining,
                  totalTurnTime: widget.turnDurationSeconds,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerCard({
    required String name,
    required int score,
    required bool isActive,
    required Color color,
    required Gradient gradient,
    required int turnTimeLeft,
    required int totalTurnTime,
  }) {
    // Turn countdown progress percentage
    final double progress = totalTurnTime > 0
        ? (turnTimeLeft / totalTurnTime)
        : 1.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isActive
            ? color.withValues(alpha: 0.12)
            : const Color(0xFF2C323E).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? color : Colors.transparent,
          width: 2.0,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.25),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          // Radial turn countdown spinner (only visible for active player)
          if (isActive)
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 3,
                    backgroundColor: color.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      turnTimeLeft <= 3 ? Colors.amberAccent : color,
                    ),
                  ),
                ),
                Text(
                  '$turnTimeLeft',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: turnTimeLeft <= 3
                        ? Colors.amberAccent
                        : Colors.white,
                  ),
                ),
              ],
            )
          else
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
              child: const Icon(Icons.person, color: Colors.grey, size: 18),
            ),
          const SizedBox(width: 10),

          // Player name and score
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isActive ? FontWeight.w900 : FontWeight.normal,
                    color: isActive ? Colors.white : const Color(0xFF90A4AE),
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.flag, color: color, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      '$score 分',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isActive
                            ? Colors.white
                            : const Color(0xFFECEFF1),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Active indicator dot
          if (isActive)
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                boxShadow: [
                  BoxShadow(color: color, blurRadius: 4, spreadRadius: 1),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildControlsBar() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E222B),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Action Switcher: Dig (Shovel) vs Flag
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF2C323E),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                // Dig Button
                _buildActionToggleButton(
                  icon: Icons.explore_rounded,
                  label: '挖开',
                  isSelected: !_isFlagMode,
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    setState(() {
                      _isFlagMode = false;
                    });
                  },
                ),
                const SizedBox(width: 4),
                // Flag Button
                _buildActionToggleButton(
                  icon: Icons.flag_rounded,
                  label: '排雷',
                  isSelected: _isFlagMode,
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    setState(() {
                      _isFlagMode = true;
                    });
                  },
                ),
              ],
            ),
          ),

          // Utility buttons
          Row(
            children: [
              // Surrender button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(
                    0xFFC0392B,
                  ).withValues(alpha: 0.8),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  elevation: 0,
                ),
                onPressed: _showConcedeConfirmDialog,
                icon: const Icon(Icons.outlined_flag_rounded, size: 16),
                label: const Text(
                  '认输',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),

              // Restart / Reset
              IconButton(
                icon: const Icon(Icons.replay_rounded, color: Colors.grey),
                tooltip: '重新开始',
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  showDialog(
                    context: context,
                    builder: (context) {
                      return AlertDialog(
                        backgroundColor: const Color(0xFF1E222B),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        title: const Text(
                          '重新开始',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        content: const Text(
                          '确认要重置并重新开始本局游戏吗？进度将丢失。',
                          style: TextStyle(color: Color(0xFF90A4AE)),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text(
                              '取消',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFE67E22),
                            ),
                            onPressed: () {
                              Navigator.of(context).pop();
                              setState(() {
                                _initBoard();
                                _startTimers();
                              });
                            },
                            child: const Text(
                              '重置',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),

              // Exit Game
              IconButton(
                icon: const Icon(Icons.exit_to_app_rounded, color: Colors.grey),
                tooltip: '返回大厅',
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  widget.onExit();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionToggleButton({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE74C3C) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : const Color(0xFF90A4AE),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : const Color(0xFF90A4AE),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 3. FLOATING EFFECT ENGINE
// ==========================================
class FloatingEffect {
  final int row;
  final int col;
  final String text;
  final Color color;
  final DateTime createdAt;

  FloatingEffect({
    required this.row,
    required this.col,
    required this.text,
    required this.color,
    required this.createdAt,
  });
}

class FloatingTextWidget extends StatefulWidget {
  final FloatingEffect effect;
  const FloatingTextWidget({super.key, required this.effect});

  @override
  State<FloatingTextWidget> createState() => _FloatingTextWidgetState();
}

class _FloatingTextWidgetState extends State<FloatingTextWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _yAnim;
  late Animation<double> _opacityAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _yAnim = Tween<double>(
      begin: 0.0,
      end: -30.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _opacityAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 1.0), weight: 50),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 30),
    ]).animate(_controller);

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _yAnim.value),
          child: Opacity(
            opacity: _opacityAnim.value,
            child: Text(
              widget.effect.text,
              style: TextStyle(
                color: widget.effect.color,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                shadows: const [
                  Shadow(
                    color: Colors.black,
                    blurRadius: 4,
                    offset: Offset(1, 1),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ==========================================
// 4. CUSTOM CANVAS BOARD PAINTER
// ==========================================
class TwoPlayerMinesweeperPainter extends CustomPainter {
  final List<List<bool>> mines;
  final List<List<bool>> revealed;
  final List<List<int>> flaggedBy; // 0: none, 1: Player A, 2: Player B
  final List<List<int>> adjacentMinesCount;
  final double cellSize;
  final Rect visibleRect;
  final double scale;
  final bool gameActive;
  final int? explodedRow;
  final int? explodedCol;

  TwoPlayerMinesweeperPainter({
    required this.mines,
    required this.revealed,
    required this.flaggedBy,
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
          const Color(0xFF1E222B) // dark grid border
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    // Draw background
    final bgPaint = Paint()..color = const Color(0xFF1E222B);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, cols * cellSize, rows * cellSize),
      bgPaint,
    );

    // Visible window boundaries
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
        final flaggedTeam = flaggedBy[r][c];
        final isMine = mines[r][c];

        if (!isRevealed) {
          // Exploded mine (Red highlight)
          if (!gameActive && r == explodedRow && c == explodedCol) {
            cellPaint.color = const Color(0xFFE74C3C).withValues(alpha: 0.8);
            canvas.drawRect(rect, cellPaint);
            _drawMineIcon(canvas, left, top, cellSize);
            canvas.drawRect(rect, gridPaint);
          }
          // Flagged cell
          else if (flaggedTeam != 0) {
            // Flagged background
            cellPaint.color = const Color(0xFF2C323E);
            canvas.drawRect(rect, cellPaint);

            if (drawBevel) {
              _drawBevel(
                canvas,
                left,
                top,
                cellSize,
                2.0,
                Colors.white.withValues(alpha: 0.05),
                Colors.black26,
              );
            }

            // Flag colors based on flagging player
            final flagColor = flaggedTeam == 1
                ? const Color(0xFFE74C3C)
                : const Color(0xFF3498DB);
            _drawFlagIcon(canvas, left, top, cellSize, color: flagColor);
            canvas.drawRect(rect, gridPaint);
          }
          // Normal covered block
          else {
            cellPaint.color = const Color(0xFF2C323E);
            canvas.drawRect(rect, cellPaint);

            if (drawBevel) {
              _drawBevel(
                canvas,
                left,
                top,
                cellSize,
                2.0,
                Colors.white.withValues(alpha: 0.08),
                Colors.black38,
              );
            }

            // If game is over and it's a mine, reveal it in muted grey
            if (!gameActive && isMine) {
              _drawMineIcon(
                canvas,
                left,
                top,
                cellSize,
                color: Colors.grey.shade600,
              );
            }
            canvas.drawRect(rect, gridPaint);
          }
        } else {
          // Revealed cell (recessed flat grey)
          cellPaint.color = const Color(0xFF191D24);
          canvas.drawRect(rect, cellPaint);
          canvas.drawRect(rect, gridPaint);

          // If revealed and is mine (explosion cells that were clicked)
          if (isMine) {
            cellPaint.color = const Color(0xFFC0392B).withValues(alpha: 0.4);
            canvas.drawRect(rect, cellPaint);
            _drawMineIcon(
              canvas,
              left,
              top,
              cellSize,
              color: const Color(0xFFE74C3C),
            );
          } else {
            final adjCount = adjacentMinesCount[r][c];
            if (adjCount > 0) {
              final textPainter = TextPainter(
                text: TextSpan(
                  text: '$adjCount',
                  style: TextStyle(
                    fontSize: cellSize * 0.55,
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

    // Top-Left
    final pathLight = Path()
      ..moveTo(left, top)
      ..lineTo(left + size, top)
      ..lineTo(left + size - thickness, top + thickness)
      ..lineTo(left + thickness, top + thickness)
      ..lineTo(left + thickness, top + size - thickness)
      ..lineTo(left, top + size)
      ..close();
    canvas.drawPath(pathLight, lightPaint);

    // Bottom-Right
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
      ..color = Colors.white70
      ..strokeWidth = size * 0.08
      ..style = PaintingStyle.stroke;

    // Flagpole
    canvas.drawLine(
      Offset(left + w * 0.35, top + h * 0.82),
      Offset(left + w * 0.35, top + h * 0.2),
      polePaint,
    );

    // Flag triangle
    final flagPath = Path()
      ..moveTo(left + w * 0.35, top + h * 0.2)
      ..lineTo(left + w * 0.8, top + h * 0.36)
      ..lineTo(left + w * 0.35, top + h * 0.52)
      ..close();

    final flagPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(flagPath, flagPaint);

    // Base support line
    canvas.drawLine(
      Offset(left + w * 0.2, top + h * 0.82),
      Offset(left + w * 0.6, top + h * 0.82),
      polePaint,
    );
  }

  void _drawMineIcon(
    Canvas canvas,
    double left,
    double top,
    double size, {
    Color color = Colors.white,
  }) {
    final double w = size;
    final double h = size;
    final center = Offset(left + w * 0.5, top + h * 0.5);
    final double radius = size * 0.25;

    final spikePaint = Paint()
      ..color = color
      ..strokeWidth = size * 0.07
      ..strokeCap = StrokeCap.round;

    final bodyPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // 8 spikes
    for (int i = 0; i < 8; i++) {
      double angle = i * math.pi / 4;
      double dx1 = math.cos(angle) * (radius * 0.5);
      double dy1 = math.sin(angle) * (radius * 0.5);
      double dx2 = math.cos(angle) * (radius * 1.3);
      double dy2 = math.sin(angle) * (radius * 1.3);
      canvas.drawLine(
        center + Offset(dx1, dy1),
        center + Offset(dx2, dy2),
        spikePaint,
      );
    }

    // Sphere
    canvas.drawCircle(center, radius, bodyPaint);

    // Gloss dot
    final highlightPaint = Paint()..color = Colors.white.withValues(alpha: 0.6);
    canvas.drawCircle(
      center + Offset(-radius * 0.3, -radius * 0.3),
      radius * 0.2,
      highlightPaint,
    );
  }

  Color _getNumberColor(int count) {
    switch (count) {
      case 1:
        return const Color(0xFF5DADE2); // light blue
      case 2:
        return const Color(0xFF58D68D); // light green
      case 3:
        return const Color(0xFFEC7063); // light red
      case 4:
        return const Color(0xFFAF7AC5); // light purple
      case 5:
        return const Color(0xFFF4D03F); // light yellow
      case 6:
        return const Color(0xFF48C9B0); // light teal
      case 7:
        return const Color(0xFFEB984E); // light orange
      case 8:
        return const Color(0xFFF5B041); // amber
      default:
        return const Color(0xFFBDC3C7);
    }
  }

  @override
  bool shouldRepaint(covariant TwoPlayerMinesweeperPainter oldDelegate) {
    return true;
  }
}
