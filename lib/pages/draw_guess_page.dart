import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../network_service.dart';
import '../models/match_record.dart';
import '../services/match_record_store.dart';
import '../widgets/custom_toast.dart';
import 'draw_guess_words.dart';

// Word Bank for the Draw & Guess Game

class DrawingPoint {
  final Offset? offset; // Normalized coordinates (0.0 to 1.0)
  final Color color;
  final double strokeWidth;

  DrawingPoint({this.offset, required this.color, required this.strokeWidth});
}

class DrawGuessPage extends StatefulWidget {
  final NetworkService? networkService;
  final String? roomId;
  final int? myPlayer; // 1 to 4
  final bool isCreator;
  final bool isLocalMode;
  final Map<String, dynamic>? initialConfig;

  const DrawGuessPage({
    super.key,
    this.networkService,
    this.roomId,
    this.myPlayer,
    this.isCreator = false,
    this.isLocalMode = false,
    this.initialConfig,
  });

  @override
  State<DrawGuessPage> createState() => _DrawGuessPageState();
}

class _DrawGuessPageState extends State<DrawGuessPage> {
  // Pop Safety State
  bool _canPop = false;

  void _exitPage() {
    _countdownTimer?.cancel();
    if (widget.networkService != null) {
      widget.networkService!.dispose();
    }
    setState(() {
      _canPop = true;
    });
    Navigator.of(context).pop();
  }

  // Game States
  final List<DrawingPoint> _points = [];
  bool _isGameStarted = false;
  bool _isGameOver = false;
  int _winnerPlayerId = 0;
  bool _matchRecorded = false;

  // Active Players List (Ids: 1, 2, 3, 4)
  List<int> _activePlayers = [1];
  Map<int, int> _scoresMap = {1: 0}; // Player ID -> Score

  int _activeDrawerId = 1;
  String _secretWord = '';
  int _round = 1;
  bool _isMyTurnToDraw = false;

  // Drawing configs
  final Color _selectedColor = Colors.black;
  double _strokeWidth = 5.0;
  bool _isEraser = false;

  // Control UI State
  final TextEditingController _guessController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();
  final List<Map<String, dynamic>> _chatLogs =
      []; // {'sender': int, 'text': String, 'isSystem': bool, 'isGuess': bool}

  // Timer State
  int _countdownSeconds = 90;
  Timer? _countdownTimer;

  // Local Mode specific configurations
  int _localPlayerCountSetting = 2; // 2, 3, or 4 players
  bool _localShowSetup = true; // Setup player count screen
  bool _localShowTurnTransition = true;
  bool _localTransitionToDraw =
      true; // true for Drawer ready, false for Guesser ready
  bool _localDrawerFinishedDrawing = false;
  bool _isResultDialogOpen = false;
  int _localActiveGuesserId = 2; // Active guesser player ID in local mode
  bool _isWordRevealed = false; // Control visibility of local secret word

  // Drawing Sync Buffering (Online Mode)
  final List<Offset> _pendingPointsToSend = [];
  Timer? _syncTimer;
  bool _isDrawing = false;

