import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math' as math;
import '../board_widget.dart';
import '../game_logic.dart';
import '../models/match_record.dart';
import '../services/match_record_store.dart';
import '../widgets/chess_voice_service.dart';
import '../widgets/custom_toast.dart';
import 'main_navigation_page.dart';

class AIBattlePage extends StatefulWidget {
  const AIBattlePage({super.key});

  @override
  State<AIBattlePage> createState() => _AIBattlePageState();
}

class _AIBattlePageState extends State<AIBattlePage> {
  final GameLogic _gameLogic = GameLogic();
  bool _isAILinking = false;
  String _difficulty = 'Medium'; // Easy, Medium, Hard
  final math.Random _random = math.Random();

  // Game Elapsed Stopwatch
  Timer? _gameDurationTimer;
  int _gameDurationSeconds = 0;
  bool _matchRecorded = false;

  // Hint State
  Point? _hintMove;

  // Pop Safety State
  bool _canPop = false;

  @override
  void initState() {
    super.initState();
    _gameLogic.reset();
    _startGameDurationTimer();
  }

  @override
  void dispose() {
    _gameDurationTimer?.cancel();
    super.dispose();
  }

  void _exitPage() {
    if (Navigator.of(context).canPop()) {
      setState(() {
        _canPop = true;
      });
      Navigator.of(context).pop();
    } else {
      final mainState = context
          .findAncestorStateOfType<MainNavigationPageState>();
      if (mainState != null) {
        mainState.selectTab(0); // Switch to GameMenuPage (Tab 0)
      }
    }
  }

