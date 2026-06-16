import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'package:web_socket_channel/web_socket_channel.dart';

class NetworkService {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  Timer? _reconnectTimer;
  String? roomId;
  int? myPlayer; // 1 for black, 2 for white
  String? _pendingRoomId;
  String? _url;
  bool _isDisposed = false;
  bool isReconnecting = false;

  Function(String roomId, int player)? onRoomCreated;
  Function(int player)? onJoined;
  Function()? onOpponentJoined;
  Function(int row, int col)? onMoveReceived;
  Function()? onRestartReceived;
  Function()? onOpponentLeft;
  Function()? onOpponentDisconnected;
  Function(bool wasLocal)? onReconnected;
  Function(String message)? onError;
  Function()? onUndoRequest;
  Function(bool agreed)? onUndoResponse;
  Function(String? reason)? onResign;
  Function(String message)? onRoomDisbanded;
  Function(String gameMode, dynamic mines)? onInitGame;
  Function(int row, int col, String clickType)? onMinesweeperMoveReceived;
  Function(int fromRow, int fromCol, int toRow, int toCol)? onChessMoveReceived;
  Function(
    List<dynamic> boardData,
    int turnVal,
    List<dynamic> historyData,
    Map<String, dynamic>? lastMoveFrom,
    Map<String, dynamic>? lastMoveTo,
    Map<String, dynamic>? checkedKingPosition,
    List<int>? turnHistory,
    List<int>? redChecksHistory,
    List<int>? blackChecksHistory,
    int? redConsecutiveChecks,
    int? blackConsecutiveChecks,
    List<String>? moveHistoryLog,
    List<String>? blindHiddenPositions,
    List<List<String>>? blindHiddenHistory,
    bool? gameOver,
    String? gameOverResult,
    Map<String, dynamic>? syncExtras,
  )?
  onSyncStateReceived;
  Function(String message, int senderPlayer)? onChatReceived;
  Function(Map<String, dynamic> data)? onDrawGuessReceived;
  Function(Map<String, dynamic> data)? onPointDuelReceived;
  Function(int player)? onPlayerJoined;
  Function(int player)? onPlayerLeft;
  Function(int player)? onPlayerReconnected;
  Function(int player)? onPlayerDisconnected;

  Future<void> connect(String url) async {
    _url = url;
    _isDisposed = false;
    _pendingRoomId = null;
    _reconnectAttempts = 0;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _connectInternal();
  }

  Future<void> _connectInternal([bool isReconnect = false]) async {
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    try {
      final channel = WebSocketChannel.connect(Uri.parse(_url!));
      _channel = channel;

      _subscription = channel.stream.listen(
        _handleMessage,
        onError: (e) {
          if (!_isDisposed && roomId != null) {
            _scheduleReconnect();
          } else if (!_isDisposed) {
            onError?.call('Connection error: $e');
          }
        },
        onDone: () {
          if (!_isDisposed && roomId != null) {
            _scheduleReconnect();
          } else if (!_isDisposed) {
            onError?.call('Disconnected from server');
          }
        },
      );

      await channel.ready;
      if (_isDisposed || !identical(_channel, channel)) {
        return;
      }

      if (isReconnect) {
        isReconnecting = true;
        _send({'type': 'reconnect', 'roomId': roomId, 'player': myPlayer});
      }
    } catch (e) {
      if (!_isDisposed && roomId != null) {
        _scheduleReconnect();
      } else if (!_isDisposed) {
        onError?.call('Could not connect: $e');
      }
      rethrow;
    }
  }

  int _reconnectAttempts = 0;
  void _scheduleReconnect() {
    if (_isDisposed) return;
    if (_reconnectTimer?.isActive ?? false) {
      return; // Prevent duplicate reconnection timers
    }

    if (_reconnectAttempts >= 15) {
      if (!_isDisposed) {
        onOpponentLeft?.call(); // Treat as hard disconnect
      }
      return;
    }
    _reconnectAttempts++;
    _reconnectTimer = Timer(const Duration(seconds: 2), () {
      if (!_isDisposed) {
        unawaited(_connectInternal(true).catchError((_) {}));
      }
    });
  }

