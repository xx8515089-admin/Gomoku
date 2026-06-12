import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/match_record.dart';
import '../network_service.dart';
import '../services/match_record_store.dart';
import '../widgets/custom_toast.dart';

class PointDuelPage extends StatefulWidget {
  final NetworkService? networkService;
  final String roomId;
  final int myPlayer;
  final bool isCreator;
  final Map<String, dynamic>? initialConfig;

  const PointDuelPage({
    super.key,
    this.networkService,
    this.roomId = 'LOCAL',
    this.myPlayer = 1,
    this.isCreator = true,
    this.initialConfig,
  });

  @override
  State<PointDuelPage> createState() => _PointDuelPageState();
}

class _PointDuelPageState extends State<PointDuelPage> {
  static const _boardSize = 9;
  static const _targetScore = 15;
  static const _maxMoves = 50;
  static const _minItems = 8;

  static const _pageBg = Color(0xFF101218);
  static const _surface = Color(0xFF181B24);
  static const _surfaceHigh = Color(0xFF202431);
  static const _textPrimary = Color(0xFFF4F7FB);
  static const _textMuted = Color(0xFFA6B0C2);
  static const _cyan = Color(0xFF22D3EE);
  static const _violet = Color(0xFFA78BFA);
  static const _green = Color(0xFF34D399);
  static const _amber = Color(0xFFFBBF24);
  static const _rose = Color(0xFFFB7185);

  final _random = math.Random();

  late List<List<_DuelTile>> _board;
  late _GridPos _player1;
  late _GridPos _player2;
  late DateTime _startedAt;

  int _player1Score = 0;
  int _player2Score = 0;
  int _turn = 1;
  int _moves = 0;
  int? _winner;
  bool _gameOver = false;
  bool _opponentJoined = false;
  bool _recordSaved = false;
  String _eventText = '';

  bool get _isOnline => widget.networkService != null;

  bool get _canAct {
    if (_gameOver || !_opponentJoined) {
      return false;
    }
    if (!_isOnline) {
      return true;
    }
    return widget.myPlayer == _turn;
  }

  @override
  void initState() {
    super.initState();
    _resetFields();
    _setupNetworkListeners();

    final initialConfig = widget.initialConfig;
    if (initialConfig != null) {
      _applyState(initialConfig, eventText: '对局已同步');
    } else {
      _eventText = _isOnline && widget.isCreator ? '等待好友加入' : '准备开局';
      _opponentJoined = !_isOnline;
    }
  }

  void _setupNetworkListeners() {
    final service = widget.networkService;
    if (service == null) {
      return;
    }

    service.onOpponentJoined = () {
      if (!mounted) {
        return;
      }
      setState(() {
        _opponentJoined = true;
        _eventText = '好友已加入，P1 先手';
      });
      if (widget.isCreator) {
        service.initGame('point_duel', _toJson());
      }
      CustomToast.showSuccess(context, '好友已加入，抢点开始！');
    };

    service.onInitGame = (gameMode, config) {
      if (!mounted || gameMode != 'point_duel' || config is! Map) {
        return;
      }
      setState(() {
        _applyState(Map<String, dynamic>.from(config), eventText: '新局已开始');
      });
    };

    service.onPointDuelReceived = (data) {
      if (!mounted) {
        return;
      }
      final action = data['action'] as String?;
      if (action != 'state' || data['state'] is! Map) {
        return;
      }
      setState(() {
        _applyState(
          Map<String, dynamic>.from(data['state'] as Map),
          eventText: _eventTextForIncoming(data['reason'] as String?),
        );
      });
    };

    service.onOpponentDisconnected = () {
      if (!mounted) {
        return;
      }
      setState(() => _eventText = '好友连接断开，等待重连');
      CustomToast.showWarning(context, '好友连接断开，等待重连...');
    };

    service.onOpponentLeft = () {
      if (!mounted) {
        return;
      }
      setState(() {
        _opponentJoined = false;
        _eventText = '好友已离开房间';
      });
      CustomToast.showWarning(context, '好友已离开房间');
    };

    service.onRoomDisbanded = (message) {
      if (!mounted) {
        return;
      }
      CustomToast.showWarning(context, message);
      Navigator.of(context).maybePop();
    };

    service.onReconnected = (_) {
      if (!mounted) {
        return;
      }
      CustomToast.showSuccess(context, '连接已恢复');
    };

    service.onError = (message) {
      if (!mounted) {
        return;
      }
      setState(() => _eventText = message);
      CustomToast.showError(context, message);
    };
  }