  void _startGameDurationTimer() {
    _gameDurationTimer?.cancel();
    _gameDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (!_gameLogic.gameActive) {
        timer.cancel();
        return;
      }
      setState(() {
        _gameDurationSeconds++;
      });
    });
  }

  void _pauseGameDurationTimer() {
    _gameDurationTimer?.cancel();
  }

  void _resetGameDurationTimer() {
    _gameDurationTimer?.cancel();
    setState(() {
      _gameDurationSeconds = 0;
    });
    if (_gameLogic.gameActive) {
      _startGameDurationTimer();
    }
  }

  void _recordMatch(bool? playerWon) {
    if (_matchRecorded) return;
    _matchRecorded = true;
    final result = switch (playerWon) {
      true => MatchResult.win,
      false => MatchResult.loss,
      null => MatchResult.draw,
    };
    unawaited(
      MatchRecordStore.instance.addRecord(
        gameType: 'gomoku',
        gameTitle: '五子棋',
        mode: '人机对战',
        result: result,
        detail: 'AI 难度：$_difficulty',
        durationSeconds: _gameDurationSeconds,
        moves: _gameLogic.moveHistory.length,
      ),
    );
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _showMoveHint() {
    if (!_gameLogic.gameActive || _isAILinking) return;
    if (_gameLogic.currentPlayer != 1) return;

    final bestMove = _calculateBestMove(player: 1);
    if (bestMove != null) {
      setState(() {
        _hintMove = Point(bestMove.row, bestMove.col);
      });
      CustomToast.showSuccess(context, '已为您计算出推荐落子位置');
    } else {
      CustomToast.showInfo(context, '当前局势无推荐落子位置');
    }
  }

  void _handleTap(int row, int col) {
    if (!_gameLogic.gameActive ||
        _gameLogic.currentPlayer != 1 ||
        _isAILinking) {
      return; // Not player's turn or game ended
    }

    // Clear hint on tap
    if (_hintMove != null) {
      setState(() {
        _hintMove = null;
      });
    }

    if (_gameLogic.makeMove(row, col)) {
      setState(() {});

      if (_gameLogic.checkWin(row, col)) {
        _gameLogic.gameActive = false;
        _pauseGameDurationTimer();
        ChessVoiceService.announceGomokuWin();
        setState(() {}); // Rebuild board to display winning line highlight
        Timer(const Duration(milliseconds: 1500), () {
          if (mounted) {
            _showResultDialog(true);
          }
        });
      } else if (_gameLogic.moveHistory.length ==
          GameLogic.boardSize * GameLogic.boardSize) {
        _gameLogic.gameActive = false;
        _pauseGameDurationTimer();
        setState(() {});
        Timer(const Duration(milliseconds: 1500), () {
          if (mounted) {
            _showResultDialog(null);
          }
        });
      } else {
        _gameLogic.switchPlayer();
        _triggerAIMove();
      }
    }
  }

  void _triggerAIMove() {
    setState(() {
      _isAILinking = true;
    });

    // Add a natural delay for the AI "thinking"
    Timer(const Duration(milliseconds: 400), () {
      if (!mounted || !_gameLogic.gameActive) return;

      final aiMove = _calculateBestMove(player: 2);
      if (aiMove != null) {
        if (_gameLogic.makeMove(aiMove.row, aiMove.col)) {
          setState(() {
            _isAILinking = false;
          });

          if (_gameLogic.checkWin(aiMove.row, aiMove.col)) {
            _gameLogic.gameActive = false;
            _pauseGameDurationTimer();
            ChessVoiceService.announceGomokuWin();
            setState(() {}); // Rebuild board to display winning line highlight
            Timer(const Duration(milliseconds: 1500), () {
              if (mounted) {
                _showResultDialog(false);
              }
            });
          } else if (_gameLogic.moveHistory.length ==
              GameLogic.boardSize * GameLogic.boardSize) {
            _gameLogic.gameActive = false;
            _pauseGameDurationTimer();
            setState(() {});
            Timer(const Duration(milliseconds: 1500), () {
              if (mounted) {
                _showResultDialog(null);
              }
            });
          } else {
            _gameLogic.switchPlayer();
            setState(() {});
          }
        }
      } else {
        // Board is full (draw)
        _gameLogic.gameActive = false;
        _pauseGameDurationTimer();
        _showResultDialog(null);
      }
    });
  }

  // --- AI HEURISTIC ENGINE ---
  _Move? _calculateBestMove({int player = 2}) {
    final List<_MoveScore> candidates = [];
    const int size = GameLogic.boardSize;
    final int opponent = player == 1 ? 2 : 1;

    // Evaluate every empty cell
    for (int r = 0; r < size; r++) {
      for (int c = 0; c < size; c++) {
        if (_gameLogic.board[r][c] == 0) {
          final double attack = _evaluateCell(r, c, player);
          final double defense = _evaluateCell(r, c, opponent);

          // Defense multiplier: prioritizes blocking opponent's imminent threats
          double totalScore = attack + defense * 1.1;

          // Add a tiny random factor to break ties and make game play dynamic
          totalScore += _random.nextDouble() * 2.0;

          candidates.add(_MoveScore(row: r, col: c, score: totalScore));
        }
      }
    }

    if (candidates.isEmpty) return null;

    // Sort candidates descending
    candidates.sort((a, b) => b.score.compareTo(a.score));

    // Select based on difficulty
    if (_difficulty == 'Easy' && player == 2) {
      // Pick randomly from the top 5 moves to introduce mistakes
      final int range = math.min(5, candidates.length);
      final int choice = _random.nextInt(range);
      return _Move(candidates[choice].row, candidates[choice].col);
    } else if (_difficulty == 'Medium' || player == 1) {
      // Standard greedy choice
      return _Move(candidates[0].row, candidates[0].col);
    } else {
      // Hard mode: If we can win in 1 move, do it. Otherwise, look for 1-step ahead block
      for (var cand in candidates) {
        final distFromCenter = math.sqrt(
          math.pow(cand.row - 7, 2) + math.pow(cand.col - 7, 2),
        );
        cand.score +=
            (10.0 - distFromCenter) *
            1.5; // Bias towards the center of the board
      }
      candidates.sort((a, b) => b.score.compareTo(a.score));
      return _Move(candidates[0].row, candidates[0].col);
    }
  }

  // Evaluates the strategic value of cell (row, col) for a specific player
  double _evaluateCell(int row, int col, int player) {
    double totalScore = 0;

    // Directions: Horizontal, Vertical, Diagonal /, Diagonal \
    final directions = [
      [0, 1], // horizontal
      [1, 0], // vertical
      [1, 1], // diagonal down-right
      [1, -1], // diagonal down-left
    ];

    for (var dir in directions) {
      final int dr = dir[0];
      final int dc = dir[1];

      // For each direction, look at the 5 possible 5-in-a-row segments that cover this cell
      for (int i = 0; i < 5; i++) {
        // Start cell of the 5-segment
        final int startRow = row - i * dr;
        final int startCol = col - i * dc;

        // Check if the segment fits within board boundaries
        if (_isSegmentValid(startRow, startCol, dr, dc)) {
          int playerCount = 0;
          bool blocked = false;

          for (int j = 0; j < 5; j++) {
            final int r = startRow + j * dr;
            final int c = startCol + j * dc;

            // Skip the cell itself since we're simulating placing a piece there
            if (r == row && c == col) continue;

            final cellValue = _gameLogic.board[r][c];
            if (cellValue == player) {
              playerCount++;
            } else if (cellValue != 0) {
              // Blocked by opponent piece
              blocked = true;
              break;
            }
          }

          if (!blocked) {
            // Assign score based on how many pieces of our color we have in this line
            switch (playerCount) {
              case 4:
                totalScore += 50000; // Will make 5-in-a-row (Win)
                break;
              case 3:
                totalScore += 4000; // Will make open/half-open 4
                break;
              case 2:
                totalScore += 500; // Will make 3
                break;
              case 1:
                totalScore += 50; // Will make 2
                break;
              case 0:
                totalScore += 5; // Will make 1
                break;
            }
          }
        }
      }
    }

    return totalScore;
  }

  bool _isSegmentValid(int r, int c, int dr, int dc) {
    const int size = GameLogic.boardSize;
    // Check start and end cell of segment
    final int endR = r + 4 * dr;
    final int endC = c + 4 * dc;
    return r >= 0 &&
        r < size &&
        c >= 0 &&
        c < size &&
        endR >= 0 &&
        endR < size &&
        endC >= 0 &&
        endC < size;
  }

  void _showResultDialog(bool? playerWon) {
    _recordMatch(playerWon);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        String title = '';
        String subtitle = '';
        IconData icon;
        Color iconColor;

        if (playerWon == true) {
          title = '恭喜你赢了！ 🎉';
          subtitle = '你在对局中击败了 AI。';
          icon = Icons.emoji_events;
          iconColor = Colors.amber;
        } else if (playerWon == false) {
          title = 'AI 赢了 😢';
          subtitle = '胜败乃兵家常事，再接再厉！';
          icon = Icons.smart_toy;
          iconColor = Colors.blueGrey;
        } else {
          title = '平局 🤝';
          subtitle = '棋逢对手，不相上下。';
          icon = Icons.balance;
          iconColor = Colors.orange;
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Column(
            children: [
              Icon(icon, size: 50, color: iconColor),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                ),
              ),
            ],
          ),
          content: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // close dialog
                _exitPage(); // exit page correctly
              },
              child: const Text(
                '退出',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2C3E50),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                setState(() {
                  _gameLogic.reset();
                  _matchRecorded = false;
                  _hintMove = null;
                  _resetGameDurationTimer();
                });
              },
              child: const Text('再来一局', style: TextStyle(fontSize: 16)),
            ),
          ],
        );
      },
    );
  }

  Future<bool> _showExitConfirmationDialog() async {
    if (!_gameLogic.gameActive) {
      return true;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            '退出提示',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: const Text(
            '您当前正与 AI 对决中，退出将放弃本局游戏进度。确定要退出吗？',
            style: TextStyle(color: Colors.black87),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(
                '取消',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(
                '确定',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  void _showMoreOptionsBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF12111E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      '对局管理',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        // Restart
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              Navigator.pop(context);
                              setState(() {
                                _gameLogic.reset();
                                _matchRecorded = false;
                                _isAILinking = false;
                                _hintMove = null;
                                _resetGameDurationTimer();
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1C2F),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Column(
                                children: [
                                  Icon(
                                    Icons.refresh_rounded,
                                    color: Colors.blueAccent,
                                    size: 24,
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    '重新开始',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Resign
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              Navigator.pop(context);
                              if (_gameLogic.gameActive) {
                                setState(() {
                                  _gameLogic.gameActive = false;
                                  _pauseGameDurationTimer();
                                });
                                _showResultDialog(false); // AI wins on resign
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1C2F),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Column(
                                children: [
                                  Icon(
                                    Icons.outlined_flag_rounded,
                                    color: Colors.redAccent,
                                    size: 24,
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    '认输结束',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: Colors.white10),
                    const SizedBox(height: 10),

                    // Difficulty selection
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'AI 难度选择:',
                        style: TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: ['Easy', 'Medium', 'Hard'].map((diff) {
                        final label = diff == 'Easy'
                            ? '简单'
                            : diff == 'Medium'
                            ? '中等'
                            : '困难';
                        final isSelected = _difficulty == diff;
                        return ChoiceChip(
                          label: Text(
                            label,
                            style: TextStyle(
                              color: isSelected ? Colors.black : Colors.white70,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: Colors.amberAccent,
                          backgroundColor: const Color(0xFF1E1C2F),
                          onSelected: (val) {
                            if (val) {
                              setState(() {
                                _difficulty = diff;
                              });
                              setSheetState(() {});
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatusCard() {
    final bool isUserTurn = _gameLogic.currentPlayer == 1;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          // Player (Left)
          Expanded(
            child: Row(
              children: [
                // Avatar (Black stone)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      center: Alignment(-0.3, -0.3),
                      radius: 0.8,
                      colors: [Color(0xFF555555), Color(0xFF000000)],
                    ),
                    border: Border.all(
                      color: isUserTurn
                          ? const Color(0xFFFFD700)
                          : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: [
                      if (isUserTurn)
                        BoxShadow(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '你',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '执黑先手',
                        style: TextStyle(
                          color: isUserTurn ? Colors.white70 : Colors.white30,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // VS Badge (Center)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1B192A),
                border: Border.all(color: Colors.white10, width: 1),
              ),
              child: const Text(
                'VS',
                style: TextStyle(
                  color: Color(0xFFF39C12),
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
            ),
          ),

          // AI (Right)
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        '电脑 AI',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _isAILinking ? '思考中...' : '执白后手',
                        style: TextStyle(
                          color: !isUserTurn ? Colors.white70 : Colors.white30,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Avatar (White stone with robot icon)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      center: Alignment(-0.3, -0.3),
                      radius: 0.8,
                      colors: [Color(0xFFFFFFFF), Color(0xFFDDDDDD)],
                    ),
                    border: Border.all(
                      color: !isUserTurn
                          ? const Color(0xFFFFD700)
                          : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: [
                      if (!isUserTurn)
                        BoxShadow(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                    ],
                  ),
                  child: const Icon(
                    Icons.smart_toy_rounded,
                    color: Colors.blueGrey,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterButton({
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color textColor,
    required VoidCallback? onTap,
  }) {
    final disabled = onTap == null;
    return Expanded(
      child: Opacity(
        opacity: disabled ? 0.35 : 1.0,
        child: Material(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: textColor.withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: textColor, size: 20),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _showExitConfirmationDialog();
        if (shouldPop && context.mounted) {
          _exitPage();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0C0B14),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                children: [
                  // A. Custom Premium Header
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 12,
                      bottom: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Left: Close button
                        GestureDetector(
                          onTap: () async {
                            final shouldPop =
                                await _showExitConfirmationDialog();
                            if (shouldPop && context.mounted) {
                              _exitPage();
                            }
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              color: Colors.white70,
                              size: 22,
                            ),
                          ),
                        ),

                        // Center: Title + Stopwatch Pill
                        Column(
                          children: [
                            const Text(
                              '五子棋 · 人机对战',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            // Stopwatch pill
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF14302E),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFF1F4E4A),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.access_time_filled_rounded,
                                    color: Color(0xFF2ECC71),
                                    size: 12,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _formatDuration(_gameDurationSeconds),
                                    style: const TextStyle(
                                      color: Color(0xFF2ECC71),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // Right: More Options button
                        GestureDetector(
                          onTap: _showMoreOptionsBottomSheet,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.more_horiz_rounded,
                              color: Colors.white70,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // B. Player VS Section
                  _buildStatusCard(),

                  const SizedBox(height: 10),

                  // C. Board wrapped in premium wooden card
                  Expanded(
                    child: Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF26100E), // Wooden frame border
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFDEB887,
                            ), // Wooden board surface
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: BoardWidget(
                              board: _gameLogic.board,
                              winningLine: _gameLogic.winningLine,
                              lastMove: _gameLogic.moveHistory.isNotEmpty
                                  ? _gameLogic.moveHistory.last
                                  : null,
                              hintMove: _hintMove,
                              onTap: _handleTap,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // D. Primary Actions Footer Buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        _buildFooterButton(
                          icon: Icons.undo_rounded,
                          label: '悔棋',
                          bgColor: const Color(0xFF1E1C2F),
                          textColor: const Color(0xFFB0B0C0),
                          onTap:
                              (_gameLogic.moveHistory.length >= 2 &&
                                  !_isAILinking &&
                                  _gameLogic.gameActive)
                              ? () {
                                  setState(() {
                                    _gameLogic.executeUndo();
                                    _gameLogic.executeUndo();
                                    _hintMove = null;
                                  });
                                }
                              : null,
                        ),
                        const SizedBox(width: 12),
                        _buildFooterButton(
                          icon: Icons.lightbulb_outline_rounded,
                          label: '提示',
                          bgColor: const Color(0xFF2A2315),
                          textColor: const Color(0xFFFFB800),
                          onTap: (!_isAILinking && _gameLogic.gameActive)
                              ? _showMoveHint
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Move {
  final int row;
  final int col;
  _Move(this.row, this.col);
}

class _MoveScore {
  final int row;
  final int col;
  double score;
  _MoveScore({required this.row, required this.col, required this.score});
}