  void _handleMessage(dynamic message) {
    try {
      // ignore: avoid_print
      print('WebSocket Received: $message');
      final data = jsonDecode(message as String);
      final type = data['type'];

      switch (type) {
        case 'room_created':
          _reconnectAttempts = 0;
          roomId = data['roomId'];
          _pendingRoomId = null;
          myPlayer = data['player'];
          onRoomCreated?.call(roomId!, myPlayer!);
          break;
        case 'joined':
          _reconnectAttempts = 0;
          roomId = data['roomId'] as String? ?? _pendingRoomId ?? roomId;
          _pendingRoomId = null;
          myPlayer = data['player'];
          onJoined?.call(myPlayer!);
          break;
        case 'opponent_joined':
          onOpponentJoined?.call();
          if (data['player'] != null) {
            onPlayerJoined?.call(data['player'] as int);
          }
          break;
        case 'opponent_disconnected':
          onOpponentDisconnected?.call();
          if (data['player'] != null) {
            onPlayerDisconnected?.call(data['player'] as int);
          }
          break;
        case 'reconnected':
          _reconnectAttempts = 0;
          final wasLocal = isReconnecting;
          isReconnecting = false;
          onReconnected?.call(wasLocal);
          if (data['player'] != null) {
            onPlayerReconnected?.call(data['player'] as int);
          }
          break;
        case 'make_move':
          if (data['game'] == 'draw_guess') {
            onDrawGuessReceived?.call(data);
          } else if (data['game'] == 'point_duel') {
            onPointDuelReceived?.call(Map<String, dynamic>.from(data));
          } else if (data['game'] == 'minesweeper') {
            onMinesweeperMoveReceived?.call(
              data['row'] as int,
              data['col'] as int,
              data['clickType'] as String,
            );
          } else if (data['game'] == 'chess') {
            onChessMoveReceived?.call(
              data['fromRow'] as int,
              data['fromCol'] as int,
              data['toRow'] as int,
              data['toCol'] as int,
            );
          } else {
            onMoveReceived?.call(data['row'] as int, data['col'] as int);
          }
          break;
        case 'init_game':
          // ignore: avoid_print
          print(
            'NetworkService: received init_game message. onInitGame callback is null? ${onInitGame == null}',
          );
          onInitGame?.call(data['gameMode'] as String, data['mines']);
          break;
        case 'restart_game':
          onRestartReceived?.call();
          break;
        case 'opponent_left':
          onOpponentLeft?.call();
          if (data['player'] != null) {
            onPlayerLeft?.call(data['player'] as int);
          }
          break;
        case 'undo_request':
          onUndoRequest?.call();
          break;
        case 'undo_response':
          onUndoResponse?.call(data['agreed'] as bool);
          break;
        case 'resign':
          onResign?.call(data['reason'] as String?);
          break;
        case 'sync_state':
          onSyncStateReceived?.call(
            data['board'] as List<dynamic>,
            data['turn'] as int,
            data['history'] as List<dynamic>,
            data['lastMoveFrom'] != null
                ? Map<String, dynamic>.from(data['lastMoveFrom'] as Map)
                : null,
            data['lastMoveTo'] != null
                ? Map<String, dynamic>.from(data['lastMoveTo'] as Map)
                : null,
            data['checkedKingPosition'] != null
                ? Map<String, dynamic>.from(data['checkedKingPosition'] as Map)
                : null,
            data['turnHistory'] != null
                ? List<int>.from(data['turnHistory'] as List)
                : null,
            data['redChecksHistory'] != null
                ? List<int>.from(data['redChecksHistory'] as List)
                : null,
            data['blackChecksHistory'] != null
                ? List<int>.from(data['blackChecksHistory'] as List)
                : null,
            data['redConsecutiveChecks'] as int?,
            data['blackConsecutiveChecks'] as int?,
            data['moveHistoryLog'] != null
                ? List<String>.from(data['moveHistoryLog'] as List)
                : null,
            data['blindHiddenPositions'] != null
                ? List<String>.from(data['blindHiddenPositions'] as List)
                : null,
            data['blindHiddenHistory'] != null
                ? (data['blindHiddenHistory'] as List)
                      .map((entry) => List<String>.from(entry as List))
                      .toList()
                : null,
            data['gameOver'] as bool?,
            data['gameOverResult'] as String?,
            Map<String, dynamic>.from(data as Map),
          );
          break;
        case 'chat':
          onChatReceived?.call(
            data['message'] as String,
            data['sender'] as int,
          );
          break;
        case 'error':
          if (_pendingRoomId != null) {
            _pendingRoomId = null;
            roomId = null;
          }
          onError?.call(data['message'] ?? 'Unknown error');
          break;
        case 'room_disbanded':
          onRoomDisbanded?.call(data['message'] ?? '房间已解散');
          break;
      }
    } catch (e, stack) {
      // ignore: avoid_print
      print('Error parsing WebSocket message: $e');
      // ignore: avoid_print
      print(stack);
      developer.log('Error parsing message', error: e, stackTrace: stack);
    }
  }