  void _resetFields() {
    _board = List.generate(
      _boardSize,
      (_) => List.filled(_boardSize, _DuelTile.empty),
    );
    _player1 = const _GridPos(_boardSize - 1, 0);
    _player2 = const _GridPos(0, _boardSize - 1);
    _player1Score = 0;
    _player2Score = 0;
    _turn = 1;
    _moves = 0;
    _winner = null;
    _gameOver = false;
    _recordSaved = false;
    _startedAt = DateTime.now();
    _eventText = 'P1 先手';
    _ensureItemCount();
  }

  void _applyState(Map<String, dynamic> state, {required String eventText}) {
    _board = _readBoard(state['board']);
    _player1 =
        _GridPos.fromJson(state['player1']) ??
        const _GridPos(_boardSize - 1, 0);
    _player2 =
        _GridPos.fromJson(state['player2']) ??
        const _GridPos(0, _boardSize - 1);
    _player1Score = _readInt(state['player1Score']);
    _player2Score = _readInt(state['player2Score']);
    _turn = _readInt(state['turn'], fallback: 1).clamp(1, 2).toInt();
    _moves = _readInt(state['moves']);
    _gameOver = state['gameOver'] == true;
    _winner = state['winner'] is int ? state['winner'] as int : null;
    _opponentJoined = true;
    _eventText = eventText;
    if (_gameOver) {
      _eventText = _resultText();
      _recordMatch();
    }
  }

  List<List<_DuelTile>> _readBoard(Object? value) {
    final fallback = List.generate(
      _boardSize,
      (_) => List.filled(_boardSize, _DuelTile.empty),
    );
    if (value is! List) {
      return fallback;
    }

    for (var row = 0; row < _boardSize; row++) {
      final sourceRow = row < value.length ? value[row] : null;
      if (sourceRow is! List) {
        continue;
      }
      for (var col = 0; col < _boardSize; col++) {
        final sourceTile = col < sourceRow.length ? sourceRow[col] : null;
        fallback[row][col] = _DuelTileX.fromWire(sourceTile);
      }
    }
    return fallback;
  }