  @override
  void initState() {
    super.initState();
    if (widget.isLocalMode) {
      // Local mode setup screen
      _localShowSetup = true;
    } else {
      _isGameStarted = false;
      _activePlayers = [1];
      _scoresMap = {1: 0};
      final myPlayer = widget.myPlayer;
      if (!widget.isCreator && myPlayer != null) {
        _activePlayers = [1, myPlayer]..sort();
        _scoresMap = {for (final player in _activePlayers) player: 0};
      }
      _setupNetworkListeners();
      if (!widget.isCreator) {
        if (widget.initialConfig != null) {
          _handleOnlineInitGame(widget.initialConfig!);
        }
      }
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _syncTimer?.cancel();
    _guessController.dispose();
    _chatScrollController.dispose();
    super.dispose();
  }

  // ==========================================
  // LOCAL PASS & PLAY GAME FLOW
  // ==========================================

  void _startLocalGame() {
    setState(() {
      _localShowSetup = false;
      _isGameStarted = true;
      _isGameOver = false;
      _matchRecorded = false;
      _round = 1;
      _activePlayers = List.generate(_localPlayerCountSetting, (i) => i + 1);
      _scoresMap = {for (var id in _activePlayers) id: 0};
      _activeDrawerId = 1;
    });
    _initLocalRound();
  }

  void _initLocalRound() {
    _points.clear();
    _chatLogs.clear(); // Clear guesses from previous round
    _localDrawerFinishedDrawing = false;
    _isEraser = false;
    _isWordRevealed = false;
    _guessController.clear();

    // Choose a random word
    final random = math.Random();
    _secretWord = kDrawGuessWordBank[random.nextInt(kDrawGuessWordBank.length)];

    // Select the first guesser
    final guessers = _activePlayers
        .where((id) => id != _activeDrawerId)
        .toList();
    if (guessers.isNotEmpty) {
      _localActiveGuesserId = guessers.first;
    }

    // No longer show transitional prep screen in local mode, start directly
    _localShowTurnTransition = false;
    _localTransitionToDraw = true;

    _countdownSeconds = 90;
    _countdownTimer?.cancel();

    if (mounted) {
      setState(() {});
      _showLocalSecretWordDialog();
    }
  }

  void _showLocalSecretWordDialog() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            backgroundColor: const Color(0xFF1E1B4B),
            title: Row(
              children: [
                const Icon(Icons.security_rounded, color: Color(0xFFF1C40F)),
                const SizedBox(width: 8),
                const Text(
                  '画师请看词',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '请确保其他猜题者没有偷看屏幕！',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        '你即将要画的词条是：',
                        style: TextStyle(color: Colors.white60, fontSize: 11),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _secretWord,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFF1C40F),
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF1C40F), Color(0xFFE67E22)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      _startLocalTimer();
                    },
                    child: const Text(
                      '记住了，开始画画',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    });
  }

  void _startLocalTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_countdownSeconds > 0) {
          _countdownSeconds--;
        } else {
          timer.cancel();
          _handleLocalTimerTimeout();
        }
      });
    });
  }

  void _handleLocalTimerTimeout() {
    HapticFeedback.vibrate();
    _showLocalFailedDialog('时间到！无人猜中。答案是：$_secretWord');
  }

  void _recordLocalCorrectGuesser(int guesserId) {
    _countdownTimer?.cancel();
    HapticFeedback.heavyImpact();

    setState(() {
      // Award 1 point to guesser and 1 point to drawer
      _scoresMap[_activeDrawerId] = (_scoresMap[_activeDrawerId] ?? 0) + 1;
      _scoresMap[guesserId] = (_scoresMap[guesserId] ?? 0) + 1;

      // Check for victory
      if ((_scoresMap[guesserId] ?? 0) >= 5) {
        _isGameOver = true;
        _winnerPlayerId = guesserId;
      } else if ((_scoresMap[_activeDrawerId] ?? 0) >= 5) {
        _isGameOver = true;
        _winnerPlayerId = _activeDrawerId;
      }
    });

    if (_isGameOver) {
      _showVictoryDialog();
    } else {
      _showLocalSuccessDialog(guesserId);
    }
  }

  void _submitLocalGuess() {
    final guess = _guessController.text.trim();
    if (guess.isEmpty) return;

    if (guess == _secretWord) {
      _guessController.clear();
      _recordLocalCorrectGuesser(_localActiveGuesserId);
    } else {
      setState(() {
        _chatLogs.add({
          'sender': _localActiveGuesserId,
          'text': guess,
          'isSystem': false,
          'isGuess': true,
        });
      });
      _guessController.clear();
      _scrollToBottom();
    }
  }

  void _skipLocalRound() {
    _countdownTimer?.cancel();
    _showLocalFailedDialog('已跳过本题。答案是：$_secretWord');
  }

  void _showLocalSuccessDialog(int guesserId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            '回答正确！🎉',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 24,
              color: Colors.green,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '正确答案是：$_secretWord',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '画师 (玩家$_activeDrawerId) 获得 1 分',
                style: const TextStyle(color: Colors.grey),
              ),
              Text(
                '猜对者 (玩家$guesserId) 获得 1 分',
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ),
          actions: [
            Center(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE67E22),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  _advanceLocalRound();
                },
                child: const Text(
                  '下一题',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showLocalFailedDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            '回合结束',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 24,
              color: Colors.redAccent,
            ),
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
          actions: [
            Center(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey[700],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  _advanceLocalRound();
                },
                child: const Text(
                  '继续下一题',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _advanceLocalRound() {
    setState(() {
      _round++;
      // Rotate active drawer: 1 -> 2 -> 3 -> 4 -> 1 ...
      int currentIndex = _activePlayers.indexOf(_activeDrawerId);
      _activeDrawerId =
          _activePlayers[(currentIndex + 1) % _activePlayers.length];
    });
    _initLocalRound();
  }

  // ==========================================
  // ONLINE MULTIPLAYER GAME FLOW & HELPERS
  // ==========================================

  void _dismissResultDialog() {
    if (_isResultDialogOpen) {
      Navigator.of(context).pop();
      _isResultDialogOpen = false;
    }
  }

  void _handleOnlineInitGame(Map<String, dynamic> config) {
    if (!mounted) return;
    _dismissResultDialog();
    setState(() {
      _secretWord = config['word'] as String;
      _activeDrawerId = config['drawer'] as int;
      _round = config['round'] as int;
      _isMyTurnToDraw = (widget.myPlayer == _activeDrawerId);
      _isGameStarted = config['isGameStarted'] ?? false;
      _isGameOver = false;

      // Parse scores safely
      final scoresData = Map<String, dynamic>.from(config['scores'] as Map);
      _scoresMap = scoresData.map((k, v) => MapEntry(int.parse(k), v as int));

      // Parse players
      _activePlayers = List<int>.from(config['players'] as List);

      _points.clear();
      _chatLogs.clear();

      _addSystemMessage('第 $_round 局开始！');
      if (_isMyTurnToDraw) {
        _addSystemMessage('【你是画师】请画出：$_secretWord。禁止在画板上写字哦！');
      } else {
        _addSystemMessage('【你是猜题者】请观察画布并输入你的猜测！');
      }

      _countdownSeconds = 90;
      _startOnlineTimer();
    });
  }

  void _handleOnlineCorrectGuess(Map<String, dynamic> data) {
    _countdownTimer?.cancel();
    final guess = data['guess'] as String;
    final winner = data['winner'] as int;
    HapticFeedback.heavyImpact();

    final scoresData = data['scores'] as Map<String, dynamic>;

    setState(() {
      _scoresMap = scoresData.map((k, v) => MapEntry(int.parse(k), v as int));
      _isGameOver = data['isGameOver'] ?? false;
      _winnerPlayerId = winner;
      _addSystemMessage('🎉 恭喜玩家 $winner 猜对啦！答案是：$_secretWord');
    });

    if (_isGameOver) {
      _showVictoryDialog();
    } else {
      _showOnlineSuccessDialog(winner, guess);
    }
  }

  void _handleOnlineSkipWord(Map<String, dynamic> data) {
    _countdownTimer?.cancel();
    final byPlayer = data['by'] as int;
    HapticFeedback.mediumImpact();
    if (byPlayer == 0) {
      _addSystemMessage('时间到！无人猜中。答案是：$_secretWord');
      _showOnlineFailedDialog('时间到！无人猜中。答案是：$_secretWord');
    } else {
      _addSystemMessage('玩家 $byPlayer 选择了跳过。答案是：$_secretWord');
      _showOnlineFailedDialog('本题已跳过！正确答案是：$_secretWord');
    }
  }

  void _handleOnlineRestartGame() {
    _countdownTimer?.cancel();
    _dismissResultDialog();
    setState(() {
      _isGameStarted = false;
      _isGameOver = false;
      _points.clear();
      _chatLogs.clear();
      for (var p in _activePlayers) {
        _scoresMap[p] = 0;
      }
    });
    CustomToast.showInfo(context, '游戏已由房主重新初始化！');
  }

  void _setupNetworkListeners() {
    if (widget.networkService == null) return;

    // Track when others join
    widget.networkService!.onPlayerJoined = (player) {
      if (mounted) {
        setState(() {
          if (!_activePlayers.contains(player)) {
            _activePlayers.add(player);
            _activePlayers.sort();
            _scoresMap[player] = 0;
          }
        });

        CustomToast.showSuccess(context, '玩家 $player 加入了房间！');

        // Creator is the source of truth, broadcast updated player list
        if (widget.isCreator) {
          widget.networkService!.sendDrawGuessAction({
            'action': 'sync_players',
            'players': _activePlayers,
          });

          // If game has already started, sync current game configurations to the newly joined player
          if (_isGameStarted) {
            widget.networkService!.initGame('draw_guess', {
              'word': _secretWord,
              'drawer': _activeDrawerId,
              'round': _round,
              'scores': _scoresMap.map((k, v) => MapEntry(k.toString(), v)),
              'players': _activePlayers,
              'isGameStarted': _isGameStarted,
            });
          }
        }
      }
    };

    // Track when others leave
    widget.networkService!.onPlayerLeft = (player) {
      if (mounted) {
        setState(() {
          _activePlayers.remove(player);
          _scoresMap.remove(player);

          if (_activeDrawerId == player && _isGameStarted && !_isGameOver) {
            CustomToast.showWarning(context, '当前画师掉线，跳过本轮！');
            if (widget.isCreator) {
              _skipOnlineRound();
            }
          }
        });

        CustomToast.showWarning(context, '玩家 $player 离开了房间！');

        if (widget.isCreator) {
          widget.networkService!.sendDrawGuessAction({
            'action': 'sync_players',
            'players': _activePlayers,
          });
        }
      }
    };

    widget.networkService!.onPlayerDisconnected = (player) {
      if (mounted) {
        CustomToast.showWarning(context, '玩家 $player 连接断开，等待重连...');
      }
    };

    widget.networkService!.onPlayerReconnected = (player) {
      if (mounted) {
        CustomToast.showSuccess(context, '玩家 $player 已重新连接！');
      }
    };

    // Fallback opponent_joined for backward compatibility
    widget.networkService!.onOpponentJoined = () {
      // In a multi-player environment, player indices are handled individually via onPlayerJoined
    };

    // Parse init_game configurations
    widget.networkService!.onInitGame = (gameMode, data) {
      if (gameMode == 'draw_guess' && mounted) {
        _handleOnlineInitGame(Map<String, dynamic>.from(data as Map));
      }
    };

    // Parse drawing points and actions
    widget.networkService!.onDrawGuessReceived = (data) {
      if (!mounted) return;
      final action = data['action'] as String;

      switch (action) {
        case 'sync_players':
          setState(() {
            _activePlayers = List<int>.from(data['players'] as List);
            for (var p in _activePlayers) {
              _scoresMap.putIfAbsent(p, () => 0);
            }
          });
          break;

        case 'stroke_start':
          final colorVal = data['color'] as int;
          final width = (data['width'] as num).toDouble();
          final x = (data['x'] as num).toDouble();
          final y = (data['y'] as num).toDouble();
          setState(() {
            _points.add(
              DrawingPoint(
                offset: Offset(x, y),
                color: Color(colorVal),
                strokeWidth: width,
              ),
            );
          });
          break;

        case 'stroke_points':
          final pts = data['pts'] as List<dynamic>;
          setState(() {
            for (var pt in pts) {
              final x = (pt['x'] as num).toDouble();
              final y = (pt['y'] as num).toDouble();
              if (_points.isNotEmpty) {
                final last = _points.last;
                _points.add(
                  DrawingPoint(
                    offset: Offset(x, y),
                    color: last.color,
                    strokeWidth: last.strokeWidth,
                  ),
                );
              }
            }
          });
          break;

        case 'stroke_end':
          setState(() {
            _points.add(
              DrawingPoint(
                offset: null,
                color: Colors.transparent,
                strokeWidth: 0,
              ),
            );
          });
          break;

        case 'clear':
          setState(() {
            _points.clear();
          });
          break;

        case 'undo':
          _performUndo();
          break;

        case 'correct_guess':
          _handleOnlineCorrectGuess(data);
          break;

        case 'skip_word':
          _handleOnlineSkipWord(data);
          break;

        case 'restart_game':
          _handleOnlineRestartGame();
          break;
      }
    };

    // Chat parsing
    widget.networkService!.onChatReceived = (message, sender) {
      if (mounted) {
        setState(() {
          _chatLogs.add({
            'sender': sender,
            'text': message,
            'isSystem': false,
            'isGuess': true,
          });
        });
        _scrollToBottom();
      }
    };

    widget.networkService!.onOpponentLeft = () {
      // In multi-player, handled by player indexes
    };

    widget.networkService!.onOpponentDisconnected = () {
      // Handled by player indexes
    };

    widget.networkService!.onReconnected = (wasLocal) {
      if (mounted) {
        CustomToast.showSuccess(context, '连接已恢复！');
        _startOnlineTimer();
      }
    };

    widget.networkService!.onRoomDisbanded = (message) {
      if (mounted) {
        _countdownTimer?.cancel();
        CustomToast.showWarning(context, message);
        Navigator.of(context).pop();
      }
    };
  }

  void _startOnlineTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_countdownSeconds > 0) {
          _countdownSeconds--;
        } else {
          timer.cancel();
          _handleOnlineTimeout();
        }
      });
    });
  }

  void _handleOnlineTimeout() {
    if (widget.isCreator) {
      final actionData = {
        'action': 'skip_word',
        'by': 0, // system
      };
      widget.networkService?.sendDrawGuessAction(actionData);
      _handleOnlineSkipWord(actionData);
    }
  }

  void _startNewOnlineRound(bool initial) {
    if (!widget.isCreator) return;

    // Pick random secret word
    final random = math.Random();
    final nextWord =
        kDrawGuessWordBank[random.nextInt(kDrawGuessWordBank.length)];

    // Choose drawer
    int drawer = 1;
    if (initial) {
      // Creator starts, reset scores and select random drawer from active players
      _scoresMap = {for (var p in _activePlayers) p: 0};
      drawer = _activePlayers[random.nextInt(_activePlayers.length)];
      _round = 1;
      _matchRecorded = false;
    } else {
      // Advance drawer rotation
      int currentIndex = _activePlayers.indexOf(_activeDrawerId);
      drawer = _activePlayers[(currentIndex + 1) % _activePlayers.length];
      _round++;
    }

    final config = {
      'word': nextWord,
      'drawer': drawer,
      'round': _round,
      'scores': _scoresMap.map((k, v) => MapEntry(k.toString(), v)),
      'players': _activePlayers,
      'isGameStarted': true,
    };

    widget.networkService?.initGame('draw_guess', config);
    _handleOnlineInitGame(config);
  }

  void _submitOnlineGuess() {
    if (!_isGameStarted ||
        _isGameOver ||
        _isMyTurnToDraw ||
        widget.myPlayer == null) {
      _guessController.clear();
      return;
    }

    final guess = _guessController.text.trim();
    if (guess.isEmpty) return;

    if (guess == _secretWord) {
      // Guessed correctly! Drawer gets 1 pt, Guesser gets 1 pt
      final updatedScores = Map<int, int>.from(_scoresMap);
      updatedScores[_activeDrawerId] =
          (updatedScores[_activeDrawerId] ?? 0) + 1;
      updatedScores[widget.myPlayer!] =
          (updatedScores[widget.myPlayer!] ?? 0) + 1;

      // Check if game is over (target score is 5)
      bool isGameOver = false;
      if ((updatedScores[widget.myPlayer!] ?? 0) >= 5 ||
          (updatedScores[_activeDrawerId] ?? 0) >= 5) {
        isGameOver = true;
      }

      final actionData = {
        'action': 'correct_guess',
        'guess': guess,
        'winner': widget.myPlayer,
        'scores': updatedScores.map((k, v) => MapEntry(k.toString(), v)),
        'isGameOver': isGameOver,
      };

      widget.networkService?.sendDrawGuessAction(actionData);
      _guessController.clear();
      _handleOnlineCorrectGuess(actionData);
    } else {
      // Send guess chat
      widget.networkService?.sendChat(guess);
      setState(() {
        _chatLogs.add({
          'sender': widget.myPlayer,
          'text': guess,
          'isSystem': false,
          'isGuess': true,
        });
      });
      _guessController.clear();
      _scrollToBottom();
    }
  }

  void _skipOnlineRound() {
    final actionData = {'action': 'skip_word', 'by': widget.myPlayer};
    widget.networkService?.sendDrawGuessAction(actionData);
    _handleOnlineSkipWord(actionData);
  }

  void _showOnlineSuccessDialog(int winner, String guess) {
    _dismissResultDialog();
    _isResultDialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final isMeWinner = widget.myPlayer == winner;
        final isMeDrawer = widget.myPlayer == _activeDrawerId;

        String awardText = '';
        if (isMeWinner) {
          awardText = '你获得 1 分！(画师得 1 分)';
        } else if (isMeDrawer) {
          awardText = '画师得 1 分！(猜对者得 1 分)';
        } else {
          awardText = '你未得分。(画师与猜对者各得 1 分)';
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            isMeWinner ? '你猜对啦！🏆' : '玩家 $winner 猜对啦！😮',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 24,
              color: isMeWinner ? Colors.green : Colors.orange,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '正确答案是：$_secretWord',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Text(awardText, style: const TextStyle(color: Colors.grey)),
            ],
          ),
          actions: [
            if (widget.isCreator)
              Center(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE67E22),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 12,
                    ),
                  ),
                  onPressed: () {
                    _dismissResultDialog();
                    _startNewOnlineRound(false);
                  },
                  child: const Text(
                    '下一题',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              )
            else
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(12.0),
                  child: Text(
                    '等待房主开启下一题...',
                    style: TextStyle(
                      color: Colors.grey,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ).then((_) {
      _isResultDialogOpen = false;
    });
  }

  void _showOnlineFailedDialog(String message) {
    _dismissResultDialog();
    _isResultDialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            '本局结束',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 24,
              color: Colors.redAccent,
            ),
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
          actions: [
            if (widget.isCreator)
              Center(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey[700],
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 12,
                    ),
                  ),
                  onPressed: () {
                    _dismissResultDialog();
                    _startNewOnlineRound(false);
                  },
                  child: const Text(
                    '下一题',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              )
            else
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(12.0),
                  child: Text(
                    '等待房主开启下一题...',
                    style: TextStyle(
                      color: Colors.grey,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ).then((_) {
      _isResultDialogOpen = false;
    });
  }

  void _restartOnlineGame() {
    widget.networkService?.sendDrawGuessAction({'action': 'restart_game'});
    _handleOnlineRestartGame();
  }

  void _addSystemMessage(String text) {
    _chatLogs.add({
      'sender': 0,
      'text': text,
      'isSystem': true,
      'isGuess': false,
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_chatScrollController.hasClients) {
        _chatScrollController.animateTo(
          _chatScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ==========================================
  // CANVAS DRAWING LOGIC (SHARED)
  // ==========================================

  void _addPointToSync(Offset normOffset) {
    if (widget.isLocalMode) return;
    _pendingPointsToSend.add(normOffset);

    _syncTimer ??= Timer(const Duration(milliseconds: 40), () {
      if (_pendingPointsToSend.isNotEmpty) {
        widget.networkService?.sendDrawGuessAction({
          'action': 'stroke_points',
          'pts': _pendingPointsToSend
              .map((o) => {'x': o.dx, 'y': o.dy})
              .toList(),
        });
        _pendingPointsToSend.clear();
      }
      _syncTimer = null;
    });
  }

  void _handleDrawingStart(Offset localPos, Size canvasSize) {
    final x = (localPos.dx / canvasSize.width).clamp(0.0, 1.0);
    final y = (localPos.dy / canvasSize.height).clamp(0.0, 1.0);
    final normOffset = Offset(x, y);

    final color = _isEraser ? Colors.white : _selectedColor;

    setState(() {
      _points.add(
        DrawingPoint(
          offset: normOffset,
          color: color,
          strokeWidth: _strokeWidth,
        ),
      );
    });

    if (!widget.isLocalMode) {
      widget.networkService?.sendDrawGuessAction({
        'action': 'stroke_start',
        'x': x,
        'y': y,
        'color': color.toARGB32(),
        'width': _strokeWidth,
      });
    }
  }

  void _handleDrawingUpdate(Offset localPos, Size canvasSize) {
    final x = (localPos.dx / canvasSize.width).clamp(0.0, 1.0);
    final y = (localPos.dy / canvasSize.height).clamp(0.0, 1.0);
    final normOffset = Offset(x, y);

    final color = _isEraser ? Colors.white : _selectedColor;

    setState(() {
      _points.add(
        DrawingPoint(
          offset: normOffset,
          color: color,
          strokeWidth: _strokeWidth,
        ),
      );
    });

    _addPointToSync(normOffset);
  }

  void _handleDrawingEnd() {
    setState(() {
      _points.add(
        DrawingPoint(offset: null, color: Colors.transparent, strokeWidth: 0),
      );
    });

    if (!widget.isLocalMode) {
      _syncTimer?.cancel();
      _syncTimer = null;
      if (_pendingPointsToSend.isNotEmpty) {
        widget.networkService?.sendDrawGuessAction({
          'action': 'stroke_points',
          'pts': _pendingPointsToSend
              .map((o) => {'x': o.dx, 'y': o.dy})
              .toList(),
        });
        _pendingPointsToSend.clear();
      }
      widget.networkService?.sendDrawGuessAction({'action': 'stroke_end'});
    }
  }

  void _clearCanvas() {
    HapticFeedback.mediumImpact();
    setState(() {
      _points.clear();
    });

    if (!widget.isLocalMode) {
      _syncTimer?.cancel();
      _syncTimer = null;
      _pendingPointsToSend.clear();
      widget.networkService?.sendDrawGuessAction({'action': 'clear'});
    }
  }

  void _performUndo() {
    if (_points.isEmpty) return;
    if (_points.last.offset == null) {
      _points.removeLast();
    }

    int i = _points.length - 1;
    while (i >= 0 && _points[i].offset != null) {
      i--;
    }

    if (i >= 0) {
      _points.removeRange(i + 1, _points.length);
    } else {
      _points.clear();
    }
  }

  void _undoLastStroke() {
    HapticFeedback.lightImpact();
    setState(() {
      _performUndo();
    });

    if (!widget.isLocalMode) {
      _syncTimer?.cancel();
      _syncTimer = null;
      _pendingPointsToSend.clear();
      widget.networkService?.sendDrawGuessAction({'action': 'undo'});
    }
  }

  // ==========================================
  // RENDER INTERFACES
  // ==========================================

  Widget _buildGradientBackground({required Widget child}) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF0F172A), // Dark Slate
            Color(0xFF1E1B4B), // Deep Indigo
            Color(0xFF2E1065), // Rich Violet
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDrawer = widget.isLocalMode
        ? (!_localDrawerFinishedDrawing)
        : _isMyTurnToDraw;

    // 1. Victory Podium Screen
    if (_isGameOver) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text(
            '游戏结束',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: Container(),
        ),
        body: _buildGradientBackground(
          child: SafeArea(child: _buildVictoryPodium()),
        ),
      );
    }

    // 2. Local Setup Screen
    if (widget.isLocalMode && _localShowSetup) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text(
            '你画我猜 设置',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: _buildGradientBackground(
          child: SafeArea(child: _buildLocalSetupView()),
        ),
      );
    }

    // 3. Online Lobby Screen
    if (!widget.isLocalMode && !_isGameStarted) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _buildAppBar(),
        body: _buildGradientBackground(
          child: SafeArea(child: _buildOnlineLobbyView()),
        ),
      );
    }

    // 4. Main Gameplay Screen
    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _showExitConfirmationDialog();
        if (shouldPop && mounted) {
          _exitPage();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _buildAppBar(),
        body: _buildGradientBackground(
          child: SafeArea(
            child: widget.isLocalMode
                ? _buildLocalBody(isDrawer)
                : _buildOnlineBody(isDrawer),
          ),
        ),
      ),
    );
  }

  // Common AppBar
  PreferredSizeWidget _buildAppBar() {
    String titleText = widget.isLocalMode ? '同屏你画我猜' : '联机房间: ${widget.roomId}';
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: () async {
          final shouldPop = await _showExitConfirmationDialog();
          if (shouldPop && mounted) {
            _exitPage();
          }
        },
      ),
      title: Column(
        children: [
          Text(
            titleText,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
              fontSize: 18,
            ),
          ),
          if (!widget.isLocalMode)
            Text(
              _isGameStarted ? '局数: $_round' : '等待开局',
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFFF1C40F),
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
      centerTitle: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      actions: [
        if (widget.isLocalMode && _isGameStarted)
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  '第 $_round 局',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFF1C40F),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ==========================================
  // UI PANELS & SUB-VIEWS
  // ==========================================

  Widget _buildGlassCard({required Widget child, double borderRadius = 24}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 15,
                spreadRadius: 2,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  // Setup View for Local Mode
  Widget _buildLocalSetupView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: _buildGlassCard(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.palette_rounded,
                    size: 64,
                    color: Color(0xFFF1C40F),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '同屏派对模式',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '轮流担任画师作画，其他玩家大声抢答。先获得 5 分者获胜！',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    '选择玩家人数',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [2, 3, 4].map((count) {
                      final isSelected = _localPlayerCountSetting == count;
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _localPlayerCountSetting = count;
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFFF1C40F),
                                      Color(0xFFE67E22),
                                    ],
                                  )
                                : null,
                            color: isSelected
                                ? null
                                : Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.transparent
                                  : Colors.white.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Text(
                            '$count 人',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? Colors.black : Colors.white70,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 40),
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2ECC71), Color(0xFF1ABC9C)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2ECC71).withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _startLocalGame,
                      child: const Text(
                        '进入游戏',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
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
    );
  }

  // Online Lobby preparation View
  Widget _buildOnlineLobbyView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: _buildGlassCard(
            child: Padding(
              padding: const EdgeInsets.all(28.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '你画我猜 联机大厅',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '当前房间号：${widget.roomId}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFFF1C40F),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Connected Players list
                  const Text(
                    '已加入玩家 (2-4人)：',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white60,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Column(
                    children: List.generate(4, (index) {
                      final playerId = index + 1;
                      final isConnected = _activePlayers.contains(playerId);
                      final isHost = playerId == 1;
                      final isMe = widget.myPlayer == playerId;

                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isConnected
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.white.withValues(alpha: 0.02),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isMe
                                ? const Color(0xFFF1C40F)
                                : (isConnected
                                      ? Colors.white.withValues(alpha: 0.1)
                                      : Colors.white.withValues(alpha: 0.04)),
                            width: isMe ? 2.0 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: isConnected
                                    ? (isHost
                                          ? const LinearGradient(
                                              colors: [
                                                Color(0xFFF1C40F),
                                                Color(0xFFF39C12),
                                              ],
                                            )
                                          : const LinearGradient(
                                              colors: [
                                                Color(0xFF3498DB),
                                                Color(0xFF2980B9),
                                              ],
                                            ))
                                    : null,
                                color: isConnected
                                    ? null
                                    : Colors.white.withValues(alpha: 0.1),
                              ),
                              child: Icon(
                                isConnected
                                    ? (isHost
                                          ? Icons.grade_rounded
                                          : Icons.person_rounded)
                                    : Icons.person_outline_rounded,
                                size: 16,
                                color: isConnected
                                    ? Colors.white
                                    : Colors.white30,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              isConnected
                                  ? (isHost
                                        ? '玩家 $playerId (房主)'
                                        : '玩家 $playerId')
                                  : '等待加入...',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: isConnected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isConnected
                                    ? Colors.white
                                    : Colors.white38,
                              ),
                            ),
                            const Spacer(),
                            if (isMe)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFF1C40F,
                                  ).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(
                                      0xFFF1C40F,
                                    ).withValues(alpha: 0.3),
                                  ),
                                ),
                                child: const Text(
                                  '我',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFF1C40F),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    }),
                  ),

                  const SizedBox(height: 32),

                  // Start Game triggers
                  if (widget.isCreator)
                    Container(
                      decoration: BoxDecoration(
                        gradient: _activePlayers.length >= 2
                            ? const LinearGradient(
                                colors: [Color(0xFFF1C40F), Color(0xFFE67E22)],
                              )
                            : null,
                        color: _activePlayers.length >= 2
                            ? null
                            : Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: _activePlayers.length >= 2
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xFFF1C40F,
                                  ).withValues(alpha: 0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _activePlayers.length >= 2
                            ? () => _startNewOnlineRound(true)
                            : null,
                        child: Text(
                          _activePlayers.length >= 2 ? '开始游戏' : '等待玩家加入 (最少2人)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _activePlayers.length >= 2
                                ? Colors.black
                                : Colors.white30,
                          ),
                        ),
                      ),
                    )
                  else
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFF1C40F),
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              '等待房主开始游戏...',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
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

  // Local Pass & Play Game screen body
  Widget _buildLocalBody(bool isDrawer) {
    if (_localShowTurnTransition) {
      return _buildLocalTransitionView();
    }

    final double canvasSize = MediaQuery.of(context).size.width - 32;

    return SingleChildScrollView(
      physics: _isDrawing
          ? const NeverScrollableScrollPhysics()
          : const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildLocalScoreboard(),
            const SizedBox(height: 8),
            _buildLocalHeaderInfo(isDrawer),
            const SizedBox(height: 12),

            // Canvas Container (always interactive in local mode, with fixed size)
            Center(
              child: SizedBox(
                width: canvasSize,
                height: canvasSize,
                child: _buildCanvasContainer(true),
              ),
            ),

            const SizedBox(height: 16),
            _buildDrawerToolbar(),
            const SizedBox(height: 12),
            _buildLocalGuesserPanel(),
          ],
        ),
      ),
    );
  }

  // Online game screen body
  Widget _buildOnlineBody(bool isDrawer) {
    final double canvasSize = MediaQuery.of(context).size.width - 32;

    return SingleChildScrollView(
      physics: _isDrawing
          ? const NeverScrollableScrollPhysics()
          : const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildOnlineScoreboard(),
            const SizedBox(height: 8),
            _buildOnlineHeaderInfo(isDrawer),
            const SizedBox(height: 12),

            // Canvas Area (fixed size)
            Center(
              child: SizedBox(
                width: canvasSize,
                height: canvasSize,
                child: _buildCanvasContainer(isDrawer),
              ),
            ),

            const SizedBox(height: 16),

            // Tools / Chat Panel
            if (isDrawer)
              Column(
                children: [
                  Container(
                    height: 140,
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: _buildOnlineChatLogView(),
                  ),
                  const SizedBox(height: 12),
                  _buildDrawerToolbar(),
                ],
              )
            else
              _buildOnlineGuesserPanel(),
          ],
        ),
      ),
    );
  }

  // Local Pass & Play transition screen overlay
  Widget _buildLocalTransitionView() {
    final activeDrawerName = '玩家 $_activeDrawerId';
    final actionText = _localTransitionToDraw
        ? '请准备开始画画。屏幕将显示需要绘制的词语，其他玩家不能偷看！'
        : '画作已完成！请把设备面向所有猜测者。\n大家开始抢答，答对后点击对应玩家头像计分。';

    final readyButtonText = _localTransitionToDraw ? '我是画师，已准备好' : '开始抢答！';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: _buildGlassCard(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1C40F).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFF1C40F).withValues(alpha: 0.3),
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      _localTransitionToDraw
                          ? Icons.edit_note_rounded
                          : Icons.campaign_rounded,
                      size: 44,
                      color: const Color(0xFFF1C40F),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    '回合交接',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '画师：$activeDrawerName',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFF1C40F),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    actionText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.white70,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF1C40F), Color(0xFFE67E22)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFF1C40F).withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 36,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        setState(() {
                          _localShowTurnTransition = false;
                          if (_localTransitionToDraw) {
                            _startLocalTimer();
                          } else {
                            _countdownSeconds = 90;
                            _startLocalTimer();
                          }
                        });
                      },
                      child: Text(
                        readyButtonText,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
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
    );
  }

  // Local Scores HUD
  Widget _buildLocalScoreboard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: _activePlayers.map((id) {
                final score = _scoresMap[id] ?? 0;
                final isDrawer = _activeDrawerId == id;
                return Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDrawer
                              ? const Color(0xFFF1C40F)
                              : Colors.transparent,
                          boxShadow: isDrawer
                              ? [
                                  BoxShadow(
                                    color: const Color(
                                      0xFFF1C40F,
                                    ).withValues(alpha: 0.8),
                                    blurRadius: 4,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Column(
                        children: [
                          Text(
                            '玩家 $id',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.6),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '$score/5 分',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: isDrawer
                                  ? const Color(0xFFF1C40F)
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 6),
                      if (isDrawer)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFF1C40F,
                            ).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: const Color(
                                0xFFF1C40F,
                              ).withValues(alpha: 0.3),
                            ),
                          ),
                          child: const Text(
                            '画',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFF1C40F),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  // Online Scores HUD
  Widget _buildOnlineScoreboard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: _activePlayers.map((id) {
                final score = _scoresMap[id] ?? 0;
                final isDrawer = _activeDrawerId == id;
                final isMe = widget.myPlayer == id;

                return Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDrawer
                              ? const Color(0xFFF1C40F)
                              : (isMe
                                    ? const Color(0xFF3498DB)
                                    : Colors.transparent),
                          boxShadow: isDrawer
                              ? [
                                  BoxShadow(
                                    color: const Color(
                                      0xFFF1C40F,
                                    ).withValues(alpha: 0.8),
                                    blurRadius: 4,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : (isMe
                                    ? [
                                        BoxShadow(
                                          color: const Color(
                                            0xFF3498DB,
                                          ).withValues(alpha: 0.8),
                                          blurRadius: 4,
                                          spreadRadius: 1,
                                        ),
                                      ]
                                    : null),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Column(
                        children: [
                          Text(
                            isMe ? '我' : '玩家 $id',
                            style: TextStyle(
                              fontSize: 11,
                              color: isMe
                                  ? const Color(0xFF3498DB)
                                  : Colors.white.withValues(alpha: 0.6),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '$score/5 分',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: isDrawer
                                  ? const Color(0xFFF1C40F)
                                  : (isMe
                                        ? const Color(0xFF3498DB)
                                        : Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 6),
                      if (isDrawer)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFF1C40F,
                            ).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: const Color(
                                0xFFF1C40F,
                              ).withValues(alpha: 0.3),
                            ),
                          ),
                          child: const Text(
                            '画',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFF1C40F),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimerWidget() {
    Color timerColor = _countdownSeconds <= 15
        ? const Color(0xFFE74C3C)
        : const Color(0xFFF1C40F);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: timerColor.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: timerColor.withValues(alpha: 0.1),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hourglass_empty_rounded, size: 16, color: timerColor),
          const SizedBox(width: 4),
          Text(
            '${_countdownSeconds}s',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: timerColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCharacterSlots() {
    if (_secretWord.isEmpty) return const SizedBox();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(_secretWord.length, (index) {
        return Container(
          margin: const EdgeInsets.only(right: 6),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: const Center(
            child: Text(
              '?',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF3498DB),
              ),
            ),
          ),
        );
      }),
    );
  }

  // Local Mode header info
  Widget _buildLocalHeaderInfo(bool isDrawer) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.edit_note_rounded,
                      color: Colors.white60,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '画师：玩家 $_activeDrawerId（禁止写字）',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white60,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _buildCharacterSlots(),
                    const SizedBox(width: 12),
                    _isWordRevealed
                        ? TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 200),
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFFF1C40F,
                                    ).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFF1C40F),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Text(
                                    _secretWord,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFF1C40F),
                                    ),
                                  ),
                                ),
                              );
                            },
                          )
                        : ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.1,
                              ),
                              foregroundColor: const Color(0xFFF1C40F),
                              side: const BorderSide(
                                color: Color(0xFFF1C40F),
                                width: 1,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(
                              Icons.visibility_rounded,
                              size: 14,
                            ),
                            label: const Text(
                              '点击显词',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              setState(() {
                                _isWordRevealed = true;
                              });
                              Timer(const Duration(seconds: 2), () {
                                if (mounted) {
                                  setState(() {
                                    _isWordRevealed = false;
                                  });
                                }
                              });
                            },
                          ),
                  ],
                ),
              ],
            ),
          ),
          _buildTimerWidget(),
        ],
      ),
    );
  }

  // Online Mode header info
  Widget _buildOnlineHeaderInfo(bool isDrawer) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (isDrawer)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.edit_note_rounded,
                        color: Colors.white60,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        '请画出以下词语（禁止写字）：',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white60,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        _secretWord,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFF1C40F),
                          shadows: [
                            Shadow(color: Color(0xFFF1C40F), blurRadius: 8),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFF1C40F,
                          ).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(
                              0xFFF1C40F,
                            ).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          '${_secretWord.length} 字词',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFFF1C40F),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.help_outline_rounded,
                        color: Colors.white60,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        '请根据画作猜测词语：',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white60,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _buildCharacterSlots(),
                ],
              ),
            ),
          _buildTimerWidget(),
        ],
      ),
    );
  }

  // Canvas drawing container
  Widget _buildCanvasContainer(bool isInteractive) {
    final glowColor = isInteractive
        ? const Color(0xFFF1C40F)
        : const Color(0xFF3498DB);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: glowColor.withValues(alpha: 0.4), width: 2.0),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: 0.25),
            blurRadius: 16,
            spreadRadius: 2,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: AspectRatio(
          aspectRatio: 1.0, // 1:1 Aspect ratio to normalize coordinates
          child: LayoutBuilder(
            builder: (context, constraints) {
              final canvasSize = Size(
                constraints.maxWidth,
                constraints.maxHeight,
              );
              return Listener(
                onPointerDown: isInteractive
                    ? (event) {
                        setState(() => _isDrawing = true);
                        _handleDrawingStart(event.localPosition, canvasSize);
                      }
                    : null,
                onPointerMove: isInteractive
                    ? (event) {
                        if (_isDrawing) {
                          _handleDrawingUpdate(event.localPosition, canvasSize);
                        }
                      }
                    : null,
                onPointerUp: isInteractive
                    ? (event) {
                        setState(() => _isDrawing = false);
                        _handleDrawingEnd();
                      }
                    : null,
                onPointerCancel: isInteractive
                    ? (event) {
                        setState(() => _isDrawing = false);
                      }
                    : null,
                behavior: HitTestBehavior.opaque,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: DrawGuessPainter(points: _points),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  // Drawing tools toolbar
  Widget _buildDrawerToolbar() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Row(
            children: [
              // Brush/Eraser
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: _isEraser
                      ? const Color(0xFFF1C40F).withValues(alpha: 0.25)
                      : Colors.white.withValues(alpha: 0.08),
                  foregroundColor: _isEraser
                      ? const Color(0xFFF1C40F)
                      : Colors.white70,
                  side: BorderSide(
                    color: _isEraser
                        ? const Color(0xFFF1C40F).withValues(alpha: 0.6)
                        : Colors.white.withValues(alpha: 0.15),
                    width: 1.5,
                  ),
                  padding: const EdgeInsets.all(10),
                ),
                icon: Icon(
                  _isEraser
                      ? Icons.cleaning_services_rounded
                      : Icons.brush_rounded,
                  size: 20,
                ),
                onPressed: () {
                  setState(() {
                    _isEraser = !_isEraser;
                  });
                },
                tooltip: _isEraser ? '切换到画笔' : '切换到橡皮擦',
              ),
              const SizedBox(width: 8),

              // Thickness Slider
              Expanded(
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(21),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.15),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.line_weight_rounded,
                        size: 16,
                        color: Colors.white70,
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderThemeData(
                            activeTrackColor: const Color(0xFFF1C40F),
                            inactiveTrackColor: Colors.white24,
                            thumbColor: Colors.white,
                            overlayColor: const Color(
                              0xFFF1C40F,
                            ).withValues(alpha: 0.2),
                            trackHeight: 3.0,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                          ),
                          child: Slider(
                            value: _strokeWidth,
                            min: 2.0,
                            max: 20.0,
                            onChanged: (val) {
                              setState(() {
                                _strokeWidth = val;
                              });
                            },
                          ),
                        ),
                      ),
                      Text(
                        '${_strokeWidth.toInt()}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Undo
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  foregroundColor: Colors.white70,
                  disabledForegroundColor: Colors.white24,
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.15),
                    width: 1.5,
                  ),
                  padding: const EdgeInsets.all(10),
                ),
                icon: const Icon(Icons.undo_rounded, size: 20),
                onPressed: _points.isEmpty ? null : _undoLastStroke,
                tooltip: '撤销',
              ),
              const SizedBox(width: 6),

              // Clear
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  foregroundColor: const Color(0xFFE74C3C),
                  disabledForegroundColor: Colors.white24,
                  side: BorderSide(
                    color: _points.isEmpty
                        ? Colors.white.withValues(alpha: 0.15)
                        : const Color(0xFFE74C3C).withValues(alpha: 0.4),
                    width: 1.5,
                  ),
                  padding: const EdgeInsets.all(10),
                ),
                icon: const Icon(Icons.delete_sweep_rounded, size: 20),
                onPressed: _points.isEmpty ? null : _clearCanvas,
                tooltip: '清空画布',
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),
        // Finished button in Local Mode is removed for real-time guessing
      ],
    );
  }

  // Local Mode: Guess panel with scrollable guess list and auto verification
  Widget _buildLocalGuesserPanel() {
    final guessers = _activePlayers
        .where((id) => id != _activeDrawerId)
        .toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Guesser selection tabs (only if there are multiple guessers)
          if (guessers.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: guessers.map((id) {
                  final isSelected = _localActiveGuesserId == id;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _localActiveGuesserId = id;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: isSelected
                            ? const LinearGradient(
                                colors: [Color(0xFF3498DB), Color(0xFF2980B9)],
                              )
                            : null,
                        color: isSelected
                            ? null
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF3498DB).withValues(alpha: 0.5)
                              : Colors.white.withValues(alpha: 0.12),
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        '玩家 $id 答题',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isSelected ? Colors.white : Colors.white70,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 6),
          ],

          // Chat history log for local guesses
          Container(
            height: 90,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ListView.builder(
                controller: _chatScrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                itemCount: _chatLogs.length,
                itemBuilder: (context, index) {
                  final log = _chatLogs[index];
                  final sender = log['sender'] as int;
                  final text = log['text'] as String;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2.0),
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                        ),
                        children: [
                          TextSpan(
                            text: '玩家 $sender 猜测：',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF3498DB),
                            ),
                          ),
                          TextSpan(text: text),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          const SizedBox(height: 10),

          // Guess Input Row
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _guessController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: '输入玩家 $_localActiveGuesserId 的猜测...',
                    hintStyle: const TextStyle(
                      color: Colors.white38,
                      fontSize: 13,
                    ),
                    fillColor: Colors.white.withValues(alpha: 0.06),
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFF3498DB),
                        width: 1.5,
                      ),
                    ),
                  ),
                  onSubmitted: (_) => _submitLocalGuess(),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF3498DB), Color(0xFF2980B9)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF3498DB).withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                  ),
                  onPressed: _submitLocalGuess,
                  child: const Text(
                    '猜测',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Hint
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                  padding: const EdgeInsets.all(10),
                ),
                icon: const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: Color(0xFFF1C40F),
                  size: 20,
                ),
                onPressed: _showLocalHint,
                tooltip: '提示首字',
              ),
              const SizedBox(width: 6),
              // Skip
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  foregroundColor: const Color(0xFFE74C3C),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                  padding: const EdgeInsets.all(10),
                ),
                icon: const Icon(Icons.skip_next_rounded, size: 20),
                onPressed: _skipLocalRound,
                tooltip: '跳过此题',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOnlineChatLogView() {
    return _buildGlassCard(
      borderRadius: 16,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ListView.builder(
          controller: _chatScrollController,
          padding: const EdgeInsets.all(12),
          itemCount: _chatLogs.length,
          itemBuilder: (context, index) {
            final log = _chatLogs[index];
            if (log['isSystem'] as bool) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6.0),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1C40F).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFF1C40F).withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      log['text'] as String,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFF1C40F),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              );
            }

            final sender = log['sender'] as int;
            final isMe = widget.myPlayer == sender;
            final text = log['text'] as String;

            return Align(
              alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: isMe
                      ? LinearGradient(
                          colors: [
                            const Color(0xFFE67E22).withValues(alpha: 0.25),
                            const Color(0xFFD35400).withValues(alpha: 0.15),
                          ],
                        )
                      : null,
                  color: isMe ? null : Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isMe ? 16 : 0),
                    bottomRight: Radius.circular(isMe ? 0 : 16),
                  ),
                  border: Border.all(
                    color: isMe
                        ? const Color(0xFFE67E22).withValues(alpha: 0.35)
                        : Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 14, color: Colors.white),
                    children: [
                      TextSpan(
                        text: isMe ? '我猜测：' : '玩家 $sender 猜测：',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isMe
                              ? const Color(0xFFF1C40F)
                              : const Color(0xFF3498DB),
                        ),
                      ),
                      TextSpan(text: text),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // Online Mode: Guess panel (Log history + input)
  Widget _buildOnlineGuesserPanel() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        children: [
          SizedBox(height: 140, child: _buildOnlineChatLogView()),
          const SizedBox(height: 10),
          // Guess Input
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _guessController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: '输入你的猜测...',
                    hintStyle: const TextStyle(
                      color: Colors.white38,
                      fontSize: 14,
                    ),
                    fillColor: Colors.white.withValues(alpha: 0.06),
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFF3498DB),
                        width: 1.5,
                      ),
                    ),
                  ),
                  onSubmitted: (_) => _submitOnlineGuess(),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE67E22), Color(0xFFD35400)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFE67E22).withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  onPressed: _submitOnlineGuess,
                  child: const Text(
                    '猜测',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Hint
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                  padding: const EdgeInsets.all(12),
                ),
                icon: const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: Color(0xFFF1C40F),
                  size: 20,
                ),
                onPressed: _showOnlineHint,
                tooltip: '提示首字',
              ),
              const SizedBox(width: 6),
              // Skip
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  foregroundColor: const Color(0xFFE74C3C),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                  padding: const EdgeInsets.all(12),
                ),
                icon: const Icon(Icons.skip_next_rounded, size: 20),
                onPressed: _skipOnlineRound,
                tooltip: '跳过此题',
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // VICTORY PODIUM VIEW (颁奖台)
  // ==========================================

  Widget _buildVictoryPodium() {
    // Sort players by score in descending order
    final sortedPlayerIds = List<int>.from(_activePlayers);
    sortedPlayerIds.sort(
      (a, b) => (_scoresMap[b] ?? 0).compareTo(_scoresMap[a] ?? 0),
    );

    // Get rankings (1st, 2nd, 3rd, 4th)
    final int firstPlaceId = sortedPlayerIds[0];
    final int secondPlaceId = sortedPlayerIds.length > 1
        ? sortedPlayerIds[1]
        : 0;
    final int thirdPlaceId = sortedPlayerIds.length > 2
        ? sortedPlayerIds[2]
        : 0;
    final int fourthPlaceId = sortedPlayerIds.length > 3
        ? sortedPlayerIds[3]
        : 0;

    return Center(
      child: Container(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Victory Title
            const Text(
              '👑 游戏大赢家 👑',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: Color(0xFFF1C40F),
                letterSpacing: 3,
                shadows: [Shadow(color: Color(0xFFF39C12), blurRadius: 12)],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '恭喜 玩家 $firstPlaceId 获得最终胜利！',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 40),

            // Podium Card
            Expanded(
              child: _buildGlassCard(
                borderRadius: 24,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // 2nd Place
                      if (secondPlaceId > 0)
                        Expanded(
                          child: _buildPodiumColumn(
                            playerId: secondPlaceId,
                            rank: 2,
                            score: _scoresMap[secondPlaceId] ?? 0,
                            color: const Color(0xFFBDC3C7),
                            height: 120.0,
                          ),
                        ),

                      // 1st Place
                      Expanded(
                        child: _buildPodiumColumn(
                          playerId: firstPlaceId,
                          rank: 1,
                          score: _scoresMap[firstPlaceId] ?? 0,
                          color: const Color(0xFFF1C40F),
                          height: 170.0,
                        ),
                      ),

                      // 3rd Place
                      if (thirdPlaceId > 0)
                        Expanded(
                          child: _buildPodiumColumn(
                            playerId: thirdPlaceId,
                            rank: 3,
                            score: _scoresMap[thirdPlaceId] ?? 0,
                            color: const Color(0xFFE67E22),
                            height: 90.0,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // 4th Place list if exists
            if (fourthPlaceId > 0) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.military_tech_rounded,
                      color: Colors.blueGrey,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '第 4 名: 玩家 $fourthPlaceId (${_scoresMap[fourthPlaceId] ?? 0}分)',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 32),

            // Bottom triggers
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () {
                      _countdownTimer?.cancel();
                      if (widget.networkService != null) {
                        widget.networkService!.dispose();
                      }
                      Navigator.of(context).pop();
                    },
                    child: const Text(
                      '返回大厅',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                if (widget.isLocalMode || widget.isCreator) ...[
                  const SizedBox(width: 16),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFE67E22), Color(0xFFD35400)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFE67E22,
                            ).withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        onPressed: () {
                          setState(() {
                            _isGameOver = false;
                          });
                          if (widget.isLocalMode) {
                            _startLocalGame();
                          } else {
                            _restartOnlineGame();
                          }
                        },
                        child: const Text(
                          '再来一局',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPodiumColumn({
    required int playerId,
    required int rank,
    required int score,
    required Color color,
    required double height,
  }) {
    final nameText = widget.isLocalMode
        ? '玩家 $playerId'
        : (widget.myPlayer == playerId ? '我' : '玩家 $playerId');

    // Gradient definitions for ranking columns
    final Gradient columnGradient;
    if (rank == 1) {
      columnGradient = const LinearGradient(
        colors: [Color(0xFFF1C40F), Color(0xFFE67E22)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );
    } else if (rank == 2) {
      columnGradient = LinearGradient(
        colors: [
          const Color(0xFFBDC3C7),
          const Color(0xFFBDC3C7).withValues(alpha: 0.4),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );
    } else {
      columnGradient = LinearGradient(
        colors: [
          const Color(0xFFE67E22),
          const Color(0xFFD35400).withValues(alpha: 0.4),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Trophy/Medal icon on top
        if (rank == 1)
          const Icon(
            Icons.emoji_events_rounded,
            color: Color(0xFFF1C40F),
            size: 40,
          )
        else if (rank == 2)
          const Icon(
            Icons.military_tech_rounded,
            color: Color(0xFFBDC3C7),
            size: 32,
          )
        else
          const Icon(
            Icons.military_tech_rounded,
            color: Color(0xFFE67E22),
            size: 28,
          ),

        const SizedBox(height: 8),

        // Name & Score labels
        Text(
          nameText,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontSize: 13,
          ),
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          '$score分',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: color,
            fontSize: 16,
            shadows: [
              Shadow(color: color.withValues(alpha: 0.5), blurRadius: 6),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Column bar
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 6),
          height: height,
          decoration: BoxDecoration(
            gradient: columnGradient,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
            border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Center(
            child: Text(
              '$rank',
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: Colors.white70,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // DIALOGS & HELPER METHODS
  // ==========================================

  void _showLocalHint() {
    HapticFeedback.lightImpact();
    if (_secretWord.isNotEmpty) {
      final firstChar = _secretWord.substring(0, 1);
      CustomToast.showInfo(context, '首字提示：【 $firstChar 】');
    }
  }

  void _showOnlineHint() {
    HapticFeedback.lightImpact();
    if (_secretWord.isNotEmpty) {
      final firstChar = _secretWord.substring(0, 1);
      CustomToast.showInfo(context, '首字提示：【 $firstChar 】');
    }
  }

  void _showVictoryDialog() {
    _dismissResultDialog();
    _isResultDialogOpen = true;
    _recordMatch();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            '👑 终极大赢家 👑',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 24,
              color: Color(0xFFF1C40F),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '玩家 $_winnerPlayerId 达到了 5 分，赢得了比赛！',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              const Text('点击查看颁奖台与最终排名。', style: TextStyle(color: Colors.grey)),
            ],
          ),
          actions: [
            Center(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2C3E50),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: const Text(
                  '查看颁奖台',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        );
      },
    ).then((_) {
      _isResultDialogOpen = false;
    });
  }

  void _recordMatch() {
    if (_matchRecorded) return;
    _matchRecorded = true;
    final isOnline = !widget.isLocalMode;
    final result = isOnline
        ? (widget.myPlayer == _winnerPlayerId
              ? MatchResult.win
              : MatchResult.loss)
        : MatchResult.completed;

    unawaited(
      MatchRecordStore.instance.addRecord(
        gameType: 'draw_guess',
        gameTitle: '你画我猜',
        mode: isOnline ? '在线联机' : '同屏派对',
        result: result,
        detail: '玩家 $_winnerPlayerId 达到 5 分',
        moves: _round,
      ),
    );
  }

  Future<bool> _showExitConfirmationDialog() async {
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
          content: const Text('您确定要退出你画我猜游戏吗？当前局所有计分将清空。'),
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
                '退出',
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
}

// CustomPainter to draw points smoothly using a drawing algorithm
class DrawGuessPainter extends CustomPainter {
  final List<DrawingPoint> points;

  DrawGuessPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final bgPaint = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    for (int i = 0; i < points.length - 1; i++) {
      final pCurrent = points[i];
      final pNext = points[i + 1];

      if (pCurrent.offset != null && pNext.offset != null) {
        final paint = Paint()
          ..color = pCurrent.color
          ..strokeCap = StrokeCap.round
          ..strokeWidth = pCurrent.strokeWidth;

        final p1 = Offset(
          pCurrent.offset!.dx * size.width,
          pCurrent.offset!.dy * size.height,
        );
        final p2 = Offset(
          pNext.offset!.dx * size.width,
          pNext.offset!.dy * size.height,
        );

        canvas.drawLine(p1, p2, paint);
      } else if (pCurrent.offset != null && pNext.offset == null) {
        final paint = Paint()
          ..color = pCurrent.color
          ..style = PaintingStyle.fill;

        final p = Offset(
          pCurrent.offset!.dx * size.width,
          pCurrent.offset!.dy * size.height,
        );
        canvas.drawCircle(p, pCurrent.strokeWidth / 2, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DrawGuessPainter oldDelegate) => true;
}
