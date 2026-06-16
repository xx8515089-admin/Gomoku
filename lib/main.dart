import 'package:flutter/material.dart';
import 'dart:async';
import 'game_logic.dart';
import 'board_widget.dart';
import 'network_service.dart';
import 'models/match_record.dart';
import 'pages/main_navigation_page.dart';
import 'services/match_record_store.dart';
import 'widgets/chess_voice_service.dart';
import 'widgets/custom_toast.dart';

void main() {
  runApp(const GomokuApp());
}

class GomokuApp extends StatelessWidget {
  const GomokuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '五子棋联机版 Gomoku',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF22D3EE),
          brightness: Brightness.dark,
        ),
        primaryColor: const Color(0xFF22D3EE),
        scaffoldBackgroundColor: const Color(0xFF101218),
        fontFamily: 'Inter',
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0xFF181B24),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: const Color(0xFF22D3EE).withValues(alpha: 0.24),
            ),
          ),
          titleTextStyle: const TextStyle(
            color: Color(0xFFF4F7FB),
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: 0,
          ),
          contentTextStyle: const TextStyle(
            color: Color(0xFFA6B0C2),
            fontSize: 14,
            height: 1.42,
            letterSpacing: 0,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF22D3EE),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: 0,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
      home: const MainNavigationPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class GamePage extends StatefulWidget {
  final NetworkService networkService;
  final String roomId;
  final int myPlayer;
  final bool isCreator;

  const GamePage({
    super.key,
    required this.networkService,
    required this.roomId,
    required this.myPlayer,
    required this.isCreator,
  });

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  final GameLogic _gameLogic = GameLogic();
  bool _opponentJoined = false;

  static const int _totalTimeLimit = 15 * 60;
  static const int _stepTimeLimit = 60;

  int _myTotalTime = _totalTimeLimit;
  int _opponentTotalTime = _totalTimeLimit;
  int _stepTime = _stepTimeLimit;
  Timer? _timer;

  // Game Elapsed Stopwatch
  Timer? _gameDurationTimer;
  int _gameDurationSeconds = 0;
  bool _matchRecorded = false;

  // Chat States
  final List<String> _quickChats = [
    '你好，很高兴和你对决！',
    '快点吧，我等得花儿都谢了。',
    '承让承让，这局我赢定啦！',
    '棋逢对手，这局真精彩！',
    '哎呀，手滑了，别见怪。',
    '速战速决吧，出招！',
    '大意了，居然没看到这一步！',
    '好棋，佩服佩服！',
  ];
  final List<Map<String, dynamic>> _chatMessages = [];
  String? _myLatestChat;
  String? _opponentLatestChat;
  Timer? _myChatBubbleTimer;
  Timer? _opponentChatBubbleTimer;

  // Pop Safety State
  bool _canPop = false;

  @override
  void initState() {
    super.initState();
    _opponentJoined = !widget.isCreator;
    _setupNetworkListeners();
    if (_opponentJoined) {
      _startTimer();
      _startGameDurationTimer();
    }
  }

  String _formatTime(int seconds) {
    int m = seconds ~/ 60;
    int s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void _exitPage() {
    if (Navigator.of(context).canPop()) {
      setState(() {
        _canPop = true;
      });
      Navigator.of(context).pop();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (!_gameLogic.gameActive || !_opponentJoined) {
        timer.cancel();
        return;
      }

      setState(() {
        _stepTime--;
        if (_gameLogic.currentPlayer == widget.myPlayer) {
          _myTotalTime--;
        } else {
          _opponentTotalTime--;
        }
      });

      if (_stepTime <= 0 ||
          (_gameLogic.currentPlayer == widget.myPlayer && _myTotalTime <= 0)) {
        timer.cancel();
        if (_gameLogic.currentPlayer == widget.myPlayer) {
          widget.networkService.sendResign();
          setState(() {
            _gameLogic.gameActive = false;
          });
          _showTimeoutDialog();
        }
      } else if (_gameLogic.currentPlayer != widget.myPlayer &&
          _opponentTotalTime <= 0) {
        timer.cancel();
      }
    });
  }

  void _startGameDurationTimer() {
    _gameDurationTimer?.cancel();
    _gameDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (!_gameLogic.gameActive || !_opponentJoined) {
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
    if (_gameLogic.gameActive && _opponentJoined) {
      _startGameDurationTimer();
    }
  }

  void _recordMatch(MatchResult result, String detail) {
    if (_matchRecorded) return;
    _matchRecorded = true;
    unawaited(
      MatchRecordStore.instance.addRecord(
        gameType: 'gomoku',
        gameTitle: '五子棋',
        mode: '在线联机',
        result: result,
        detail: detail,
        durationSeconds: _gameDurationSeconds,
        moves: _gameLogic.moveHistory.length,
      ),
    );
  }

  void _showTimeoutDialog() {
    _recordMatch(MatchResult.loss, '本方超时自动认输');
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('提示'),
          content: const Text('你已超时，自动认输'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _exitPage();
              },
              child: const Text('退出房间'),
            ),
          ],
        );
      },
    );
  }

  void _sendChat(String message) {
    final text = message.trim();
    if (text.isEmpty) return;
    widget.networkService.sendChat(text);
    _showLocalChatMessage(text);
  }

  void _showLocalChatMessage(String message) {
    if (!mounted) return;
    setState(() {
      _chatMessages.add({
        'sender': widget.myPlayer,
        'message': message,
        'time': DateTime.now(),
      });
      _myLatestChat = message;
    });
    _myChatBubbleTimer?.cancel();
    _myChatBubbleTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _myLatestChat = null;
        });
      }
    });
  }

  void _showChatDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final textController = TextEditingController();
        void submitMessage() {
          final text = textController.text.trim();
          if (text.isEmpty) return;
          _sendChat(text);
          Navigator.pop(context);
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '快捷常用语',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _quickChats.map((chat) {
                      return ActionChip(
                        label: Text(chat),
                        onPressed: () {
                          _sendChat(chat);
                          Navigator.pop(context);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 15),
                  const Divider(),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: textController,
                          minLines: 1,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText: '输入自定义消息...',
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => submitMessage(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFC0392B),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: submitMessage,
                          icon: const Icon(Icons.send_rounded, size: 20),
                          tooltip: '发送',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _setupNetworkListeners() {
    widget.networkService.onOpponentJoined = () {
      if (mounted) {
        setState(() {
          _opponentJoined = true;
        });
        if (widget.isCreator) {
          widget.networkService.initGame('gomoku', null);
        }
        _startTimer();
        _resetGameDurationTimer();
        CustomToast.showSuccess(context, '对手已加入，对局开始！');
      }
    };

    widget.networkService.onMoveReceived = (row, col) {
      if (mounted) {
        if (_gameLogic.makeMove(row, col)) {
          setState(() {});
          if (_gameLogic.checkWin(row, col)) {
            _timer?.cancel();
            _pauseGameDurationTimer();
            _gameLogic.gameActive = false;
            ChessVoiceService.announceGomokuWin();
            setState(() {}); // Rebuild to show winning highlight
            Timer(const Duration(milliseconds: 1500), () {
              if (mounted) {
                _showWinDialog(_gameLogic.currentPlayer);
              }
            });
          } else if (_gameLogic.moveHistory.length ==
              GameLogic.boardSize * GameLogic.boardSize) {
            _timer?.cancel();
            _pauseGameDurationTimer();
            _gameLogic.gameActive = false;
            setState(() {});
            Timer(const Duration(milliseconds: 1500), () {
              if (mounted) {
                _showDrawDialog();
              }
            });
          } else {
            _stepTime = _stepTimeLimit;
            _gameLogic.switchPlayer();
            setState(() {});
            _startTimer();
          }
        }
      }
    };

    widget.networkService.onRestartReceived = () {
      if (mounted) {
        setState(() {
          _myTotalTime = _totalTimeLimit;
          _opponentTotalTime = _totalTimeLimit;
          _stepTime = _stepTimeLimit;
          _gameLogic.reset();
          _matchRecorded = false;
          _startTimer();
          _resetGameDurationTimer();
        });
        CustomToast.showInfo(context, '对手重新开始了游戏！');
      }
    };

    widget.networkService.onOpponentLeft = () {
      if (mounted) {
        CustomToast.showWarning(context, '对手已退出或重连超时，对局解散！');
        _exitPage();
      }
    };

    widget.networkService.onOpponentDisconnected = () {
      if (mounted) {
        setState(() {
          _opponentJoined = false; // This pauses the timer
          _timer?.cancel();
          _pauseGameDurationTimer();
        });
        CustomToast.showWarning(context, '对手掉线，等待重连中...');
      }
    };

    widget.networkService.onReconnected = (wasLocal) {
      if (mounted) {
        setState(() {
          _opponentJoined = true;
        });
        _startTimer();
        _startGameDurationTimer();
        CustomToast.showSuccess(context, '连接恢复！');
      }
    };

    widget.networkService.onUndoRequest = () {
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            return AlertDialog(
              title: const Text('提示'),
              content: const Text('对手请求悔棋，是否同意？'),
              actions: [
                TextButton(
                  onPressed: () {
                    widget.networkService.sendUndoResponse(false);
                    Navigator.of(context).pop();
                  },
                  child: const Text('拒绝'),
                ),
                TextButton(
                  onPressed: () {
                    widget.networkService.sendUndoResponse(true);
                    setState(() {
                      _stepTime = _stepTimeLimit;
                      _gameLogic.executeUndo();
                      _startTimer();
                    });
                    Navigator.of(context).pop();
                  },
                  child: const Text('同意'),
                ),
              ],
            );
          },
        );
      }
    };

    widget.networkService.onUndoResponse = (agreed) {
      if (mounted) {
        if (agreed) {
          CustomToast.showSuccess(context, '对手同意了悔棋！');
          setState(() {
            _stepTime = _stepTimeLimit;
            _gameLogic.executeUndo();
            _startTimer();
          });
        } else {
          CustomToast.showError(context, '对手拒绝了你的悔棋请求。');
        }
      }
    };

    widget.networkService.onResign = (reason) {
      if (mounted) {
        setState(() {
          _timer?.cancel();
          _pauseGameDurationTimer();
          _gameLogic.gameActive = false;
        });
        _recordMatch(MatchResult.win, '对手认输');
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            return AlertDialog(
              title: const Text('你赢了！🎉'),
              content: const Text('对手已认输，是否再来一局？'),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _exitPage();
                  },
                  child: const Text('退出房间'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _requestRestart();
                  },
                  child: const Text('再来一局'),
                ),
              ],
            );
          },
        );
      }
    };

    widget.networkService.onRoomDisbanded = (message) {
      if (mounted) {
        _timer?.cancel();
        _pauseGameDurationTimer();
        CustomToast.showWarning(context, message);
        _exitPage();
      }
    };

    widget.networkService.onChatReceived = (message, senderPlayer) {
      if (mounted) {
        setState(() {
          _chatMessages.add({
            'sender': senderPlayer,
            'message': message,
            'time': DateTime.now(),
          });

          if (senderPlayer != widget.myPlayer) {
            _opponentLatestChat = message;
            _opponentChatBubbleTimer?.cancel();
            _opponentChatBubbleTimer = Timer(const Duration(seconds: 4), () {
              if (mounted) {
                setState(() {
                  _opponentLatestChat = null;
                });
              }
            });
          } else {
            _myLatestChat = message;
            _myChatBubbleTimer?.cancel();
            _myChatBubbleTimer = Timer(const Duration(seconds: 4), () {
              if (mounted) {
                setState(() {
                  _myLatestChat = null;
                });
              }
            });
          }
        });
      }
    };
  }

  void _handleTap(int row, int col) {
    if (!_opponentJoined) {
      CustomToast.showInfo(context, '等待对手加入中...');
      return;
    }

    if (_gameLogic.currentPlayer != widget.myPlayer) {
      return; // Not my turn
    }

    if (_gameLogic.makeMove(row, col)) {
      widget.networkService.makeMove(row, col);
      setState(() {});
      if (_gameLogic.checkWin(row, col)) {
        _timer?.cancel();
        _pauseGameDurationTimer();
        _gameLogic.gameActive = false;
        ChessVoiceService.announceGomokuWin();
        setState(() {}); // Rebuild to show winning highlight
        Timer(const Duration(milliseconds: 1500), () {
          if (mounted) {
            _showWinDialog(_gameLogic.currentPlayer);
          }
        });
      } else if (_gameLogic.moveHistory.length ==
          GameLogic.boardSize * GameLogic.boardSize) {
        _timer?.cancel();
        _pauseGameDurationTimer();
        _gameLogic.gameActive = false;
        setState(() {});
        Timer(const Duration(milliseconds: 1500), () {
          if (mounted) {
            _showDrawDialog();
          }
        });
      } else {
        _stepTime = _stepTimeLimit;
        _gameLogic.switchPlayer();
        setState(() {});
        _startTimer();
      }
    }
  }

  void _requestRestart() {
    widget.networkService.restartGame();
    setState(() {
      _myTotalTime = _totalTimeLimit;
      _opponentTotalTime = _totalTimeLimit;
      _stepTime = _stepTimeLimit;
      _gameLogic.reset();
      _matchRecorded = false;
      _startTimer();
      _resetGameDurationTimer();
    });
  }

  void _showWinDialog(int player) {
    final isMe = player == widget.myPlayer;
    _recordMatch(
      isMe ? MatchResult.win : MatchResult.loss,
      isMe ? '你赢得本局' : '对手赢得本局',
    );
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            isMe ? '你赢了！ 🎉' : '你输了... 😢',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: player == 1 ? Colors.black : Colors.grey[700],
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // close dialog
                _exitPage(); // exit page
              },
              child: const Text(
                '退出房间',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2C3E50),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                _requestRestart();
              },
              child: const Text('再来一局', style: TextStyle(fontSize: 18)),
            ),
          ],
        );
      },
    );
  }

  void _showDrawDialog() {
    _recordMatch(MatchResult.draw, '棋盘已满，双方平局');
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Column(
            children: [
              Icon(Icons.balance, size: 50, color: Colors.orange),
              SizedBox(height: 12),
              Text(
                '平局 🤝',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          content: const Text(
            '棋局已满，双方平局。',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // close dialog
                _exitPage(); // exit page
              },
              child: const Text(
                '退出房间',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2C3E50),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                _requestRestart();
              },
              child: const Text('再来一局', style: TextStyle(fontSize: 18)),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _gameDurationTimer?.cancel();
    _myChatBubbleTimer?.cancel();
    _opponentChatBubbleTimer?.cancel();
    widget.networkService.dispose();
    super.dispose();
  }

  Future<bool> _showExitConfirmationDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        String contentText;
        if (_gameLogic.gameActive) {
          contentText = '您当前还在对局中，强行退出将自动认输。确定要退出吗？';
        } else {
          contentText = '对局已结束，返回大厅将会解散当前房间。确定要返回吗？';
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            '退出提示',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Text(
            contentText,
            style: const TextStyle(color: Colors.black87),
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
                          _requestRestart();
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
                          if (!_gameLogic.gameActive || !_opponentJoined) {
                            return;
                          }
                          showDialog(
                            context: context,
                            builder: (context) {
                              return AlertDialog(
                                title: const Text('提示'),
                                content: const Text('确定要认输吗？'),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    child: const Text('取消'),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      widget.networkService.sendResign();
                                      setState(() {
                                        _gameLogic.gameActive = false;
                                        _timer?.cancel();
                                        _pauseGameDurationTimer();
                                      });
                                      Navigator.of(context).pop();
                                      CustomToast.showInfo(context, '你认输了');
                                    },
                                    child: const Text(
                                      '确定',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ],
                              );
                            },
                          );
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
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildVSPlayerCard() {
    final bool isMyTurn = _gameLogic.currentPlayer == widget.myPlayer;

    final String myTurnStatus = !_opponentJoined
        ? '等待中...'
        : (isMyTurn ? '你的回合 (${_stepTime}s)' : '等待中...');
    final String opponentTurnStatus = !_opponentJoined
        ? '思考中...'
        : (!isMyTurn ? '思考中... (${_stepTime}s)' : '等待中...');

    final isMyColorBlack = widget.myPlayer == 1;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          // Me (Left)
          Expanded(
            child: Row(
              children: [
                // Avatar (Black/White stone)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.3, -0.3),
                      radius: 0.8,
                      colors: isMyColorBlack
                          ? [const Color(0xFF555555), const Color(0xFF000000)]
                          : [const Color(0xFFFFFFFF), const Color(0xFFDDDDDD)],
                    ),
                    border: Border.all(
                      color: (_opponentJoined && isMyTurn)
                          ? const Color(0xFFFFD700)
                          : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: [
                      if (_opponentJoined && isMyTurn)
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
                      Row(
                        children: [
                          const Text(
                            '我',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            isMyColorBlack ? '(黑子)' : '(白子)',
                            style: TextStyle(
                              color: isMyColorBlack
                                  ? Colors.grey
                                  : Colors.white60,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _opponentJoined
                            ? '时间 ${_formatTime(_myTotalTime)}'
                            : '等待对手...',
                        style: TextStyle(
                          color: (_opponentJoined && isMyTurn)
                              ? Colors.white70
                              : Colors.white30,
                          fontSize: 10,
                        ),
                      ),
                      if (_opponentJoined) ...[
                        const SizedBox(height: 2),
                        Text(
                          myTurnStatus,
                          style: TextStyle(
                            color: isMyTurn
                                ? Colors.greenAccent
                                : Colors.white24,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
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

          // Opponent (Right)
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            !isMyColorBlack ? '(黑子)' : '(白子)',
                            style: TextStyle(
                              color: !isMyColorBlack
                                  ? Colors.grey
                                  : Colors.white60,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Text(
                            '对手',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _opponentJoined
                            ? '时间 ${_formatTime(_opponentTotalTime)}'
                            : '未加入',
                        style: TextStyle(
                          color: (_opponentJoined && !isMyTurn)
                              ? Colors.white70
                              : Colors.white30,
                          fontSize: 10,
                        ),
                      ),
                      if (_opponentJoined) ...[
                        const SizedBox(height: 2),
                        Text(
                          opponentTurnStatus,
                          style: TextStyle(
                            color: !isMyTurn
                                ? Colors.greenAccent
                                : Colors.white24,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Avatar (Black/White stone)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.3, -0.3),
                      radius: 0.8,
                      colors: !isMyColorBlack
                          ? [const Color(0xFF555555), const Color(0xFF000000)]
                          : [const Color(0xFFFFFFFF), const Color(0xFFDDDDDD)],
                    ),
                    border: Border.all(
                      color: (_opponentJoined && !isMyTurn)
                          ? const Color(0xFFFFD700)
                          : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: [
                      if (_opponentJoined && !isMyTurn)
                        BoxShadow(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                    ],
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

  Widget _buildSpeechBubble(String text, {required bool isLeft}) {
    return Material(
      elevation: 6,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(12),
          topRight: const Radius.circular(12),
          bottomRight: isLeft
              ? const Radius.circular(12)
              : const Radius.circular(0),
          bottomLeft: isLeft
              ? const Radius.circular(0)
              : const Radius.circular(12),
        ),
        side: const BorderSide(color: Color(0xFFE6C594), width: 1.5),
      ),
      color: const Color(0xFFFFF9E6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.chat_bubble_outline_rounded,
              size: 14,
              color: Color(0xFF8E6A3B),
            ),
            const SizedBox(width: 6),
            Text(
              text,
              style: const TextStyle(
                color: Color(0xFF5C4017),
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isMyTurn = _gameLogic.currentPlayer == widget.myPlayer;

    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _showExitConfirmationDialog();
        if (shouldPop && context.mounted) {
          if (_gameLogic.gameActive && _opponentJoined) {
            widget.networkService.sendResign();
          }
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
                              if (_gameLogic.gameActive && _opponentJoined) {
                                widget.networkService.sendResign();
                              }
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

                        // Center: Room Title + Stopwatch Pill
                        Column(
                          children: [
                            Text(
                              '房间: ${widget.roomId}',
                              style: const TextStyle(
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
                                    _formatTime(_gameDurationSeconds),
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
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _buildVSPlayerCard(),
                        if (_opponentLatestChat != null)
                          Positioned(
                            top: 50,
                            right: 12,
                            child: _buildSpeechBubble(
                              _opponentLatestChat!,
                              isLeft: false,
                            ),
                          ),
                        if (_myLatestChat != null)
                          Positioned(
                            top: 50,
                            left: 12,
                            child: _buildSpeechBubble(
                              _myLatestChat!,
                              isLeft: true,
                            ),
                          ),
                      ],
                    ),
                  ),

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
                        // Button 1: Undo (悔棋)
                        _buildFooterButton(
                          icon: Icons.undo_rounded,
                          label: '悔棋',
                          bgColor: const Color(0xFF1E1C2F),
                          textColor: const Color(0xFFB0B0C0),
                          onTap:
                              (!isMyTurn &&
                                  _gameLogic.moveHistory.isNotEmpty &&
                                  _opponentJoined)
                              ? () {
                                  widget.networkService.sendUndoRequest();
                                  CustomToast.showInfo(
                                    context,
                                    '已发送悔棋请求，等待同意...',
                                  );
                                }
                              : null,
                        ),
                        const SizedBox(width: 12),
                        // Button 2: Chat (聊天)
                        _buildFooterButton(
                          icon: Icons.chat_bubble_outline_rounded,
                          label: '聊天',
                          bgColor: const Color(0xFF2A2315),
                          textColor: const Color(0xFFFFB800),
                          onTap: _opponentJoined ? _showChatDialog : null,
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