  int _readInt(Object? value, {int fallback = 0}) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return fallback;
  }

  String _eventTextForIncoming(String? reason) {
    return switch (reason) {
      'restart' => '新局已开始',
      'move' => _turn == widget.myPlayer ? '轮到你了' : '好友完成移动',
      _ => '对局已同步',
    };
  }

  Map<String, dynamic> _toJson() {
    return {
      'board': [
        for (final row in _board) [for (final tile in row) tile.wireValue],
      ],
      'player1': _player1.toJson(),
      'player2': _player2.toJson(),
      'player1Score': _player1Score,
      'player2Score': _player2Score,
      'turn': _turn,
      'moves': _moves,
      'gameOver': _gameOver,
      'winner': _winner,
    };
  }

  void _attemptMove(_DuelDirection direction) {
    if (!_canAct) {
      setState(() {
        _eventText = _gameOver
            ? _resultText()
            : (_opponentJoined ? '还没轮到你' : '等待好友加入');
      });
      return;
    }

    final current = _turn == 1 ? _player1 : _player2;
    final next = direction.next(current);
    final other = _turn == 1 ? _player2 : _player1;

    if (!next.isInBounds(_boardSize)) {
      setState(() => _eventText = '边界挡住了');
      return;
    }
    if (next == other) {
      setState(() => _eventText = '不能撞上对手');
      return;
    }

    setState(() {
      if (_turn == 1) {
        _player1 = next;
      } else {
        _player2 = next;
      }

      final tile = _board[next.row][next.col];
      final delta = tile.scoreDelta;
      if (tile != _DuelTile.empty) {
        _board[next.row][next.col] = _DuelTile.empty;
      }

      if (_turn == 1) {
        _player1Score = math.max(0, _player1Score + delta);
      } else {
        _player2Score = math.max(0, _player2Score + delta);
      }

      _moves++;
      _eventText = _eventTextForTile(tile, delta);
      _resolveGameEnd();
      if (!_gameOver) {
        _turn = _turn == 1 ? 2 : 1;
        _ensureItemCount();
      } else {
        _eventText = _resultText();
        _recordMatch();
      }
    });

    _broadcastState('move');
  }

  String _eventTextForTile(_DuelTile tile, int delta) {
    return switch (tile) {
      _DuelTile.empty => 'P$_turn 稳了一步',
      _DuelTile.normal => 'P$_turn 抢到能量 +$delta',
      _DuelTile.gold => 'P$_turn 抢到金点 +$delta',
      _DuelTile.trap => 'P$_turn 踩中陷阱 $delta',
    };
  }

  void _resolveGameEnd() {
    if (_player1Score >= _targetScore || _player2Score >= _targetScore) {
      _gameOver = true;
      _winner = _player1Score == _player2Score
          ? null
          : (_player1Score > _player2Score ? 1 : 2);
      return;
    }
    if (_moves >= _maxMoves) {
      _gameOver = true;
      _winner = _player1Score == _player2Score
          ? null
          : (_player1Score > _player2Score ? 1 : 2);
    }
  }

  void _ensureItemCount() {
    var count = 0;
    for (final row in _board) {
      for (final tile in row) {
        if (tile != _DuelTile.empty) {
          count++;
        }
      }
    }

    while (count < _minItems) {
      if (_spawnItem()) {
        count++;
      } else {
        break;
      }
    }
  }

  bool _spawnItem() {
    final candidates = <_GridPos>[];
    for (var row = 0; row < _boardSize; row++) {
      for (var col = 0; col < _boardSize; col++) {
        final pos = _GridPos(row, col);
        if (_board[row][col] == _DuelTile.empty &&
            pos != _player1 &&
            pos != _player2) {
          candidates.add(pos);
        }
      }
    }

    if (candidates.isEmpty) {
      return false;
    }

    final pos = candidates[_random.nextInt(candidates.length)];
    final roll = _random.nextInt(100);
    _board[pos.row][pos.col] = roll < 62
        ? _DuelTile.normal
        : roll < 84
        ? _DuelTile.gold
        : _DuelTile.trap;
    return true;
  }

  void _broadcastState(String reason) {
    widget.networkService?.sendPointDuelAction({
      'action': 'state',
      'reason': reason,
      'state': _toJson(),
    });
  }

  void _restartGame() {
    if (_isOnline && !widget.isCreator) {
      setState(() => _eventText = '房主可以开启新局');
      return;
    }

    setState(() {
      final keepOpponent = _opponentJoined;
      _resetFields();
      _opponentJoined = !_isOnline || keepOpponent;
      _eventText = _opponentJoined ? '新局开始，P1 先手' : '等待好友加入';
    });

    if (_isOnline && _opponentJoined) {
      widget.networkService?.initGame('point_duel', _toJson());
      _broadcastState('restart');
    }
  }

  void _recordMatch() {
    if (_recordSaved) {
      return;
    }
    _recordSaved = true;

    final result = _winner == null
        ? MatchResult.draw
        : (_winner == widget.myPlayer ? MatchResult.win : MatchResult.loss);
    final duration = DateTime.now().difference(_startedAt).inSeconds;

    unawaited(
      MatchRecordStore.instance
          .addRecord(
            gameType: 'point_duel',
            gameTitle: '抢点大作战',
            mode: _isOnline ? '在线联机' : '本地练习',
            result: result,
            durationSeconds: duration,
            moves: _moves,
            detail: '比分 $_player1Score:$_player2Score · $_moves 回合',
          )
          .catchError((_) {}),
    );
  }

  String _resultText() {
    if (!_gameOver) {
      return _turn == widget.myPlayer || !_isOnline
          ? '轮到 P$_turn'
          : '等待 P$_turn';
    }
    if (_winner == null) {
      return '平局，比分 $_player1Score:$_player2Score';
    }
    return 'P$_winner 获胜，比分 $_player1Score:$_player2Score';
  }

  String _statusText() {
    if (!_opponentJoined) {
      return '等待好友加入';
    }
    if (_gameOver) {
      return _resultText();
    }
    if (!_isOnline) {
      return '本地练习 · P$_turn 行动';
    }
    return widget.myPlayer == _turn ? '轮到你行动' : '等待好友行动';
  }

  @override
  void dispose() {
    widget.networkService?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      body: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _DuelBackdrop())),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = math.max(0.0, constraints.maxWidth - 32);
                final contentWidth = math.min(availableWidth, 1080.0);
                final isWide = contentWidth >= 840;

                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: contentWidth),
                    child: CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                          sliver: SliverToBoxAdapter(child: _buildTopBar()),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          sliver: SliverToBoxAdapter(
                            child: isWide
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(flex: 6, child: _buildBoard()),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        flex: 4,
                                        child: _buildSidePanel(),
                                      ),
                                    ],
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildBoard(),
                                      const SizedBox(height: 14),
                                      _buildSidePanel(),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return SizedBox(
      height: 50,
      child: Row(
        children: [
          Tooltip(
            message: '返回',
            child: SizedBox(
              width: 42,
              height: 42,
              child: Material(
                color: Colors.white.withValues(alpha: 0.055),
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: () => Navigator.of(context).maybePop(),
                  borderRadius: BorderRadius.circular(8),
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    color: _cyan,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              '抢点大作战',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
            ),
          ),
          _HudChip(
            icon: Icons.confirmation_number_rounded,
            label: widget.roomId,
            color: _amber,
          ),
        ],
      ),
    );
  }

  Widget _buildBoard() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _cyan.withValues(alpha: 0.28)),
        boxShadow: [
          BoxShadow(
            color: _cyan.withValues(alpha: 0.14),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 22,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: AspectRatio(
          aspectRatio: 1,
          child: _DuelBoard(
            board: _board,
            player1: _player1,
            player2: _player2,
          ),
        ),
      ),
    );
  }

  Widget _buildSidePanel() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _violet.withValues(alpha: 0.24)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ScoreBoard(
              player1Score: _player1Score,
              player2Score: _player2Score,
              myPlayer: widget.myPlayer,
              activePlayer: _turn,
            ),
            const SizedBox(height: 14),
            _StatusPanel(
              title: _statusText(),
              detail: _eventText,
              color: _gameOver
                  ? (_winner == null ? _amber : _green)
                  : (_canAct ? _green : _cyan),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                const _HudChip(
                  icon: Icons.flag_rounded,
                  label: '目标 15',
                  color: _green,
                ),
                _HudChip(
                  icon: Icons.timeline_rounded,
                  label: '$_moves / $_maxMoves 回合',
                  color: _cyan,
                ),
                _HudChip(
                  icon: Icons.person_pin_circle_rounded,
                  label: _isOnline ? '你是 P${widget.myPlayer}' : '本地练习',
                  color: _violet,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ControlPad(enabled: _canAct, onMove: _attemptMove),
            const SizedBox(height: 16),
            const _LegendRow(),
            const SizedBox(height: 16),
            _RestartButton(
              enabled: !_isOnline || widget.isCreator,
              isGameOver: _gameOver,
              onPressed: _restartGame,
            ),
          ],
        ),
      ),
    );
  }
}