  void createRoom(String gameType) {
    _send({'type': 'create_room', 'gameType': gameType});
  }

  void joinRoom(String id, String gameType) {
    _pendingRoomId = id.trim();
    _send({
      'type': 'join_room',
      'roomId': _pendingRoomId,
      'gameType': gameType,
    });
  }

  void makeMove(int row, int col) {
    _send({'type': 'make_move', 'roomId': roomId, 'row': row, 'col': col});
  }

  void makeMinesweeperMove(int row, int col, String clickType) {
    _send({
      'type': 'make_move',
      'roomId': roomId,
      'game': 'minesweeper',
      'clickType': clickType,
      'row': row,
      'col': col,
    });
  }

  void makeChessMove(int fromRow, int fromCol, int toRow, int toCol) {
    _send({
      'type': 'make_move',
      'roomId': roomId,
      'game': 'chess',
      'fromRow': fromRow,
      'fromCol': fromCol,
      'toRow': toRow,
      'toCol': toCol,
    });
  }

  void initGame(String gameMode, dynamic mines) {
    _send({
      'type': 'init_game',
      'roomId': roomId,
      'gameMode': gameMode,
      'mines': mines,
    });
  }

  void restartGame() {
    _send({'type': 'restart_game', 'roomId': roomId});
  }

  void sendUndoRequest() {
    _send({'type': 'undo_request', 'roomId': roomId});
  }

  void sendUndoResponse(bool agreed) {
    _send({'type': 'undo_response', 'roomId': roomId, 'agreed': agreed});
  }

  void sendSyncState(
    List<dynamic> boardData,
    int turnVal,
    List<dynamic> historyData,
    Map<String, dynamic>? lastMoveFrom,
    Map<String, dynamic>? lastMoveTo,
    Map<String, dynamic>? checkedKingPosition, {
    List<int>? turnHistory,
    List<int>? redChecksHistory,
    List<int>? blackChecksHistory,
    int? redConsecutiveChecks,
    int? blackConsecutiveChecks,
    List<String>? moveHistoryLog,
    List<String>? blindHiddenPositions,
    List<List<String>>? blindHiddenHistory,
    Map<String, dynamic>? blindTurnState,
    List<Map<String, dynamic>>? blindTurnStateHistory,
    bool? gameOver,
    String? gameOverResult,
  }) {
    _send({
      'type': 'sync_state',
      'roomId': roomId,
      'board': boardData,
      'turn': turnVal,
      'history': historyData,
      'lastMoveFrom': lastMoveFrom,
      'lastMoveTo': lastMoveTo,
      'checkedKingPosition': checkedKingPosition,
      'turnHistory': turnHistory,
      'redChecksHistory': redChecksHistory,
      'blackChecksHistory': blackChecksHistory,
      'redConsecutiveChecks': redConsecutiveChecks,
      'blackConsecutiveChecks': blackConsecutiveChecks,
      'moveHistoryLog': moveHistoryLog,
      'blindHiddenPositions': blindHiddenPositions,
      'blindHiddenHistory': blindHiddenHistory,
      'blindTurnState': blindTurnState,
      'blindTurnStateHistory': blindTurnStateHistory,
      'gameOver': gameOver,
      'gameOverResult': gameOverResult,
    });
  }

  void sendChat(String text) {
    _send({
      'type': 'chat',
      'roomId': roomId,
      'message': text,
      'sender': myPlayer,
    });
  }

  void sendResign({String? reason}) {
    _send({
      'type': 'resign',
      'roomId': roomId,
      if (reason != null) 'reason': reason,
    });
  }

  void sendDrawGuessAction(Map<String, dynamic> actionData) {
    _send({
      'type': 'make_move',
      'roomId': roomId,
      'game': 'draw_guess',
      ...actionData,
    });
  }

  void sendPointDuelAction(Map<String, dynamic> actionData) {
    _send({
      'type': 'make_move',
      'roomId': roomId,
      'game': 'point_duel',
      ...actionData,
    });
  }

  void _send(Map<String, dynamic> data) {
    if (_isDisposed) return;

    // ignore: avoid_print
    print('WebSocket Sending: ${jsonEncode(data)}');
    final channel = _channel;
    if (channel == null) {
      onError?.call('Not connected to server');
      return;
    }

    try {
      channel.sink.add(jsonEncode(data));
    } catch (e) {
      if (!_isDisposed) {
        onError?.call('Failed to send message: $e');
      }
    }
  }

  void dispose() {
    _isDisposed = true;
    _subscription?.cancel();
    _subscription = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pendingRoomId = null;
    _channel?.sink.close();
  }
}
