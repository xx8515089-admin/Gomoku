import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:ui';
import 'dart:math';
import '../chess/chess_piece.dart';
import '../chess/chess_level.dart';
import '../chess/chess_engine.dart';
import '../chess/blind_chess_turn.dart';
import '../chess/chess_board.dart';
import '../widgets/custom_toast.dart';
import '../widgets/chess_voice_service.dart';
import '../lobby_page.dart';
import '../models/match_record.dart';
import '../network_service.dart';
import '../services/match_record_store.dart';

enum GameMode {
  menu,
  doublePlayer,
  aiBattle,
  endgame,
  onlinePlayer,
  dailyChallenge,
  blindChess,
}

class ChessPage extends StatefulWidget {
  final NetworkService? networkService;
  final String? roomId;
  final int? myPlayer; // 1 for Red, 2 for Black
  final bool? isCreator;
  final String onlineGameMode;
  final Map<String, dynamic>? initialConfig;

  const ChessPage({
    super.key,
    this.networkService,
    this.roomId,
    this.myPlayer,
    this.isCreator,
    this.onlineGameMode = 'chess',
    this.initialConfig,
  });

  @override
  State<ChessPage> createState() => _ChessPageState();
}

class _ChessPageState extends State<ChessPage>
    with SingleTickerProviderStateMixin {
  GameMode _currentMode = GameMode.menu;
  bool _canPop = false;

  // Game States
  List<List<ChessPiece?>> _board = List.generate(
    10,
    (_) => List.filled(9, null),
  );
  ChessColor _turn = ChessColor.red;
  ChessPosition? _selectedPosition;
  List<ChessPosition> _validMoves = [];
  final List<List<List<ChessPiece?>>> _history =
      []; // History of board states for Undo
  final List<Set<String>> _blindHiddenHistory = [];
  final List<ChessColor> _turnHistory = []; // History of turns for Undo
  final List<int> _redChecksHistory = []; // History of Red consecutive checks
  final List<int> _blackChecksHistory =
      []; // History of Black consecutive checks
  int _redConsecutiveChecks = 0;
  int _blackConsecutiveChecks = 0;

  // Last Move Highlights
  ChessPosition? _lastMoveFrom;
  ChessPosition? _lastMoveTo;
  ChessPosition? _checkedKingPosition;

  // Checkmate Animation States
  AnimationController? _checkmateController;
  Animation<double>? _scaleAnimation;
  Animation<double>? _opacityAnimation;
  bool _showCheckmateAnimation = false;
  String _animationTitle = '';
  String _animationSubtitle = '';

  // AI Configuration
  ChessColor _playerColor =
      ChessColor.red; // Color played by the human in AI mode
  int _aiDifficulty = 2; // 1 = Easy, 2 = Medium, 3 = Hard
  bool _isAILoading = false;

  // Double Player Configuration
  bool _autoRotate = false; // Auto rotate board for face-to-face play
  bool _isFlipped = false; // Manual board rotation state
  Set<String> _blindHiddenPositions = {};
  BlindChessTurnState _blindTurnState = const BlindChessTurnState();
  final List<BlindChessTurnState> _blindTurnStateHistory = [];

  // Endgame Configuration
  ChessLevel? _activeEndgameLevel;
  String _lastCompletedDailyDate = '';

  // Game Over Status
  bool _isGameOver = false;
  String _gameOverResult = '';

  // Online Multiplayer States
  bool _opponentJoined = false;

  // Timer States
  Timer? _turnTimer;
  int _secondsRemaining = 60;

  // Game Elapsed Stopwatch & Player Clocks
  Timer? _gameDurationTimer;
  int _gameDurationSeconds = 0;
  bool _matchRecorded = false;
  int _redSecondsRemaining = 600; // 10 minutes standard game clock
  int _blackSecondsRemaining = 600;

  // Hint States
  ChessPosition? _hintFrom;
  ChessPosition? _hintTo;

  // Chat States
  final List<Map<String, dynamic>> _chatMessages = [];
  String? _myLatestChat;
  String? _opponentLatestChat;
  Timer? _myChatBubbleTimer;
  Timer? _opponentChatBubbleTimer;

  // Move Notation Logs
  final List<String> _moveHistoryLog = [];

  void _startGameDurationTimer() {
    _gameDurationTimer?.cancel();
    _gameDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_currentMode == GameMode.menu || _isGameOver) {
        timer.cancel();
        return;
      }
      setState(() {
        _gameDurationSeconds++;

        // Handle player chess clocks in offline mode
        if (_currentMode != GameMode.onlinePlayer) {
          if (_isBlindChessMode && !_blindColorsAssigned) {
            return;
          }
          if (_turn == ChessColor.red) {
            if (_redSecondsRemaining > 0) {
              _redSecondsRemaining--;
              if (_redSecondsRemaining == 0) {
                _handleOfflineTimeout(ChessColor.red);
              }
            }
          } else {
            if (_blackSecondsRemaining > 0) {
              _blackSecondsRemaining--;
              if (_blackSecondsRemaining == 0) {
                _handleOfflineTimeout(ChessColor.black);
              }
            }
          }
        }
      });
    });
  }

  void _handleOfflineTimeout(ChessColor losingColor) {
    _gameDurationTimer?.cancel();
    setState(() {
      _isGameOver = true;
      if (losingColor == ChessColor.red) {
        _gameOverResult = '黑方胜利 (红方时间到)';
      } else {
        _gameOverResult = '红方胜利 (黑方时间到)';
      }
    });
    _triggerCheckmateAnimation('时 间 到 ⏰', _gameOverResult);
  }

  void _pauseGameDurationTimer() {
    _gameDurationTimer?.cancel();
  }

  void _resetGameDurationTimer() {
    _gameDurationTimer?.cancel();
    setState(() {
      _gameDurationSeconds = 0;
      _redSecondsRemaining = 600; // Reset chess clocks to 10 min
      _blackSecondsRemaining = 600;
    });
    if (_currentMode != GameMode.menu && !_isGameOver) {
      _startGameDurationTimer();
    }
  }

  void _clearHint() {
    if (_hintFrom != null || _hintTo != null) {
      setState(() {
        _hintFrom = null;
        _hintTo = null;
      });
    }
  }

  void _showMoveHint() {
    if (_isGameOver || _isAILoading) return;
    if (_isBlindChessMode) {
      CustomToast.showInfo(context, '盲翻模式没有提示，先翻开棋子再判断局势。');
      return;
    }
    if (_currentMode == GameMode.onlinePlayer && _turn != _playerColor) return;

    // Find best move for current player using medium difficulty search
    final bestMove = ChessEngine.findBestMove(_board, _turn, 2);
    if (bestMove != null) {
      setState(() {
        _hintFrom = bestMove.from;
        _hintTo = bestMove.to;
      });
      CustomToast.showSuccess(context, '已为您计算出推荐行棋步骤');
    } else {
      CustomToast.showInfo(context, '当前局势无推荐行棋');
    }
  }

  @override
  void initState() {
    super.initState();
    ChessVoiceService.init();
    _checkmateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _scaleAnimation = CurvedAnimation(
      parent: _checkmateController!,
      curve: Curves.elasticOut,
    );
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _checkmateController!,
        curve: const Interval(0.0, 0.4, curve: Curves.easeIn),
      ),
    );

    // Online Multiplayer Initialization
    if (widget.networkService != null) {
      _currentMode = GameMode.onlinePlayer;
      _opponentJoined = !widget.isCreator!;
      _playerColor = widget.myPlayer == 1 ? ChessColor.red : ChessColor.black;
      _resetOnlineBoardFields();
      final initialConfig = widget.initialConfig;
      if (initialConfig != null) {
        _applySyncedStateFromPayload(initialConfig);
      }
      _isFlipped =
          _playerColor ==
          ChessColor.black; // Automatically view from Black's perspective
      _setupNetworkListeners();
      if (_opponentJoined) {
        _startTurnTimer();
        _startGameDurationTimer();
      }
    }
  }

  @override
  void dispose() {
    _turnTimer?.cancel();
    _gameDurationTimer?.cancel();
    _myChatBubbleTimer?.cancel();
    _opponentChatBubbleTimer?.cancel();
    _checkmateController?.dispose();
    super.dispose();
  }

  void _setupNetworkListeners() {
    if (widget.networkService == null) return;

    widget.networkService!.onOpponentJoined = () {
      if (mounted) {
        setState(() {
          _opponentJoined = true;
        });
        if (widget.isCreator!) {
          widget.networkService!.initGame(
            widget.onlineGameMode,
            _isOnlineBlindChess ? _buildSyncPayload() : null,
          );
        }
        _startTurnTimer();
        _resetGameDurationTimer();
        CustomToast.showSuccess(context, '对手已加入，对局开始！');
      }
    };

    widget.networkService!.onChessMoveReceived =
        (fromRow, fromCol, toRow, toCol) {
          if (mounted) {
            _executeOnlineMove(
              ChessPosition(fromRow, fromCol),
              ChessPosition(toRow, toCol),
            );
          }
        };

    widget.networkService!.onRestartReceived = () {
      if (mounted) {
        setState(() {
          _resetOnlineBoardFields();
        });
        _startTurnTimer();
        _resetGameDurationTimer();
        _clearHint();
        CustomToast.showInfo(context, '对手重新开始了游戏！');
      }
    };

    widget.networkService!.onOpponentLeft = () {
      if (mounted) {
        _turnTimer?.cancel();
        CustomToast.showWarning(context, '对手已退出或重连超时，对局解散！');
        Navigator.of(context).pop();
      }
    };

    widget.networkService!.onOpponentDisconnected = () {
      if (mounted) {
        setState(() {
          _opponentJoined = false;
        });
        _turnTimer?.cancel();
        _pauseGameDurationTimer();
        CustomToast.showWarning(context, '对手掉线，等待重连中...');
      }
    };

    widget.networkService!.onReconnected = (wasLocal) {
      if (mounted) {
        setState(() {
          _opponentJoined = true;
        });
        CustomToast.showSuccess(context, wasLocal ? '你已成功重连到棋局！' : '对手已重新连接！');
        if (!wasLocal) {
          _sendSyncState();
        }
        _startTurnTimer();
        _startGameDurationTimer();
      }
    };

    widget.networkService!.onUndoRequest = () {
      if (mounted) {
        if (_isOnlineBlindChess) {
          widget.networkService!.sendUndoResponse(false);
          CustomToast.showInfo(context, '盲翻模式不能悔棋');
          return;
        }
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                '提示',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              content: const Text('对手请求悔棋，是否同意？'),
              actions: [
                TextButton(
                  onPressed: () {
                    widget.networkService!.sendUndoResponse(false);
                    Navigator.of(context).pop();
                  },
                  child: const Text('拒绝', style: TextStyle(color: Colors.grey)),
                ),
                TextButton(
                  onPressed: () {
                    widget.networkService!.sendUndoResponse(true);
                    Navigator.of(context).pop();
                    _executeOnlineUndo();
                  },
                  child: const Text(
                    '同意',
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
      }
    };

    widget.networkService!.onUndoResponse = (agreed) {
      if (mounted) {
        if (agreed) {
          if (_isOnlineBlindChess) {
            CustomToast.showInfo(context, '盲翻模式不能悔棋');
            return;
          }
          CustomToast.showSuccess(context, '对手同意了你的悔棋请求！');
          _executeOnlineUndo();
        } else {
          CustomToast.showError(context, '对手拒绝了你的悔棋请求。');
        }
      }
    };

    widget.networkService!.onResign = (reason) {
      if (mounted) {
        _turnTimer?.cancel();
        setState(() {
          _isGameOver = true;
          if (reason == 'timeout') {
            _gameOverResult = _playerColor == ChessColor.red
                ? '红方胜利 (对手超时判负)'
                : '黑方胜利 (对手超时判负)';
          } else if (reason == 'left') {
            _gameOverResult = _playerColor == ChessColor.red
                ? '红方胜利 (对手主动退出)'
                : '黑方胜利 (对手主动退出)';
          } else {
            _gameOverResult = _playerColor == ChessColor.red
                ? '红方胜利 (对手认输)'
                : '黑方胜利 (对手认输)';
          }
        });
        _triggerCheckmateAnimation(
          reason == 'timeout'
              ? '对 手 超 时'
              : (reason == 'left' ? '对 手 退 出' : '你 赢 了 🎉'),
          _gameOverResult,
        );
      }
    };

    widget.networkService!.onRoomDisbanded = (message) {
      if (mounted) {
        _turnTimer?.cancel();
        CustomToast.showWarning(context, message);
        Navigator.of(context).pop();
      }
    };

    widget.networkService!.onSyncStateReceived =
        (
          boardData,
          turnVal,
          historyData,
          lastMoveFrom,
          lastMoveTo,
          checkedKingPosition,
          turnHistory,
          redChecksHistory,
          blackChecksHistory,
          redConsecutiveChecks,
          blackConsecutiveChecks,
          moveHistoryLog,
          blindHiddenPositions,
          blindHiddenHistory,
          gameOver,
          gameOverResult,
          syncExtras,
        ) {
          if (mounted) {
            final wasGameOver = _isGameOver;
            setState(() {
              _applySyncedState(
                boardData: boardData,
                turnVal: turnVal,
                historyData: historyData,
                lastMoveFrom: lastMoveFrom,
                lastMoveTo: lastMoveTo,
                checkedKingPosition: checkedKingPosition,
                turnHistory: turnHistory,
                redChecksHistory: redChecksHistory,
                blackChecksHistory: blackChecksHistory,
                redConsecutiveChecks: redConsecutiveChecks,
                blackConsecutiveChecks: blackConsecutiveChecks,
                moveHistoryLog: moveHistoryLog,
                blindHiddenPositions: blindHiddenPositions,
                blindHiddenHistory: blindHiddenHistory,
                blindTurnState: BlindChessTurnState.fromWire(
                  syncExtras?['blindTurnState'],
                ),
                blindTurnStateHistory: _blindTurnStateList(
                  syncExtras?['blindTurnStateHistory'],
                ),
                gameOver: gameOver,
                gameOverResult: gameOverResult,
              );
            });
            _startTurnTimer();
            if (!wasGameOver && _isGameOver && _gameOverResult.isNotEmpty) {
              _triggerCheckmateAnimation('王 见 王', _gameOverResult);
            }
            CustomToast.showSuccess(context, '棋局局势已同步！');
          }
        };

    widget.networkService!.onChatReceived = (message, senderPlayer) {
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

  bool get _isOnlineBlindChess =>
      widget.networkService != null && widget.onlineGameMode == 'blind_chess';

  void _resetOnlineBoardFields() {
    final board = _isOnlineBlindChess
        ? _createBlindChessBoard()
        : ChessEngine.createInitialBoard();

    _board = board;
    _turn = ChessColor.red;
    _selectedPosition = null;
    _validMoves = [];
    _history.clear();
    _blindHiddenHistory.clear();
    _resetBlindTurnState();
    _blindHiddenPositions = _isOnlineBlindChess
        ? _hiddenPositionsForBoard(board)
        : <String>{};
    _turnHistory.clear();
    _redChecksHistory.clear();
    _blackChecksHistory.clear();
    _redConsecutiveChecks = 0;
    _blackConsecutiveChecks = 0;
    _lastMoveFrom = null;
    _lastMoveTo = null;
    _checkedKingPosition = null;
    _isGameOver = false;
    _gameOverResult = '';
    _matchRecorded = false;
    _isAILoading = false;
    _moveHistoryLog.clear();
  }

  List<List<dynamic>> _boardToWire(List<List<ChessPiece?>> board) {
    return board.map((row) {
      return row
          .map(
            (p) => p == null
                ? null
                : {'type': p.type.index, 'color': p.color.index},
          )
          .toList();
    }).toList();
  }

  List<String> _sortedHiddenPositions(Set<String> positions) {
    return positions.toList()..sort();
  }

  Map<String, dynamic> _buildSyncPayload() {
    final canSyncUndoHistory = !_isOnlineBlindChess;
    return {
      'board': _boardToWire(_board),
      'turn': _turn.index,
      'history': canSyncUndoHistory ? _history.map(_boardToWire).toList() : [],
      'lastMoveFrom': _lastMoveFrom == null
          ? null
          : {'row': _lastMoveFrom!.row, 'col': _lastMoveFrom!.col},
      'lastMoveTo': _lastMoveTo == null
          ? null
          : {'row': _lastMoveTo!.row, 'col': _lastMoveTo!.col},
      'checkedKingPosition': _checkedKingPosition == null
          ? null
          : {
              'row': _checkedKingPosition!.row,
              'col': _checkedKingPosition!.col,
            },
      'turnHistory': canSyncUndoHistory
          ? _turnHistory.map((t) => t.index).toList()
          : <int>[],
      'redChecksHistory': canSyncUndoHistory
          ? List<int>.from(_redChecksHistory)
          : <int>[],
      'blackChecksHistory': canSyncUndoHistory
          ? List<int>.from(_blackChecksHistory)
          : <int>[],
      'redConsecutiveChecks': _redConsecutiveChecks,
      'blackConsecutiveChecks': _blackConsecutiveChecks,
      'moveHistoryLog': List<String>.from(_moveHistoryLog),
      'blindHiddenPositions': _sortedHiddenPositions(_blindHiddenPositions),
      'blindHiddenHistory': canSyncUndoHistory
          ? _blindHiddenHistory.map(_sortedHiddenPositions).toList()
          : <List<String>>[],
      'blindTurnState': _blindTurnState.toWire(),
      'blindTurnStateHistory': canSyncUndoHistory
          ? _blindTurnStateHistory.map((state) => state.toWire()).toList()
          : <Map<String, dynamic>>[],
      'gameOver': _isGameOver,
      'gameOverResult': _gameOverResult,
    };
  }

  List<List<ChessPiece?>> _boardFromWire(
    List<dynamic> boardData,
    String idPrefix,
  ) {
    return List.generate(10, (r) {
      final rowData = r < boardData.length ? boardData[r] : null;
      return List.generate(9, (c) {
        final p = rowData is List && c < rowData.length ? rowData[c] : null;
        if (p is! Map) return null;
        return ChessPiece(
          id: '${idPrefix}_r${r}_c$c',
          type: ChessPieceType.values[p['type'] as int],
          color: ChessColor.values[p['color'] as int],
        );
      });
    });
  }

  ChessPosition? _positionFromWire(Map<String, dynamic>? data) {
    if (data == null) return null;
    return ChessPosition(data['row'] as int, data['col'] as int);
  }

  List<dynamic> _dynamicList(Object? value) {
    return value is List ? value : const <dynamic>[];
  }

  Map<String, dynamic>? _stringMap(Object? value) {
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  List<int>? _intList(Object? value) {
    return value is List ? List<int>.from(value) : null;
  }

  List<String>? _stringList(Object? value) {
    return value is List ? List<String>.from(value) : null;
  }

  List<List<String>>? _stringListMatrix(Object? value) {
    if (value is! List) return null;
    return value.map((entry) => List<String>.from(entry as List)).toList();
  }

  List<BlindChessTurnState>? _blindTurnStateList(Object? value) {
    if (value is! List) return null;
    return value.map(BlindChessTurnState.fromWire).toList();
  }

  void _applySyncedStateFromPayload(Map<String, dynamic> payload) {
    final boardData = payload['board'];
    if (boardData is! List) {
      return;
    }

    _applySyncedState(
      boardData: boardData,
      turnVal: payload['turn'] is int ? payload['turn'] as int : 0,
      historyData: _dynamicList(payload['history']),
      lastMoveFrom: _stringMap(payload['lastMoveFrom']),
      lastMoveTo: _stringMap(payload['lastMoveTo']),
      checkedKingPosition: _stringMap(payload['checkedKingPosition']),
      turnHistory: _intList(payload['turnHistory']),
      redChecksHistory: _intList(payload['redChecksHistory']),
      blackChecksHistory: _intList(payload['blackChecksHistory']),
      redConsecutiveChecks: payload['redConsecutiveChecks'] as int?,
      blackConsecutiveChecks: payload['blackConsecutiveChecks'] as int?,
      moveHistoryLog: _stringList(payload['moveHistoryLog']),
      blindHiddenPositions: _stringList(payload['blindHiddenPositions']),
      blindHiddenHistory: _stringListMatrix(payload['blindHiddenHistory']),
      blindTurnState: BlindChessTurnState.fromWire(payload['blindTurnState']),
      blindTurnStateHistory: _blindTurnStateList(
        payload['blindTurnStateHistory'],
      ),
      gameOver: payload['gameOver'] as bool?,
      gameOverResult: payload['gameOverResult'] as String?,
    );
  }

  void _applySyncedState({
    required List<dynamic> boardData,
    required int turnVal,
    required List<dynamic> historyData,
    required Map<String, dynamic>? lastMoveFrom,
    required Map<String, dynamic>? lastMoveTo,
    required Map<String, dynamic>? checkedKingPosition,
    required List<int>? turnHistory,
    required List<int>? redChecksHistory,
    required List<int>? blackChecksHistory,
    required int? redConsecutiveChecks,
    required int? blackConsecutiveChecks,
    required List<String>? moveHistoryLog,
    required List<String>? blindHiddenPositions,
    required List<List<String>>? blindHiddenHistory,
    required BlindChessTurnState? blindTurnState,
    required List<BlindChessTurnState>? blindTurnStateHistory,
    required bool? gameOver,
    required String? gameOverResult,
  }) {
    _board = _boardFromWire(boardData, 'sync');

    _history.clear();
    _blindHiddenHistory.clear();
    _blindTurnStateHistory.clear();
    for (var index = 0; index < historyData.length; index++) {
      final histBoardData = historyData[index];
      if (histBoardData is List) {
        _history.add(_boardFromWire(histBoardData, 'sync_hist_$index'));
      }
    }

    _blindHiddenPositions = Set<String>.of(blindHiddenPositions ?? const []);
    if (blindHiddenHistory != null) {
      _blindHiddenHistory.addAll(
        blindHiddenHistory.map((positions) => Set<String>.of(positions)),
      );
    }
    _blindTurnStateHistory.addAll(
      blindTurnStateHistory ?? const <BlindChessTurnState>[],
    );

    final safeTurn = turnVal.clamp(0, ChessColor.values.length - 1).toInt();
    _turn = ChessColor.values[safeTurn];
    _setBlindTurnState(blindTurnState ?? const BlindChessTurnState());
    _lastMoveFrom = _positionFromWire(lastMoveFrom);
    _lastMoveTo = _positionFromWire(lastMoveTo);
    _checkedKingPosition = _positionFromWire(checkedKingPosition);

    _turnHistory
      ..clear()
      ..addAll(
        (turnHistory ?? const <int>[]).map((t) {
          final safeIndex = t.clamp(0, ChessColor.values.length - 1).toInt();
          return ChessColor.values[safeIndex];
        }),
      );

    _redChecksHistory
      ..clear()
      ..addAll(redChecksHistory ?? const <int>[]);
    _blackChecksHistory
      ..clear()
      ..addAll(blackChecksHistory ?? const <int>[]);

    _redConsecutiveChecks = redConsecutiveChecks ?? 0;
    _blackConsecutiveChecks = blackConsecutiveChecks ?? 0;

    _moveHistoryLog
      ..clear()
      ..addAll(moveHistoryLog ?? const <String>[]);

    _isGameOver = gameOver ?? false;
    _gameOverResult = gameOverResult ?? '';
  }

  void _requestOnlineRestart() {
    if (widget.networkService == null) return;
    widget.networkService!.restartGame();
    setState(() {
      _resetOnlineBoardFields();
    });
    _startTurnTimer();
    _resetGameDurationTimer();
    _clearHint();
    if (_isOnlineBlindChess) {
      _sendSyncState();
    }
    CustomToast.showSuccess(context, '已重新开始对局');
  }

  void _executeOnlineUndo() {
    if (_isBlindChessMode) {
      CustomToast.showInfo(context, '盲翻模式不能悔棋');
      return;
    }
    if (_history.isEmpty) return;
    setState(() {
      final prevBoard = _history.removeLast();
      _board = ChessEngine.copyBoard(prevBoard);
      if (_isBlindChessMode && _blindHiddenHistory.isNotEmpty) {
        _blindHiddenPositions = _blindHiddenHistory.removeLast();
      }
      _turn = _turnHistory.removeLast();
      _restoreBlindTurnStateForUndo();
      _redConsecutiveChecks = _redChecksHistory.removeLast();
      _blackConsecutiveChecks = _blackChecksHistory.removeLast();
      _selectedPosition = null;
      _validMoves = [];
      _isGameOver = false;
      _gameOverResult = '';
      _checkedKingPosition =
          !_isBlindChessMode && ChessEngine.isKingInCheck(_turn, _board)
          ? _findKingPosition(_turn)
          : null;
      _lastMoveFrom = null;
      _lastMoveTo = null;
      if (_moveHistoryLog.isNotEmpty) {
        _moveHistoryLog.removeLast();
      }
    });
    _clearHint();
    CustomToast.showInfo(context, '已悔棋');
  }

  void _sendSyncState() {
    if (widget.networkService == null) return;
    final payload = _buildSyncPayload();

    widget.networkService!.sendSyncState(
      payload['board'] as List<dynamic>,
      payload['turn'] as int,
      payload['history'] as List<dynamic>,
      payload['lastMoveFrom'] as Map<String, dynamic>?,
      payload['lastMoveTo'] as Map<String, dynamic>?,
      payload['checkedKingPosition'] as Map<String, dynamic>?,
      turnHistory: payload['turnHistory'] as List<int>,
      redChecksHistory: payload['redChecksHistory'] as List<int>,
      blackChecksHistory: payload['blackChecksHistory'] as List<int>,
      redConsecutiveChecks: payload['redConsecutiveChecks'] as int,
      blackConsecutiveChecks: payload['blackConsecutiveChecks'] as int,
      moveHistoryLog: payload['moveHistoryLog'] as List<String>,
      blindHiddenPositions: payload['blindHiddenPositions'] as List<String>,
      blindHiddenHistory: payload['blindHiddenHistory'] as List<List<String>>,
      blindTurnState: payload['blindTurnState'] as Map<String, dynamic>,
      blindTurnStateHistory:
          payload['blindTurnStateHistory'] as List<Map<String, dynamic>>,
      gameOver: payload['gameOver'] as bool,
      gameOverResult: payload['gameOverResult'] as String,
    );
  }

  void _startTurnTimer() {
    _turnTimer?.cancel();
    if (_currentMode != GameMode.onlinePlayer ||
        _isGameOver ||
        !_opponentJoined) {
      return;
    }
    setState(() {
      _secondsRemaining = 60;
    });
    _turnTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_isGameOver || !_opponentJoined) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_secondsRemaining > 0) {
          _secondsRemaining--;
          if (_secondsRemaining == 0) {
            timer.cancel();
            _handleTimeout();
          }
        }
      });
    });
  }

  void _handleTimeout() {
    if (_isGameOver || !_opponentJoined) return;
    if (_isMyOnlineTurn) {
      _turnTimer?.cancel();
      setState(() {
        _isGameOver = true;
        _gameOverResult = _playerColor == ChessColor.red
            ? '黑方胜利 (红方超时判负)'
            : '红方胜利 (黑方超时判负)';
      });
      widget.networkService?.sendResign(reason: 'timeout');
      _triggerCheckmateAnimation('时 间 到 ⏰', _gameOverResult);
    }
  }

  final List<String> _quickChats = [
    '下得好！棋逢对手。',
    '容我想想，这步棋不简单。',
    '手滑了，手滑了！',
    '承让承让！多谢指教。',
    '再战三百回合！',
    '速战速决吧，出招！',
    '哎呀，大意了，大意了！',
    '局势不妙啊，容我缓一缓。',
  ];

  void _showLocalChatMessage(String message) {
    if (!mounted) return;
    setState(() {
      _chatMessages.add({
        'sender': widget.myPlayer ?? 0,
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

  void _sendChat(String message) {
    final text = message.trim();
    if (text.isEmpty || widget.networkService == null) return;
    widget.networkService!.sendChat(text);
    _showLocalChatMessage(text);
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

  // Initialize standard game (2-Player or AI)
  void _startStandardGame(GameMode mode) {
    final board = mode == GameMode.blindChess
        ? _createBlindChessBoard()
        : ChessEngine.createInitialBoard();
    setState(() {
      _currentMode = mode;
      _board = board;
      _turn = ChessColor.red;
      _selectedPosition = null;
      _validMoves = [];
      _history.clear();
      _blindHiddenHistory.clear();
      _resetBlindTurnState();
      _turnHistory.clear();
      _redChecksHistory.clear();
      _blackChecksHistory.clear();
      _redConsecutiveChecks = 0;
      _blackConsecutiveChecks = 0;
      _lastMoveFrom = null;
      _lastMoveTo = null;
      _checkedKingPosition = null;
      _isGameOver = false;
      _gameOverResult = '';
      _matchRecorded = false;
      _isAILoading = false;
      _isFlipped = false;
      _blindHiddenPositions = mode == GameMode.blindChess
          ? _hiddenPositionsForBoard(board)
          : <String>{};
    });

    _resetGameDurationTimer();
    _clearHint();

    if (mode == GameMode.aiBattle && _playerColor == ChessColor.black) {
      // AI goes first (AI is Red)
      _triggerAIMove();
    }
  }

  // Get today's daily challenge level from the expanded endgame levels list using date hashing
  ChessLevel _getDailyChallengeLevel() {
    final now = DateTime.now();
    final index =
        (now.year * 365 + now.month * 30 + now.day) % chessEndgameLevels.length;
    return chessEndgameLevels[index];
  }

  // Check if today's daily challenge has already been completed in this session
  bool _isDailyChallengeCompletedToday() {
    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month}-${now.day}";
    return _lastCompletedDailyDate == todayStr;
  }

  // Start the daily challenge level
  void _startDailyChallenge() {
    final level = _getDailyChallengeLevel();
    setState(() {
      _currentMode = GameMode.dailyChallenge;
      _activeEndgameLevel = level;
      _playerColor = ChessColor.red; // Human is always Red in daily challenges

      // Clear board
      _board = List.generate(10, (_) => List.filled(9, null));
      // Load pieces from levels config
      for (final piece in level.pieces) {
        _board[piece.row][piece.col] = ChessPiece(
          id: 'daily_r${piece.row}_c${piece.col}',
          type: piece.type,
          color: piece.color,
        );
      }

      _turn = ChessColor.red; // Red always moves first
      _selectedPosition = null;
      _validMoves = [];
      _history.clear();
      _blindHiddenHistory.clear();
      _resetBlindTurnState();
      _blindHiddenPositions = <String>{};
      _turnHistory.clear();
      _redChecksHistory.clear();
      _blackChecksHistory.clear();
      _redConsecutiveChecks = 0;
      _blackConsecutiveChecks = 0;
      _lastMoveFrom = null;
      _lastMoveTo = null;
      _checkedKingPosition = null;
      _isGameOver = false;
      _gameOverResult = '';
      _matchRecorded = false;
      _isAILoading = false;
      _isFlipped = false;
    });
    _resetGameDurationTimer();
    _clearHint();
    CustomToast.showSuccess(context, '已载入今日挑战：${level.title}');
  }

  // Initialize endgame level
  void _startEndgame(ChessLevel level) {
    setState(() {
      _currentMode = GameMode.endgame;
      _activeEndgameLevel = level;
      _playerColor = ChessColor.red; // Human is always Red in endgames

      // Clear board
      _board = List.generate(10, (_) => List.filled(9, null));
      // Load pieces from levels config
      for (final piece in level.pieces) {
        _board[piece.row][piece.col] = ChessPiece(
          id: 'endgame_r${piece.row}_c${piece.col}',
          type: piece.type,
          color: piece.color,
        );
      }

      _turn = ChessColor.red; // Red always moves first
      _selectedPosition = null;
      _validMoves = [];
      _history.clear();
      _blindHiddenHistory.clear();
      _resetBlindTurnState();
      _blindHiddenPositions = <String>{};
      _turnHistory.clear();
      _redChecksHistory.clear();
      _blackChecksHistory.clear();
      _redConsecutiveChecks = 0;
      _blackConsecutiveChecks = 0;
      _lastMoveFrom = null;
      _lastMoveTo = null;
      _checkedKingPosition = null;
      _isGameOver = false;
      _gameOverResult = '';
      _matchRecorded = false;
      _isAILoading = false;
      _isFlipped = false;
    });
    _resetGameDurationTimer();
    _clearHint();
  }

  // Go back to mode menu
  void _exitToMenu() {
    _pauseGameDurationTimer();
    _clearHint();
    if (_currentMode == GameMode.onlinePlayer) {
      if (!_isGameOver) {
        widget.networkService?.sendResign(reason: 'left');
      }
      widget.networkService?.dispose();
      setState(() {
        _canPop = true;
      });
      Navigator.of(context).pop(); // Exit back to lobby / menu
    } else {
      setState(() {
        _currentMode = GameMode.menu;
        _activeEndgameLevel = null;
      });
    }
  }

  // Restart current game
  void _restartGame() {
    if ((_currentMode == GameMode.endgame ||
            _currentMode == GameMode.dailyChallenge) &&
        _activeEndgameLevel != null) {
      if (_currentMode == GameMode.dailyChallenge) {
        _startDailyChallenge();
      } else {
        _startEndgame(_activeEndgameLevel!);
      }
      CustomToast.showSuccess(context, '残局重新开始');
    } else {
      _startStandardGame(_currentMode);
      CustomToast.showSuccess(context, '对局已重置');
    }
  }

  // Switch Side in AI Mode
  void _switchSide() {
    if (_isAILoading) return;
    setState(() {
      _playerColor = _playerColor == ChessColor.red
          ? ChessColor.black
          : ChessColor.red;
    });
    _restartGame();
  }

  // Handle Undo (悔棋)
  void _executeUndo() {
    if (_isBlindChessMode) {
      CustomToast.showInfo(context, '盲翻模式不能悔棋');
      return;
    }
    if (_isAILoading || _history.isEmpty) return;

    final isAIMode =
        _currentMode == GameMode.aiBattle ||
        _currentMode == GameMode.endgame ||
        _currentMode == GameMode.dailyChallenge;
    if (isAIMode && _history.length < 2) return;

    setState(() {
      // If AI mode, we need to undo 2 steps (AI's move and Player's move)
      // to keep it at Player's turn
      final isAIMode =
          _currentMode == GameMode.aiBattle ||
          _currentMode == GameMode.endgame ||
          _currentMode == GameMode.dailyChallenge;

      if (isAIMode && _history.length >= 2) {
        // Pop two states
        _history.removeLast();
        final prevBoard = _history.removeLast();
        _board = ChessEngine.copyBoard(prevBoard);

        _turnHistory.removeLast();
        _turn = _turnHistory.removeLast();

        _redChecksHistory.removeLast();
        _redConsecutiveChecks = _redChecksHistory.removeLast();

        _blackChecksHistory.removeLast();
        _blackConsecutiveChecks = _blackChecksHistory.removeLast();

        if (_moveHistoryLog.length >= 2) {
          _moveHistoryLog.removeLast();
          _moveHistoryLog.removeLast();
        }
      } else {
        // Pop one state (for PvP or single step)
        final prevBoard = _history.removeLast();
        _board = ChessEngine.copyBoard(prevBoard);
        if (_isBlindChessMode && _blindHiddenHistory.isNotEmpty) {
          _blindHiddenPositions = _blindHiddenHistory.removeLast();
        }
        _turn = _turnHistory.removeLast();
        _restoreBlindTurnStateForUndo();

        _redConsecutiveChecks = _redChecksHistory.removeLast();
        _blackConsecutiveChecks = _blackChecksHistory.removeLast();

        if (_moveHistoryLog.isNotEmpty) {
          _moveHistoryLog.removeLast();
        }
      }

      _selectedPosition = null;
      _validMoves = [];
      _isGameOver = false;
      _gameOverResult = '';

      // Recalculate check highlight
      _checkedKingPosition =
          !_isBlindChessMode && ChessEngine.isKingInCheck(_turn, _board)
          ? _findKingPosition(_turn)
          : null;

      // Reset last move markers
      _lastMoveFrom = null;
      _lastMoveTo = null;
    });

    _clearHint();
    CustomToast.showInfo(context, '已悔棋');
  }

  // Find King Position on Board
  ChessPosition? _findKingPosition(ChessColor color) {
    for (int r = 0; r < 10; r++) {
      for (int c = 3; c <= 5; c++) {
        final p = _board[r][c];
        if (p != null && p.type == ChessPieceType.king && p.color == color) {
          return ChessPosition(r, c);
        }
      }
    }
    return null;
  }

  String _serializeBoard(List<List<ChessPiece?>> board) {
    final buffer = StringBuffer();
    for (int r = 0; r < 10; r++) {
      for (int c = 0; c < 9; c++) {
        final p = board[r][c];
        if (p == null) {
          buffer.write('.');
        } else {
          buffer.write(
            '${p.color == ChessColor.red ? "R" : "B"}${p.type.index}',
          );
        }
      }
    }
    return buffer.toString();
  }

  bool _isPositionRepeated(List<List<ChessPiece?>> currentBoard) {
    final currentStr = _serializeBoard(currentBoard);
    int count = 0;
    for (final histBoard in _history) {
      if (_serializeBoard(histBoard) == currentStr) {
        count++;
        if (count >= 2) {
          return true;
        }
      }
    }
    return false;
  }

  ChessPosition? _findBlindCheckedKingAfterAction(ChessColor preferredColor) {
    final preferredCheck = ChessEngine.findBlindCheckedKingPosition(
      _board,
      preferredColor,
      isHidden: _isBlindHidden,
    );
    if (preferredCheck != null) {
      return preferredCheck;
    }

    return ChessEngine.findBlindCheckedKingPosition(
      _board,
      BlindChessTurnState.opposite(preferredColor),
      isHidden: _isBlindHidden,
    );
  }

  bool get _isBlindChessMode =>
      _currentMode == GameMode.blindChess || _isOnlineBlindChess;

  bool get _blindColorsAssigned => _blindTurnState.colorsAssigned;

  bool get _isMyOnlineTurn {
    if (_isOnlineBlindChess) {
      return _blindTurnState.activePlayer == (widget.myPlayer ?? 1);
    }
    return _turn == _playerColor;
  }

  bool get _isLocalTwoPlayerMode {
    return _currentMode == GameMode.doublePlayer ||
        _currentMode == GameMode.blindChess;
  }

  String _blindKey(int row, int col) => '$row,$col';

  bool _isBlindHidden(int row, int col) {
    return _isBlindChessMode &&
        _blindHiddenPositions.contains(_blindKey(row, col));
  }

  void _resetBlindTurnState() {
    _blindTurnState = const BlindChessTurnState();
    _blindTurnStateHistory.clear();
  }

  void _syncTurnToBlindActiveColor() {
    final activeColor = _blindTurnState.activeColor;
    if (activeColor != null) {
      _turn = activeColor;
    }
  }

  void _updateLocalBlindPlayerColor() {
    if (!_isOnlineBlindChess) {
      return;
    }
    final localColor = _blindTurnState.colorForPlayer(widget.myPlayer ?? 1);
    if (localColor != null) {
      _playerColor = localColor;
    }
  }

  void _setBlindTurnState(BlindChessTurnState state) {
    _blindTurnState = state;
    _syncTurnToBlindActiveColor();
    _updateLocalBlindPlayerColor();
  }

  void _restoreBlindTurnStateForUndo() {
    if (!_isBlindChessMode) {
      return;
    }
    _setBlindTurnState(
      _blindTurnStateHistory.isNotEmpty
          ? _blindTurnStateHistory.removeLast()
          : const BlindChessTurnState(),
    );
  }

  void _recordCurrentStateForUndo() {
    _history.add(ChessEngine.copyBoard(_board));
    _blindHiddenHistory.add(Set<String>.of(_blindHiddenPositions));
    _blindTurnStateHistory.add(_blindTurnState);
    _turnHistory.add(_turn);
    _redChecksHistory.add(_redConsecutiveChecks);
    _blackChecksHistory.add(_blackConsecutiveChecks);
  }

  List<List<ChessPiece?>> _createBlindChessBoard() {
    final sourceBoard = ChessEngine.createInitialBoard();
    final pieces = <ChessPiece>[];
    final positions = <ChessPosition>[];

    for (var row = 0; row < 10; row++) {
      for (var col = 0; col < 9; col++) {
        final piece = sourceBoard[row][col];
        if (piece == null) {
          continue;
        }
        pieces.add(piece.copy());
        positions.add(ChessPosition(row, col));
      }
    }

    pieces.shuffle();
    final blindBoard = List<List<ChessPiece?>>.generate(
      10,
      (_) => List.filled(9, null),
    );

    for (var index = 0; index < positions.length; index++) {
      final position = positions[index];
      final piece = pieces[index];
      blindBoard[position.row][position.col] = ChessPiece(
        id: 'blind_${index}_${piece.id}',
        type: piece.type,
        color: piece.color,
      );
    }

    return blindBoard;
  }

  Set<String> _hiddenPositionsForBoard(List<List<ChessPiece?>> board) {
    final positions = <String>{};
    for (var row = 0; row < 10; row++) {
      for (var col = 0; col < 9; col++) {
        if (board[row][col] != null) {
          positions.add(_blindKey(row, col));
        }
      }
    }
    return positions;
  }

  // Handle board tile tap
  void _handleTap(int row, int col) {
    _clearHint();
    if (_isGameOver || _isAILoading) return;

    // In AI modes, player can only tap during their turn
    final isAIMode =
        _currentMode == GameMode.aiBattle ||
        _currentMode == GameMode.endgame ||
        _currentMode == GameMode.dailyChallenge;
    if (isAIMode && _turn != _playerColor) return;

    // In online mode, player can only tap during their turn and after opponent has joined
    final isOnlineMode = _currentMode == GameMode.onlinePlayer;
    if (isOnlineMode) {
      if (!_opponentJoined) {
        CustomToast.showInfo(context, '等待对手加入中...');
        return;
      }
      if (!_isMyOnlineTurn) {
        CustomToast.showInfo(context, '等待对手行棋...');
        return;
      }
    }

    if (_isBlindChessMode) {
      _handleBlindChessTap(row, col);
      return;
    }

    final clickedPiece = _board[row][col];

    // Case 1: Clicked on valid move target -> Execute Move!
    if (_validMoves.any((pos) => pos.row == row && pos.col == col)) {
      _makeMove(_selectedPosition!, ChessPosition(row, col));
      return;
    }

    // Case 2: Clicked on friendly piece -> Select it
    if (clickedPiece != null && clickedPiece.color == _turn) {
      setState(() {
        _selectedPosition = ChessPosition(row, col);
        // Get valid legal moves for this piece
        final allLegalMoves = ChessEngine.getLegalMoves(_board, _turn);
        _validMoves = allLegalMoves
            .where((move) => move.from.row == row && move.from.col == col)
            .map((move) => move.to)
            .toList();
      });
      return;
    }

    // Case 3: Clicked elsewhere -> Clear selection
    setState(() {
      _selectedPosition = null;
      _validMoves = [];
    });
  }

  void _handleBlindChessTap(int row, int col) {
    final clickedPiece = _board[row][col];
    final activeColor = _blindTurnState.activeColor;

    if (_validMoves.any((pos) => pos.row == row && pos.col == col)) {
      _applyBlindMove(_selectedPosition!, ChessPosition(row, col));
      return;
    }

    if (clickedPiece != null && _isBlindHidden(row, col)) {
      _flipBlindPiece(row, col);
      return;
    }

    if (clickedPiece != null &&
        activeColor != null &&
        clickedPiece.color == activeColor &&
        !_isBlindHidden(row, col)) {
      setState(() {
        _selectedPosition = ChessPosition(row, col);
        _validMoves = ChessEngine.getBlindMovesForPiece(
          _board,
          row,
          col,
          isHidden: _isBlindHidden,
        );
      });
      return;
    }

    setState(() {
      _selectedPosition = null;
      _validMoves = [];
    });
  }

  void _flipBlindPiece(int row, int col) {
    final piece = _board[row][col];
    if (piece == null) {
      return;
    }

    _recordCurrentStateForUndo();
    final actingPlayer = _blindTurnState.activePlayer;
    ChessPosition? checkedKingPosition;
    setState(() {
      _setBlindTurnState(_blindTurnState.assignFromFlip(piece.color));
      final actingColor =
          _blindTurnState.colorForPlayer(actingPlayer) ?? piece.color;
      _blindHiddenPositions.remove(_blindKey(row, col));
      _selectedPosition = null;
      _validMoves = [];
      _lastMoveFrom = null;
      _lastMoveTo = ChessPosition(row, col);
      _moveHistoryLog.add(
        '${actingColor == ChessColor.red ? "红方" : "黑方"}: 翻开 ${piece.displayName}',
      );
      checkedKingPosition = _findBlindCheckedKingAfterAction(piece.color);
      _checkedKingPosition = checkedKingPosition;
      _setBlindTurnState(_blindTurnState.advance());
      if (_autoRotate) {
        _isFlipped = _turn == ChessColor.black;
      }
    });
    if (checkedKingPosition != null) {
      ChessVoiceService.announceCheck();
      CustomToast.showInfo(context, '将 军！');
    }
    if (_currentMode == GameMode.onlinePlayer) {
      _startTurnTimer();
      _sendSyncState();
    }
  }

  void _applyBlindMove(ChessPosition from, ChessPosition to) {
    final piece = _board[from.row][from.col];
    if (piece == null || _isBlindHidden(from.row, from.col)) {
      return;
    }
    final activeColor = _blindTurnState.activeColor;
    if (activeColor == null || piece.color != activeColor) {
      return;
    }

    final target = _board[to.row][to.col];
    final legalMoves = ChessEngine.getBlindMovesForPiece(
      _board,
      from.row,
      from.col,
      isHidden: _isBlindHidden,
    );
    if (!legalMoves.contains(to)) {
      setState(() {
        _selectedPosition = null;
        _validMoves = [];
      });
      return;
    }
    if (ChessEngine.isForbiddenBlindCapture(piece, target)) {
      setState(() {
        _selectedPosition = null;
        _validMoves = [];
      });
      return;
    }
    _recordCurrentStateForUndo();
    ChessPosition? checkedKingPosition;

    setState(() {
      _board[to.row][to.col] = piece;
      _board[from.row][from.col] = null;
      _blindHiddenPositions.remove(_blindKey(from.row, from.col));
      _blindHiddenPositions.remove(_blindKey(to.row, to.col));
      _selectedPosition = null;
      _validMoves = [];
      _lastMoveFrom = from;
      _lastMoveTo = to;

      final prefix = piece.color == ChessColor.red ? '红方' : '黑方';
      final targetText = target == null ? '' : '，吃掉 ${target.displayName}';
      _moveHistoryLog.add('$prefix: ${piece.displayName} 移动$targetText');

      if (target?.type == ChessPieceType.king) {
        _isGameOver = true;
        _turnTimer?.cancel();
        final losingColor = target!.color;
        _gameOverResult = losingColor == ChessColor.red
            ? '黑方胜利 (红帅被吃)'
            : '红方胜利 (黑将被吃)';
        _triggerCheckmateAnimation('王 见 王', _gameOverResult);
        return;
      }

      checkedKingPosition = _findBlindCheckedKingAfterAction(piece.color);
      _checkedKingPosition = checkedKingPosition;
      _setBlindTurnState(_blindTurnState.advance());
      if (_autoRotate) {
        _isFlipped = _turn == ChessColor.black;
      }
    });
    if (checkedKingPosition != null && !_isGameOver) {
      ChessVoiceService.announceCheck();
      CustomToast.showInfo(context, '将 军！');
    }
    if (_currentMode == GameMode.onlinePlayer) {
      _startTurnTimer();
      _sendSyncState();
    }
  }

  // Make move on board
  void _makeMove(ChessPosition from, ChessPosition to) {
    _applyMove(from, to, isLocalAction: true);
  }

  void _executeOnlineMove(ChessPosition from, ChessPosition to) {
    if (!_isValidIncomingOnlineMove(from, to)) {
      _sendSyncState();
      return;
    }
    _applyMove(from, to, isLocalAction: false);
  }

  bool _isWithinBoard(ChessPosition position) {
    return position.row >= 0 &&
        position.row < 10 &&
        position.col >= 0 &&
        position.col < 9;
  }

  bool _isValidIncomingOnlineMove(ChessPosition from, ChessPosition to) {
    if (_currentMode != GameMode.onlinePlayer ||
        !_opponentJoined ||
        _isGameOver ||
        !_isWithinBoard(from) ||
        !_isWithinBoard(to)) {
      return false;
    }

    final piece = _board[from.row][from.col];
    final target = _board[to.row][to.col];
    if (piece == null ||
        piece.color != _turn ||
        piece.color == _playerColor ||
        (target != null && target.color == piece.color)) {
      return false;
    }

    return ChessEngine.getLegalMoves(_board, _turn).any((move) {
      return move.from.row == from.row &&
          move.from.col == from.col &&
          move.to.row == to.row &&
          move.to.col == to.col;
    });
  }

  void _applyMove(
    ChessPosition from,
    ChessPosition to, {
    required bool isLocalAction,
  }) {
    // 1. Record current state into history
    _history.add(ChessEngine.copyBoard(_board));
    _turnHistory.add(_turn);
    _redChecksHistory.add(_redConsecutiveChecks);
    _blackChecksHistory.add(_blackConsecutiveChecks);

    final piece = _board[from.row][from.col]!;
    final notation = ChessEngine.getMoveNotation(_board, from, to);
    final prefix = piece.color == ChessColor.red ? '红方' : '黑方';
    final logText = '$prefix: $notation';

    setState(() {
      // 2. Apply move
      _board[to.row][to.col] = piece;
      _board[from.row][from.col] = null;
      _moveHistoryLog.add(logText);

      // 3. Record last move coordinates
      _lastMoveFrom = from;
      _lastMoveTo = to;
      _selectedPosition = null;
      _validMoves = [];

      // 4. Determine check status on opponent
      final nextTurn = _turn == ChessColor.red
          ? ChessColor.black
          : ChessColor.red;
      final isOpponentChecked = ChessEngine.isKingInCheck(nextTurn, _board);
      _checkedKingPosition = isOpponentChecked
          ? _findKingPosition(nextTurn)
          : null;

      // Update consecutive checks
      if (_turn == ChessColor.red) {
        if (isOpponentChecked) {
          _redConsecutiveChecks++;
        } else {
          _redConsecutiveChecks = 0;
        }
      } else {
        if (isOpponentChecked) {
          _blackConsecutiveChecks++;
        } else {
          _blackConsecutiveChecks = 0;
        }
      }

      // Check position repetition rules (Perpetual check or standard repetition draw)
      if (_isPositionRepeated(_board)) {
        _isGameOver = true;
        _turnTimer?.cancel();
        final isForfeit =
            (_turn == ChessColor.red && _redConsecutiveChecks >= 3) ||
            (_turn == ChessColor.black && _blackConsecutiveChecks >= 3);
        if (_turn == ChessColor.red && _redConsecutiveChecks >= 3) {
          _gameOverResult = '黑方胜利 (红方长将判负)';
        } else if (_turn == ChessColor.black && _blackConsecutiveChecks >= 3) {
          _gameOverResult = '红方胜利 (黑方长将判负)';
        } else {
          _gameOverResult = '双方和棋 (三次重复局面)';
        }
        _triggerCheckmateAnimation(isForfeit ? '违 规' : '和 局', _gameOverResult);
        if (isForfeit) {
          ChessVoiceService.announceForfeit(_gameOverResult);
        } else {
          ChessVoiceService.announceDraw();
        }
        return;
      }

      // 5. Check if opponent is checkmated or stalemated
      final opponentLegalMoves = ChessEngine.getLegalMoves(_board, nextTurn);
      if (opponentLegalMoves.isEmpty) {
        _isGameOver = true;
        _turnTimer?.cancel();
        if (isOpponentChecked) {
          final mateStyle = ChessEngine.getCheckmateType(_board, _turn);
          _gameOverResult = _turn == ChessColor.red ? '红方胜利 (将死)' : '黑方胜利 (将死)';
          _triggerCheckmateAnimation(mateStyle, _gameOverResult);
          ChessVoiceService.announceCheckmate(mateStyle);
        } else {
          _gameOverResult = _turn == ChessColor.red ? '红方胜利 (困毙)' : '黑方胜利 (困毙)';
          _triggerCheckmateAnimation('困 毙', _gameOverResult);
          ChessVoiceService.announceStalemate();
        }
        return;
      }

      // If not game over but opponent is checked, announce "将军"
      if (isOpponentChecked) {
        ChessVoiceService.announceCheck();
        CustomToast.showInfo(context, '将 军！');
      }

      // 6. Switch Turn
      _turn = nextTurn;
      _startTurnTimer();

      // 7. Auto rotate board if PvP and rotation enabled
      if (_currentMode == GameMode.doublePlayer && _autoRotate) {
        _isFlipped = _turn == ChessColor.black;
      }
    });

    // Send move to network if this was our local move
    if (_currentMode == GameMode.onlinePlayer && isLocalAction) {
      widget.networkService!.makeChessMove(from.row, from.col, to.row, to.col);
    }

    // 8. If AI mode and it's AI's turn, trigger AI calculations
    final isAIMode =
        _currentMode == GameMode.aiBattle ||
        _currentMode == GameMode.endgame ||
        _currentMode == GameMode.dailyChallenge;
    if (isAIMode && _turn != _playerColor) {
      _triggerAIMove();
    }
  }

  // Trigger AI Calculation in background
  void _triggerAIMove() {
    setState(() {
      _isAILoading = true;
    });

    // Artificial thinking delay for realistic pacing
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) {
        return;
      }

      if (_currentMode == GameMode.menu || _isGameOver) {
        setState(() {
          _isAILoading = false;
        });
        return;
      }

      // Run Alpha-Beta Minimax search
      final aiColor = _turn;
      final bestMove = ChessEngine.findBestMove(_board, aiColor, _aiDifficulty);

      if (bestMove != null) {
        final piece = _board[bestMove.from.row][bestMove.from.col]!;
        final notation = ChessEngine.getMoveNotation(
          _board,
          bestMove.from,
          bestMove.to,
        );
        final prefix = piece.color == ChessColor.red ? '红方' : '黑方';
        final logText = '$prefix: $notation';

        // Apply AI Move
        _history.add(ChessEngine.copyBoard(_board));
        _turnHistory.add(_turn);
        _redChecksHistory.add(_redConsecutiveChecks);
        _blackChecksHistory.add(_blackConsecutiveChecks);

        setState(() {
          _board[bestMove.to.row][bestMove.to.col] =
              _board[bestMove.from.row][bestMove.from.col];
          _board[bestMove.from.row][bestMove.from.col] = null;
          _moveHistoryLog.add(logText);

          _lastMoveFrom = bestMove.from;
          _lastMoveTo = bestMove.to;
          _isAILoading = false;

          final nextTurn = aiColor == ChessColor.red
              ? ChessColor.black
              : ChessColor.red;
          final isOpponentChecked = ChessEngine.isKingInCheck(nextTurn, _board);
          _checkedKingPosition = isOpponentChecked
              ? _findKingPosition(nextTurn)
              : null;

          // Update consecutive checks
          if (aiColor == ChessColor.red) {
            if (isOpponentChecked) {
              _redConsecutiveChecks++;
            } else {
              _redConsecutiveChecks = 0;
            }
          } else {
            if (isOpponentChecked) {
              _blackConsecutiveChecks++;
            } else {
              _blackConsecutiveChecks = 0;
            }
          }

          // Check position repetition rules (Perpetual check or standard repetition draw)
          if (_isPositionRepeated(_board)) {
            _isGameOver = true;
            final isForfeit =
                (aiColor == ChessColor.red && _redConsecutiveChecks >= 3) ||
                (aiColor == ChessColor.black && _blackConsecutiveChecks >= 3);
            if (aiColor == ChessColor.red && _redConsecutiveChecks >= 3) {
              _gameOverResult = '黑方胜利 (红方长将判负)';
            } else if (aiColor == ChessColor.black &&
                _blackConsecutiveChecks >= 3) {
              _gameOverResult = '红方胜利 (黑方长将判负)';
            } else {
              _gameOverResult = '双方和棋 (三次重复局面)';
            }
            _triggerCheckmateAnimation(
              isForfeit ? '违 规' : '和 局',
              _gameOverResult,
            );
            if (isForfeit) {
              ChessVoiceService.announceForfeit(_gameOverResult);
            } else {
              ChessVoiceService.announceDraw();
            }
            return;
          }

          // Check GameOver
          final opponentLegalMoves = ChessEngine.getLegalMoves(
            _board,
            nextTurn,
          );
          if (opponentLegalMoves.isEmpty) {
            _isGameOver = true;
            if (isOpponentChecked) {
              final mateStyle = ChessEngine.getCheckmateType(_board, aiColor);
              _gameOverResult = aiColor == ChessColor.red
                  ? '红方胜利 (将死)'
                  : '黑方胜利 (将死)';
              _triggerCheckmateAnimation(mateStyle, _gameOverResult);
              ChessVoiceService.announceCheckmate(mateStyle);
            } else {
              _gameOverResult = aiColor == ChessColor.red
                  ? '红方胜利 (困毙)'
                  : '黑方胜利 (困毙)';
              _triggerCheckmateAnimation('困 毙', _gameOverResult);
              ChessVoiceService.announceStalemate();
            }
            return;
          }

          if (isOpponentChecked) {
            ChessVoiceService.announceCheck();
            CustomToast.showInfo(context, '将 军！');
          }

          _turn = nextTurn;
        });
      } else {
        // AI has no moves, AI is stalemated or checkmated -> Player Wins
        setState(() {
          _isAILoading = false;
          _isGameOver = true;
          _gameOverResult = _playerColor == ChessColor.red
              ? '红方胜利 (AI无棋可走)'
              : '黑方胜利 (AI无棋可走)';
        });

        final isAIChecked = ChessEngine.isKingInCheck(_turn, _board);
        if (isAIChecked) {
          final mateStyle = ChessEngine.getCheckmateType(_board, _playerColor);
          _triggerCheckmateAnimation(mateStyle, _gameOverResult);
          ChessVoiceService.announceCheckmate(mateStyle);
        } else {
          _triggerCheckmateAnimation('困 毙', _gameOverResult);
          ChessVoiceService.announceStalemate();
        }
      }
    });
  }

  // Resign (认输) Action
  void _resign() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          '确认认输吗？',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text('承认失败并结束本局游戏。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _turnTimer?.cancel();
              _pauseGameDurationTimer();
              if (_currentMode == GameMode.onlinePlayer) {
                widget.networkService?.sendResign();
                setState(() {
                  _isGameOver = true;
                  _gameOverResult = _playerColor == ChessColor.red
                      ? '黑方胜利 (玩家认输)'
                      : '红方胜利 (玩家认输)';
                });
                _triggerCheckmateAnimation('你 输 了 😢', _gameOverResult);
              } else {
                setState(() {
                  _isGameOver = true;
                  if (_currentMode == GameMode.doublePlayer) {
                    _gameOverResult = _turn == ChessColor.red
                        ? '黑方胜利 (红方认输)'
                        : '红方胜利 (黑方认输)';
                  } else {
                    _gameOverResult = _playerColor == ChessColor.red
                        ? 'AI胜利 (玩家认输)'
                        : '玩家胜利 (AI认输)';
                  }
                });
                _showGameOverDialog();
              }
            },
            child: const Text(
              '确定认输',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // Display Game Over Dialog
  void _recordChessMatch() {
    if (_matchRecorded) return;
    _matchRecorded = true;

    unawaited(
      MatchRecordStore.instance.addRecord(
        gameType: 'chess',
        gameTitle: '中国象棋',
        mode: _chessModeLabel(),
        result: _chessMatchResult(),
        detail: _gameOverResult,
        durationSeconds: _gameDurationSeconds,
        moves: _moveHistoryLog.length,
      ),
    );
  }

  MatchResult _chessMatchResult() {
    if (_gameOverResult.contains('和')) {
      return MatchResult.draw;
    }
    if (_isLocalTwoPlayerMode) {
      return MatchResult.completed;
    }
    return _isPlayerWinResult() ? MatchResult.win : MatchResult.loss;
  }

  bool _isPlayerWinResult() {
    if (_gameOverResult.contains('玩家胜利') || _gameOverResult.contains('挑战成功')) {
      return true;
    }
    if (_gameOverResult.contains('AI胜利') || _gameOverResult.contains('挑战失败')) {
      return false;
    }
    final playerSide = _playerColor == ChessColor.red ? '红方胜利' : '黑方胜利';
    return _gameOverResult.contains(playerSide);
  }

  String _chessModeLabel() {
    if (_isOnlineBlindChess) {
      return '盲翻联机';
    }
    return switch (_currentMode) {
      GameMode.onlinePlayer => '在线联机',
      GameMode.aiBattle => '人机对战',
      GameMode.doublePlayer => '同屏双人',
      GameMode.blindChess => '盲翻暗战',
      GameMode.endgame => '残局挑战',
      GameMode.dailyChallenge => '今日挑战',
      GameMode.menu => '未开始',
    };
  }

  void _showGameOverDialog() {
    _recordChessMatch();
    final isWin =
        _gameOverResult.contains(_playerColor == ChessColor.red ? '红' : '黑') &&
        _currentMode != GameMode.doublePlayer;

    if (isWin && _currentMode == GameMode.dailyChallenge) {
      final now = DateTime.now();
      _lastCompletedDailyDate = "${now.year}-${now.month}-${now.day}";
    }

    showDialog(
      context: context,
      barrierDismissible: true, // Allow dismissing by tapping outside
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Center(
          child: Text(
            _isLocalTwoPlayerMode ? '游戏结束' : (isWin ? '挑战成功！🎉' : '挑战失败 😢'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Text(
              _gameOverResult,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                color: isWin ? Colors.green.shade700 : Colors.red.shade700,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _currentMode == GameMode.endgame ||
                      _currentMode == GameMode.dailyChallenge
                  ? (isWin
                        ? (_currentMode == GameMode.dailyChallenge
                              ? '恭喜你完成了今日挑战！'
                              : '恭喜你成功破解了这局经典残局！')
                        : '胜败兵家常事，重新开局再尝试一下吧。')
                  : '精彩的一局对决！',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: const Text(
              '查看棋局',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.of(context).pop();
              _exitToMenu();
            },
            child: const Text('返回大厅'),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC0392B),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.of(context).pop();
              if (_currentMode == GameMode.onlinePlayer) {
                _requestOnlineRestart();
              } else {
                _restartGame();
              }
            },
            child: const Text(
              '再来一局',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _canPop || _currentMode == GameMode.menu,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (_isGameOver) {
          _exitToMenu();
          return;
        }
        final shouldPop = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('确定要退出对局吗？'),
            content: const Text('退出对局后，当前的游戏进度将无法保存。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('继续游戏'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('确定退出', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        );
        if (shouldPop == true && context.mounted) {
          _exitToMenu();
        }
      },
      child: Scaffold(
        backgroundColor: _currentMode == GameMode.menu
            ? const Color(0xFFF4F6F9)
            : const Color(0xFF0C0B14),
        appBar: _currentMode == GameMode.menu
            ? AppBar(
                title: const Text(
                  '中国象棋',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C3E50),
                  ),
                ),
                centerTitle: true,
                backgroundColor: Colors.transparent,
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: Color(0xFF2C3E50),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
                actions: [
                  IconButton(
                    icon: Icon(
                      ChessVoiceService.isEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      color: const Color(0xFF2C3E50),
                    ),
                    onPressed: () {
                      setState(() {
                        ChessVoiceService.setEnabled(
                          !ChessVoiceService.isEnabled,
                        );
                      });
                      if (ChessVoiceService.isEnabled) {
                        ChessVoiceService.speak("开启语音播报");
                      }
                    },
                    tooltip: '语音播报开关',
                  ),
                ],
              )
            : null,
        body: SafeArea(
          child: Stack(
            children: [
              _currentMode == GameMode.menu
                  ? _buildMainMenu()
                  : _buildGameplayScreen(),
              if (_showCheckmateAnimation) _buildCheckmateOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  // Build the Chess Mode Selection Menu
  Widget _buildMainMenu() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Beautiful Header Card
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8E6A3B), Color(0xFF5C4017)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF5C4017).withValues(alpha: 0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Column(
                  children: [
                    Text(
                      '楚河漢界',
                      style: TextStyle(
                        color: Color(0xFFFFF1D6),
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 8,
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      '经典国粹 · 指尖弈局',
                      style: TextStyle(
                        color: Color(0xFFE5D2B3),
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Card 0: Daily Challenge
              _buildDailyChallengeCard(),
              const SizedBox(height: 20),

              // Card 1: Same Device Battle
              _buildMenuCard(
                title: '双人同屏对战',
                subtitle: '面对面交手，支持开启棋盘轮流翻转，享受最纯粹的线下手谈乐趣。',
                icon: Icons.people_outline_rounded,
                color: const Color(0xFF2C3E50),
                onTap: () => _startStandardGame(GameMode.doublePlayer),
              ),
              const SizedBox(height: 20),

              // Card 2: Blind Flip Battle
              _buildMenuCard(
                title: '盲翻暗战',
                subtitle: '棋子随机盖住，翻开后才能移动；可吃己方棋，帅或将被吃即落败。',
                icon: Icons.visibility_off_rounded,
                color: const Color(0xFF6D4C41),
                onTap: () => _startStandardGame(GameMode.blindChess),
              ),
              const SizedBox(height: 20),

              _buildMenuCard(
                title: '盲翻联机对战',
                subtitle: '创建盲翻房间与好友远程对局，双方共享同一盘暗棋布局。',
                icon: Icons.travel_explore_rounded,
                color: const Color(0xFF8E6B3A),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) =>
                          const LobbyPage(gameMode: 'blind_chess'),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),

              // Card 3: AI Battle
              _buildMenuCard(
                title: '人机深度对弈',
                subtitle: '内置自研阿尔法-贝塔剪枝引擎。可调节简单/中等/困难难度，随时随地精进棋艺。',
                icon: Icons.smart_toy_outlined,
                color: const Color(0xFFC0392B),
                onTap: () => _startStandardGame(GameMode.aiBattle),
              ),
              const SizedBox(height: 20),

              // Card 4: Endgame Puzzles
              _buildMenuCard(
                title: '经典残局闯关',
                subtitle: '精选“单兵夺势”、“双马饮泉”等经典残局关卡，考验在绝境中破局将死的棋力！',
                icon: Icons.extension_outlined,
                color: const Color(0xFFD35400),
                onTap: () => _showEndgameSelector(),
              ),
              const SizedBox(height: 20),

              // Card 5: Online Multiplayer
              _buildMenuCard(
                title: '联机双人对战',
                subtitle: '创建房间或输入房间号，与好友进行远程联机手谈，支持悔棋协商与局内语音。',
                icon: Icons.wifi_rounded,
                color: const Color(0xFF27AE60),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const LobbyPage(gameMode: 'chess'),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: Colors.grey.shade100),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C3E50),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF7F8C8D),
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.grey,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  // Build the Daily Challenge Card widget
  Widget _buildDailyChallengeCard() {
    final lvl = _getDailyChallengeLevel();
    final completed = _isDailyChallengeCompletedToday();

    return InkWell(
      onTap: _startDailyChallenge,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF2C3E50), Color(0xFF34495E)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2C3E50).withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: const Color(0xFFE5D2B3).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.star_rounded,
                color: Color(0xFFE5D2B3),
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        '每日挑战',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: completed
                              ? Colors.green.shade600
                              : const Color(0xFFD35400),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          completed ? '已通关' : '未挑战',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '今日关卡: ${lvl.title}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFBDC3C7),
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Color(0xFFBDC3C7),
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  // Display Endgame Selector Sheet
  void _showEndgameSelector() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: Colors.white,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '选择残局关卡',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2C3E50),
                ),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: chessEndgameLevels.length,
                  itemBuilder: (context, index) {
                    final lvl = chessEndgameLevels[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                      color: const Color(0xFFF8F9FA),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        title: Text(
                          lvl.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          lvl.description,
                          style: const TextStyle(fontSize: 12, height: 1.3),
                        ),
                        trailing: const Icon(
                          Icons.play_circle_outline_rounded,
                          color: Color(0xFFD35400),
                          size: 28,
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          _startEndgame(lvl);
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGameplayScreen() {
    // 1. Determine names
    String redName = '';
    String blackName = '';
    if (_isLocalTwoPlayerMode) {
      if (_currentMode == GameMode.blindChess && !_blindColorsAssigned) {
        redName = '红方待定';
        blackName = '黑方待定';
      } else {
        redName = '红方';
        blackName = '黑方';
      }
    } else if (_currentMode == GameMode.onlinePlayer) {
      if (_isOnlineBlindChess && !_blindColorsAssigned) {
        redName = '红方待定';
        blackName = '黑方待定';
      } else {
        redName = _playerColor == ChessColor.red ? '我' : '对手';
        blackName = _playerColor == ChessColor.black ? '我' : '对手';
      }
    } else if (_currentMode == GameMode.aiBattle) {
      redName = _playerColor == ChessColor.red ? '你' : 'AI 铁将';
      blackName = _playerColor == ChessColor.black ? '你' : 'AI 铁将';
    } else {
      redName = '我';
      blackName = 'AI 铁将';
    }

    // 2. Determine timer values
    String redTimeStr = '';
    String blackTimeStr = '';
    if (_currentMode == GameMode.onlinePlayer) {
      if (!_opponentJoined || (_isOnlineBlindChess && !_blindColorsAssigned)) {
        redTimeStr = '--:--';
        blackTimeStr = '--:--';
      } else {
        if (_turn == ChessColor.red) {
          redTimeStr = _formatPlayerTimer(_secondsRemaining);
          blackTimeStr = '--:--';
        } else {
          redTimeStr = '--:--';
          blackTimeStr = _formatPlayerTimer(_secondsRemaining);
        }
      }
    } else {
      redTimeStr = _formatPlayerTimer(_redSecondsRemaining);
      blackTimeStr = _formatPlayerTimer(_blackSecondsRemaining);
    }

    // 3. Determine active flags
    final isBlindPendingColor = _isBlindChessMode && !_blindColorsAssigned;
    final isRedActive = isBlindPendingColor
        ? false
        : (_currentMode == GameMode.onlinePlayer
              ? (_opponentJoined && _turn == ChessColor.red)
              : (_turn == ChessColor.red));
    final isBlackActive = isBlindPendingColor
        ? false
        : (_currentMode == GameMode.onlinePlayer
              ? (_opponentJoined && _turn == ChessColor.black)
              : (_turn == ChessColor.black));

    // 4. Mode dynamic subtext/title
    String gameTitle = '象棋 · 经典对局';
    if (_currentMode == GameMode.doublePlayer) {
      gameTitle = '象棋 · 双人对决';
    } else if (_currentMode == GameMode.blindChess) {
      gameTitle = '象棋 · 盲翻暗战';
    } else if (_currentMode == GameMode.aiBattle) {
      gameTitle = '象棋 · AI 对战';
    } else if (_isOnlineBlindChess) {
      gameTitle = widget.roomId != null
          ? '盲翻房间: ${widget.roomId}'
          : '象棋 · 盲翻联机';
    } else if (_currentMode == GameMode.onlinePlayer) {
      gameTitle = widget.roomId != null ? '房间: ${widget.roomId}' : '象棋 · 联机对战';
    } else if (_currentMode == GameMode.dailyChallenge) {
      gameTitle = '象棋 · 每日挑战';
    } else if (_currentMode == GameMode.endgame) {
      gameTitle = '象棋 · 残局闯关';
    }

    return Column(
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
                onTap: () {
                  if (_currentMode != GameMode.menu) {
                    if (_isGameOver) {
                      _exitToMenu();
                      return;
                    }
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('确定要退出对局吗？'),
                        content: const Text('退出对局后，当前的游戏进度将无法保存。'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('继续游戏'),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              _exitToMenu();
                            },
                            child: const Text(
                              '确定退出',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    );
                  } else {
                    Navigator.of(context).pop();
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
                  Text(
                    gameTitle,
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.02),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    // Red Player (Left)
                    Expanded(
                      child: Row(
                        children: [
                          // Red Avatar
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFFE74C3C), Color(0xFFC0392B)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: isRedActive
                                    ? const Color(0xFFFFD700)
                                    : Colors.transparent,
                                width: 2,
                              ),
                              boxShadow: [
                                if (isRedActive)
                                  BoxShadow(
                                    color: const Color(
                                      0xFFFFD700,
                                    ).withValues(alpha: 0.4),
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                  ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                '红',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Name and timer
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        redName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      '(红方)',
                                      style: TextStyle(
                                        color: Colors.redAccent.shade200,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '剩余时间 $redTimeStr',
                                  style: TextStyle(
                                    color: isRedActive
                                        ? Colors.white70
                                        : Colors.white30,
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

                    // Black Player (Right)
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Name and timer (right aligned)
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      '(黑方)',
                                      style: TextStyle(
                                        color: Colors.blueAccent.shade100,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 10,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Flexible(
                                      child: Text(
                                        blackName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '剩余时间 $blackTimeStr',
                                  style: TextStyle(
                                    color: isBlackActive
                                        ? Colors.white70
                                        : Colors.white30,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Black Avatar
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF2E2D38),
                              border: Border.all(
                                color: isBlackActive
                                    ? const Color(0xFFFFD700)
                                    : Colors.transparent,
                                width: 2,
                              ),
                              boxShadow: [
                                if (isBlackActive)
                                  BoxShadow(
                                    color: const Color(
                                      0xFFFFD700,
                                    ).withValues(alpha: 0.4),
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                  ),
                              ],
                            ),
                            child: Center(
                              child:
                                  (_currentMode == GameMode.aiBattle ||
                                      _currentMode == GameMode.endgame ||
                                      _currentMode == GameMode.dailyChallenge)
                                  ? const Icon(
                                      Icons.memory_rounded,
                                      color: Colors.white70,
                                      size: 20,
                                    )
                                  : const Text(
                                      '黑',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_currentMode == GameMode.onlinePlayer &&
                  _opponentLatestChat != null)
                Positioned(
                  top: 50,
                  right: 12,
                  child: _buildSpeechBubble(
                    _opponentLatestChat!,
                    isLeft: false,
                  ),
                ),
              if (_currentMode == GameMode.onlinePlayer &&
                  _myLatestChat != null)
                Positioned(
                  top: 50,
                  left: 12,
                  child: _buildSpeechBubble(_myLatestChat!, isLeft: true),
                ),
            ],
          ),
        ),

        // D. Main Chess Board wrapped in premium rounded card
        Expanded(
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(
                  0xFF26100E,
                ), // Reddish-brown board border frame
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ChessBoardWidget(
                  board: _board,
                  selectedPosition: _selectedPosition,
                  validMoves: _validMoves,
                  lastMoveFrom: _lastMoveFrom,
                  lastMoveTo: _lastMoveTo,
                  checkedKingPosition: _checkedKingPosition,
                  hintFrom: _hintFrom,
                  hintTo: _hintTo,
                  isRotated: _isFlipped,
                  hiddenPositions: _isBlindChessMode
                      ? _blindHiddenPositions
                      : const <String>{},
                  onTap: _handleTap,
                ),
              ),
            ),
          ),
        ),

        // E. Notation Log Panel
        _buildNotationLogPanel(),
        const SizedBox(height: 4),

        // F. Primary Actions Footer Buttons
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              // Button 1: Undo
              _buildFooterButton(
                icon: Icons.undo_rounded,
                label: '悔棋',
                bgColor: const Color(0xFF1E1C2F),
                textColor: const Color(0xFFB0B0C0),
                onTap: _currentMode == GameMode.onlinePlayer
                    ? ((!_isOnlineBlindChess &&
                              !_isGameOver &&
                              !_isMyOnlineTurn &&
                              _history.isNotEmpty &&
                              _opponentJoined)
                          ? () {
                              widget.networkService!.sendUndoRequest();
                              CustomToast.showInfo(context, '已发送悔棋请求，等待同意...');
                            }
                          : null)
                    : (!_isAILoading &&
                              !_isBlindChessMode &&
                              (_isLocalTwoPlayerMode
                                  ? _history.isNotEmpty
                                  : _history.length >= 2)
                          ? _executeUndo
                          : null),
              ),
              const SizedBox(width: 12),

              // Button 2: Hint / Chat
              _currentMode == GameMode.onlinePlayer
                  ? _buildFooterButton(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: '聊天',
                      bgColor: const Color(0xFF2A2315),
                      textColor: const Color(0xFFFFB800),
                      onTap: _opponentJoined ? _showChatDialog : null,
                    )
                  : _buildFooterButton(
                      icon: Icons.lightbulb_outline_rounded,
                      label: '提示',
                      bgColor: const Color(0xFF2A2315),
                      textColor: const Color(0xFFFFB800),
                      onTap:
                          (!_isAILoading && !_isGameOver && !_isBlindChessMode)
                          ? _showMoveHint
                          : null,
                    ),
              const SizedBox(width: 12),

              // Button 3: Flip Board
              _buildFooterButton(
                icon: Icons.refresh_rounded,
                label: '翻转',
                bgColor: const Color(0xFF122435),
                textColor: const Color(0xFF00A2FF),
                onTap: () {
                  setState(() {
                    _isFlipped = !_isFlipped;
                  });
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
      ],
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

  Widget _buildNotationLogPanel() {
    final isDark = _currentMode != GameMode.menu;
    return Container(
      height: 34, // Reclaimed space for board size
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 2,
      ), // Reduced vertical margin
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : const Color(0xFFEBEBEB).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: _moveHistoryLog.isEmpty
          ? Center(
              child: Text(
                '暂无对局记录',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white30 : Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          : ListView.builder(
              scrollDirection: Axis.horizontal,
              reverse:
                  true, // Show latest moves first (scroll from right to left)
              itemCount: _moveHistoryLog.length,
              itemBuilder: (context, index) {
                final idx = _moveHistoryLog.length - 1 - index;
                final isLatest = idx == _moveHistoryLog.length - 1;
                final log = _moveHistoryLog[idx];
                return Center(
                  child: Container(
                    margin: const EdgeInsets.only(right: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ), // More compact padding
                    decoration: BoxDecoration(
                      color: isLatest
                          ? const Color(0xFF8E6A3B)
                          : (isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.white),
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: [
                        if (!isLatest)
                          const BoxShadow(
                            color: Colors.black12,
                            blurRadius: 2,
                            offset: Offset(0, 1),
                          ),
                      ],
                    ),
                    child: Text(
                      '${idx + 1}. $log',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isLatest
                            ? Colors.white
                            : (isDark
                                  ? Colors.white70
                                  : const Color(0xFF5C4017)),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _formatPlayerTimer(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _showMoreOptionsBottomSheet() {
    final isAIMode = _currentMode == GameMode.aiBattle;
    final isEndgameMode =
        _currentMode == GameMode.endgame ||
        _currentMode == GameMode.dailyChallenge;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF12111E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Handle line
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

                    // Main universal actions
                    Row(
                      children: [
                        // Restart
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              Navigator.pop(context);
                              if (_currentMode == GameMode.onlinePlayer) {
                                _requestOnlineRestart();
                              } else {
                                _restartGame();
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
                              _resign();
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

                    // Voice Service toggle
                    ListTile(
                      leading: Icon(
                        ChessVoiceService.isEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: Colors.white70,
                      ),
                      title: const Text(
                        '语音播报',
                        style: TextStyle(color: Colors.white70),
                      ),
                      trailing: Switch(
                        value: ChessVoiceService.isEnabled,
                        activeThumbColor: Colors.amberAccent,
                        onChanged: (val) {
                          setState(() {
                            ChessVoiceService.setEnabled(val);
                          });
                          setSheetState(() {});
                          if (val) {
                            ChessVoiceService.speak("开启语音播报");
                          }
                        },
                      ),
                    ),

                    // AI Settings
                    if (isAIMode) ...[
                      const Divider(color: Colors.white10),
                      const SizedBox(height: 8),
                      // Switch side
                      ListTile(
                        leading: const Icon(
                          Icons.swap_horizontal_circle_outlined,
                          color: Colors.white70,
                        ),
                        title: const Text(
                          '执黑 / 执红 交换',
                          style: TextStyle(color: Colors.white70),
                        ),
                        subtitle: Text(
                          '当前你执：${_playerColor == ChessColor.red ? "红方" : "黑方"}',
                          style: const TextStyle(
                            color: Colors.white30,
                            fontSize: 12,
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          _switchSide();
                        },
                      ),
                      const SizedBox(height: 8),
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
                        children: [1, 2, 3].map((diff) {
                          final label = diff == 1
                              ? '简单'
                              : diff == 2
                              ? '中等'
                              : '困难';
                          final isSelected = _aiDifficulty == diff;
                          return ChoiceChip(
                            label: Text(
                              label,
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.black
                                    : Colors.white70,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: Colors.amberAccent,
                            backgroundColor: const Color(0xFF1E1C2F),
                            showCheckmark: false,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _aiDifficulty = diff;
                                });
                                setSheetState(() {});
                                CustomToast.showInfo(context, '难度已切换为: $label');
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ],

                    // Double player settings
                    if (_isLocalTwoPlayerMode) ...[
                      const Divider(color: Colors.white10),
                      // Auto rotate board switch
                      ListTile(
                        leading: const Icon(
                          Icons.autorenew_rounded,
                          color: Colors.white70,
                        ),
                        title: const Text(
                          '轮流翻转棋盘',
                          style: TextStyle(color: Colors.white70),
                        ),
                        subtitle: const Text(
                          '每回合自动旋转棋盘以适应面对面双人对弈',
                          style: TextStyle(color: Colors.white30, fontSize: 12),
                        ),
                        trailing: Switch(
                          value: _autoRotate,
                          activeThumbColor: Colors.amberAccent,
                          onChanged: (val) {
                            setState(() {
                              _autoRotate = val;
                              if (!val) {
                                _isFlipped = false;
                              } else {
                                _isFlipped = _turn == ChessColor.black;
                              }
                            });
                            setSheetState(() {});
                          },
                        ),
                      ),
                    ],

                    // Endgame levels selector
                    if (isEndgameMode &&
                        _currentMode != GameMode.dailyChallenge) ...[
                      const Divider(color: Colors.white10),
                      ListTile(
                        leading: const Icon(
                          Icons.list_alt_rounded,
                          color: Colors.white70,
                        ),
                        title: const Text(
                          '关卡列表',
                          style: TextStyle(color: Colors.white70),
                        ),
                        subtitle: const Text(
                          '查看并切换其他经典残局关卡',
                          style: TextStyle(color: Colors.white30, fontSize: 12),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          _showEndgameSelector();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _triggerCheckmateAnimation(String title, String subtitle) {
    _pauseGameDurationTimer();
    setState(() {
      _showCheckmateAnimation = true;
      _animationTitle = title;
      _animationSubtitle = subtitle;
    });
    _checkmateController?.reset();
    _checkmateController?.forward();

    // After 3 seconds, automatically show the game over options dialog
    Future.delayed(const Duration(milliseconds: 3000), () {
      if (mounted && _showCheckmateAnimation) {
        setState(() {
          _showCheckmateAnimation = false;
        });
        _showGameOverDialog();
      }
    });
  }

  Widget _buildCheckmateOverlay() {
    return AnimatedBuilder(
      animation: _checkmateController!,
      builder: (context, child) {
        final opacity = _opacityAnimation!.value;
        final scale = _scaleAnimation!.value;
        final progress = _checkmateController!.value;

        return Positioned.fill(
          child: Container(
            color: Colors.black.withValues(alpha: opacity * 0.65),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: opacity * 6,
                sigmaY: opacity * 6,
              ),
              child: Stack(
                children: [
                  // Radial burst particles
                  Positioned.fill(
                    child: CustomPaint(
                      painter: ParticleExplosionPainter(progress: progress),
                    ),
                  ),
                  // Central golden-red card
                  Center(
                    child: Transform.scale(
                      scale: scale,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 40,
                          vertical: 30,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF8E1B10),
                              Color(0xFFC0392B),
                              Color(0xFF8E1B10),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: const Color(0xFFFFD700),
                            width: 2,
                          ), // Gold border
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.5),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                            BoxShadow(
                              color: const Color(
                                0xFFFFD700,
                              ).withValues(alpha: opacity * 0.35),
                              blurRadius: 30,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Gold Emblem or Icon
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(
                                  0xFFFFD700,
                                ).withValues(alpha: 0.15),
                                border: Border.all(
                                  color: const Color(0xFFFFD700),
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.military_tech_rounded, // Gold medal icon
                                color: Color(0xFFFFD700),
                                size: 40,
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Title "绝 杀"
                            Text(
                              _animationTitle,
                              style: const TextStyle(
                                color: Color(0xFFFFD700),
                                fontSize: 38,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 10,
                                shadows: [
                                  Shadow(
                                    color: Colors.black54,
                                    offset: Offset(2, 2),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Subtitle
                            Text(
                              _animationSubtitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFFFF1D6),
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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

class ParticleExplosionPainter extends CustomPainter {
  final double progress;

  ParticleExplosionPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final paint = Paint()..style = PaintingStyle.fill;
    final center = Offset(size.width / 2, size.height / 2);
    final random = Random(
      42,
    ); // Seeded random for consistent particle directions

    // Draw 40 particles radiating outwards
    for (int i = 0; i < 40; i++) {
      final angle = random.nextDouble() * 2 * pi;
      final speed = 60.0 + random.nextDouble() * 160.0;
      final distance = speed * progress;

      final px = center.dx + cos(angle) * distance;
      final py = center.dy + sin(angle) * distance;

      // Color transition from Gold to Red to Transparent
      final opacity = (1.0 - progress).clamp(0.0, 1.0);
      final sizeVal = (8.0 * (1.0 - progress * 0.7)).clamp(1.0, 12.0);

      paint.color = Color.lerp(
        const Color(0xFFFFD700), // Gold
        const Color(0xFFC0392B), // Red
        progress,
      )!.withValues(alpha: opacity);

      canvas.drawCircle(Offset(px, py), sizeVal, paint);
    }
  }

  @override
  bool shouldRepaint(covariant ParticleExplosionPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