class _DuelBoard extends StatelessWidget {
  final List<List<_DuelTile>> board;
  final _GridPos player1;
  final _GridPos player2;

  const _DuelBoard({
    required this.board,
    required this.player1,
    required this.player2,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _PointDuelPageState._surfaceHigh.withValues(alpha: 0.96),
        ),
        child: GridView.builder(
          key: const Key('point-duel-board'),
          padding: const EdgeInsets.all(6),
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: _PointDuelPageState._boardSize,
            mainAxisSpacing: 3,
            crossAxisSpacing: 3,
          ),
          itemCount:
              _PointDuelPageState._boardSize * _PointDuelPageState._boardSize,
          itemBuilder: (context, index) {
            final row = index ~/ _PointDuelPageState._boardSize;
            final col = index % _PointDuelPageState._boardSize;
            final pos = _GridPos(row, col);
            final player = pos == player1
                ? 1
                : pos == player2
                ? 2
                : null;

            return _BoardCell(
              key: Key('point-duel-cell-$row-$col'),
              tile: board[row][col],
              player: player,
            );
          },
        ),
      ),
    );
  }
}

class _BoardCell extends StatelessWidget {
  final _DuelTile tile;
  final int? player;

  const _BoardCell({super.key, required this.tile, required this.player});

  @override
  Widget build(BuildContext context) {
    final hasPlayer = player != null;
    final accent = hasPlayer
        ? (player == 1
              ? _PointDuelPageState._cyan
              : _PointDuelPageState._violet)
        : tile.color;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: hasPlayer
            ? accent.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.038),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: hasPlayer
              ? accent.withValues(alpha: 0.76)
              : Colors.white.withValues(alpha: 0.070),
        ),
      ),
      child: Center(
        child: hasPlayer
            ? _PlayerMarker(player: player!, color: accent)
            : _TileMarker(tile: tile),
      ),
    );
  }
}

class _PlayerMarker extends StatelessWidget {
  final int player;
  final Color color;

  const _PlayerMarker({required this.player, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 42, maxHeight: 42),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.42), blurRadius: 12),
        ],
      ),
      alignment: Alignment.center,
      child: FittedBox(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            'P$player',
            style: const TextStyle(
              color: _PointDuelPageState._pageBg,
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 0,
            ),
          ),
        ),
      ),
    );
  }
}

class _TileMarker extends StatelessWidget {
  final _DuelTile tile;

  const _TileMarker({required this.tile});

  @override
  Widget build(BuildContext context) {
    if (tile == _DuelTile.empty) {
      return SizedBox(
        width: 4,
        height: 4,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            shape: BoxShape.circle,
          ),
        ),
      );
    }

    return Icon(tile.icon, color: tile.color, size: 18);
  }
}

class _ScoreBoard extends StatelessWidget {
  final int player1Score;
  final int player2Score;
  final int myPlayer;
  final int activePlayer;

  const _ScoreBoard({
    required this.player1Score,
    required this.player2Score,
    required this.myPlayer,
    required this.activePlayer,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ScoreTile(
            label: myPlayer == 1 ? '我方 P1' : 'P1',
            score: player1Score,
            color: _PointDuelPageState._cyan,
            active: activePlayer == 1,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ScoreTile(
            label: myPlayer == 2 ? '我方 P2' : 'P2',
            score: player2Score,
            color: _PointDuelPageState._violet,
            active: activePlayer == 2,
          ),
        ),
      ],
    );
  }
}

class _ScoreTile extends StatelessWidget {
  final String label;
  final int score;
  final Color color;
  final bool active;

  const _ScoreTile({
    required this.label,
    required this.score,
    required this.color,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: active ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: active ? 0.58 : 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$score',
            style: const TextStyle(
              color: _PointDuelPageState._textPrimary,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  final String title;
  final String detail;
  final Color color;

  const _StatusPanel({
    required this.title,
    required this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.bolt_rounded, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _PointDuelPageState._textMuted,
                      fontSize: 12,
                      height: 1.25,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ControlPad extends StatelessWidget {
  final bool enabled;
  final ValueChanged<_DuelDirection> onMove;

  const _ControlPad({required this.enabled, required this.onMove});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _MoveButton(
          key: const Key('point-duel-up'),
          icon: Icons.keyboard_arrow_up_rounded,
          label: '向上',
          enabled: enabled,
          onTap: () => onMove(_DuelDirection.up),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _MoveButton(
              key: const Key('point-duel-left'),
              icon: Icons.keyboard_arrow_left_rounded,
              label: '向左',
              enabled: enabled,
              onTap: () => onMove(_DuelDirection.left),
            ),
            const SizedBox(width: 8),
            _MoveButton(
              key: const Key('point-duel-stay'),
              icon: Icons.radio_button_checked_rounded,
              label: '原地',
              enabled: enabled,
              onTap: () => onMove(_DuelDirection.stay),
            ),
            const SizedBox(width: 8),
            _MoveButton(
              key: const Key('point-duel-right'),
              icon: Icons.keyboard_arrow_right_rounded,
              label: '向右',
              enabled: enabled,
              onTap: () => onMove(_DuelDirection.right),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _MoveButton(
          key: const Key('point-duel-down'),
          icon: Icons.keyboard_arrow_down_rounded,
          label: '向下',
          enabled: enabled,
          onTap: () => onMove(_DuelDirection.down),
        ),
      ],
    );
  }
}

class _MoveButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _MoveButton({
    super.key,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        enabled: enabled,
        child: SizedBox(
          width: 58,
          height: 50,
          child: Material(
            color: enabled
                ? _PointDuelPageState._cyan.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.055),
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: enabled ? onTap : null,
              borderRadius: BorderRadius.circular(8),
              child: Icon(
                icon,
                color: enabled
                    ? _PointDuelPageState._cyan
                    : _PointDuelPageState._textMuted,
                size: 28,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: const [
        _HudChip(
          icon: Icons.diamond_rounded,
          label: '+1',
          color: _PointDuelPageState._green,
        ),
        _HudChip(
          icon: Icons.star_rounded,
          label: '+3',
          color: _PointDuelPageState._amber,
        ),
        _HudChip(
          icon: Icons.warning_rounded,
          label: '-1',
          color: _PointDuelPageState._rose,
        ),
      ],
    );
  }
}

class _HudChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _HudChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _RestartButton extends StatelessWidget {
  final bool enabled;
  final bool isGameOver;
  final VoidCallback onPressed;

  const _RestartButton({
    required this.enabled,
    required this.isGameOver,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: FilledButton.icon(
        key: const Key('point-duel-restart'),
        onPressed: enabled ? onPressed : null,
        icon: const Icon(Icons.refresh_rounded, size: 19),
        label: Text(isGameOver ? '再来一局' : '重置棋盘'),
        style: FilledButton.styleFrom(
          backgroundColor: _PointDuelPageState._amber,
          foregroundColor: _PointDuelPageState._pageBg,
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
          disabledForegroundColor: _PointDuelPageState._textMuted,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            letterSpacing: 0,
          ),
        ),
      ),
    );
  }
}

class _DuelBackdrop extends CustomPainter {
  const _DuelBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF101218), Color(0xFF151725), Color(0xFF0E2022)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bg);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.038)
      ..strokeWidth = 1;
    const gap = 34.0;
    for (double x = -size.height; x < size.width; x += gap) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height * 0.42, size.height),
        gridPaint,
      );
    }
    for (double y = 24; y < size.height; y += 92) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y + 22),
        Paint()
          ..color = _PointDuelPageState._cyan.withValues(alpha: 0.038)
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DuelBackdrop oldDelegate) => false;
}

class _GridPos {
  final int row;
  final int col;

  const _GridPos(this.row, this.col);

  factory _GridPos.fromDirection(_GridPos pos, int rowDelta, int colDelta) {
    return _GridPos(pos.row + rowDelta, pos.col + colDelta);
  }

  static _GridPos? fromJson(Object? value) {
    if (value is! Map) {
      return null;
    }
    final row = value['row'];
    final col = value['col'];
    if (row is! num || col is! num) {
      return null;
    }
    return _GridPos(row.toInt(), col.toInt());
  }

  Map<String, dynamic> toJson() => {'row': row, 'col': col};

  bool isInBounds(int size) {
    return row >= 0 && row < size && col >= 0 && col < size;
  }

  @override
  bool operator ==(Object other) {
    return other is _GridPos && row == other.row && col == other.col;
  }

  @override
  int get hashCode => Object.hash(row, col);
}

enum _DuelDirection {
  up,
  down,
  left,
  right,
  stay;

  _GridPos next(_GridPos pos) {
    return switch (this) {
      _DuelDirection.up => _GridPos.fromDirection(pos, -1, 0),
      _DuelDirection.down => _GridPos.fromDirection(pos, 1, 0),
      _DuelDirection.left => _GridPos.fromDirection(pos, 0, -1),
      _DuelDirection.right => _GridPos.fromDirection(pos, 0, 1),
      _DuelDirection.stay => pos,
    };
  }
}

enum _DuelTile { empty, normal, gold, trap }

extension _DuelTileX on _DuelTile {
  static _DuelTile fromWire(Object? value) {
    final index = value is num ? value.toInt() : 0;
    if (index < 0 || index >= _DuelTile.values.length) {
      return _DuelTile.empty;
    }
    return _DuelTile.values[index];
  }

  int get wireValue => index;

  int get scoreDelta {
    return switch (this) {
      _DuelTile.empty => 0,
      _DuelTile.normal => 1,
      _DuelTile.gold => 3,
      _DuelTile.trap => -1,
    };
  }

  IconData get icon {
    return switch (this) {
      _DuelTile.empty => Icons.circle,
      _DuelTile.normal => Icons.diamond_rounded,
      _DuelTile.gold => Icons.star_rounded,
      _DuelTile.trap => Icons.warning_rounded,
    };
  }

  Color get color {
    return switch (this) {
      _DuelTile.empty => Colors.transparent,
      _DuelTile.normal => _PointDuelPageState._green,
      _DuelTile.gold => _PointDuelPageState._amber,
      _DuelTile.trap => _PointDuelPageState._rose,
    };
  }
}
