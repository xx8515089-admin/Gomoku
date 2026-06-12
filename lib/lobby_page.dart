import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'main.dart';
import 'network_service.dart';
import 'pages/chess_page.dart';
import 'pages/draw_guess_page.dart';
import 'pages/point_duel_page.dart';
import 'widgets/custom_toast.dart';

class LobbyPage extends StatefulWidget {
  final String gameMode;

  const LobbyPage({super.key, this.gameMode = 'gomoku'});

  @override
  State<LobbyPage> createState() => _LobbyPageState();
}

class _LobbyPageState extends State<LobbyPage> {
  final NetworkService _networkService = NetworkService();
  final TextEditingController _ipController = TextEditingController(
    text: 'wss://gomoku-server-c4yv.onrender.com/',
  );
  final TextEditingController _roomController = TextEditingController();

  bool _isConnecting = false;
  bool _networkTransferredToGame = false;
  String? _lastJoinAttemptKey;
  DateTime? _lastJoinErrorAt;
  String _statusMessage = '';
  _LobbyTone _statusTone = _LobbyTone.idle;

  static const _pageBg = Color(0xFF101218);
  static const _surface = Color(0xFF181B24);
  static const _surfaceHigh = Color(0xFF202431);
  static const _textPrimary = Color(0xFFF4F7FB);
  static const _textMuted = Color(0xFFA6B0C2);
  static const _danger = Color(0xFFFB7185);

  @override
  void initState() {
    super.initState();
    _setupNetworkListeners();
  }

  _ModeInfo get _modeInfo {
    return switch (widget.gameMode) {
      'blind_chess' => const _ModeInfo(
        title: '盲翻暗战联机',
        subtitle: '暗棋翻子 · 2 人房间',
        icon: Icons.visibility_off_rounded,
        accent: Color(0xFFD6A15D),
        secondaryAccent: Color(0xFF8B5E3C),
        badge: 'BLIND',
        maxPlayers: '2P',
      ),
      'chess' => const _ModeInfo(
        title: '中国象棋联机',
        subtitle: '楚河汉界 · 2 人房间',
        icon: Icons.sports_esports_rounded,
        accent: Color(0xFFFBBF24),
        secondaryAccent: Color(0xFFFB7185),
        badge: 'CHESS',
        maxPlayers: '2P',
      ),
      'draw_guess' => const _ModeInfo(
        title: '你画我猜联机',
        subtitle: '派对画布 · 2-4 人房间',
        icon: Icons.palette_rounded,
        accent: Color(0xFFA78BFA),
        secondaryAccent: Color(0xFFF472B6),
        badge: 'PARTY',
        maxPlayers: '4P',
      ),
      'point_duel' => const _ModeInfo(
        title: '抢点大作战联机',
        subtitle: '能量争夺 · 2 人房间',
        icon: Icons.bolt_rounded,
        accent: Color(0xFF34D399),
        secondaryAccent: Color(0xFFFBBF24),
        badge: 'DUEL',
        maxPlayers: '2P',
      ),
      _ => const _ModeInfo(
        title: '五子棋联机',
        subtitle: '黑白对弈 · 2 人房间',
        icon: Icons.grid_on_rounded,
        accent: Color(0xFF22D3EE),
        secondaryAccent: Color(0xFF2DD4BF),
        badge: 'GOMOKU',
        maxPlayers: '2P',
      ),
    };
  }

  void _setupNetworkListeners() {
    _networkService.onRoomCreated = (roomId, player) {
      if (!mounted) return;
      _lastJoinAttemptKey = null;
      _lastJoinErrorAt = null;
      _setStatus('房间创建成功：$roomId', _LobbyTone.success);
      _navigateToGame(roomId, player, true);
    };

    _networkService.onJoined = (player) {
      if (!mounted) return;
      _lastJoinAttemptKey = null;
      _lastJoinErrorAt = null;
      _setStatus('已加入房间，正在同步对局...', _LobbyTone.success);

      if (widget.gameMode == 'draw_guess') {
        _navigateToGameWithMode(
          _networkService.roomId ?? _roomController.text.trim(),
          player,
          false,
          widget.gameMode,
          null,
        );
      }
    };

    _networkService.onInitGame = (gameMode, config) {
      if (!mounted ||
          _networkService.myPlayer == null ||
          _networkService.myPlayer == 1) {
        return;
      }

      try {
        _navigateToGameWithMode(
          _networkService.roomId ?? _roomController.text.trim(),
          _networkService.myPlayer!,
          false,
          gameMode,
          config,
        );
      } catch (error) {
        if (!mounted) return;
        _setStatus('跳转异常：$error', _LobbyTone.error);
      }
    };

    _networkService.onError = (message) {
      if (!mounted) return;
      if (message.trim() == 'Room not found.') {
        _lastJoinErrorAt = DateTime.now();
      }
      final friendlyMessage = _friendlyErrorMessage(message);
      _setStatus(friendlyMessage, _LobbyTone.error);
      CustomToast.showError(context, friendlyMessage);
    };
  }

  void _setStatus(String message, _LobbyTone tone) {
    setState(() {
      _isConnecting = tone == _LobbyTone.loading;
      _statusMessage = message;
      _statusTone = tone;
    });
  }

  void _navigateToGame(String roomId, int myPlayer, bool isCreator) {
    _navigateToGameWithMode(roomId, myPlayer, isCreator, widget.gameMode, null);
  }

  void _navigateToGameWithMode(
    String roomId,
    int myPlayer,
    bool isCreator,
    String gameMode,
    dynamic config,
  ) {
    _networkTransferredToGame = true;

    if (gameMode == 'chess' || gameMode == 'blind_chess') {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => ChessPage(
            networkService: _networkService,
            roomId: roomId,
            myPlayer: myPlayer,
            isCreator: isCreator,
            onlineGameMode: gameMode,
            initialConfig: config != null
                ? Map<String, dynamic>.from(config as Map)
                : null,
          ),
        ),
      );
    } else if (gameMode == 'draw_guess') {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => DrawGuessPage(
            networkService: _networkService,
            roomId: roomId,
            myPlayer: myPlayer,
            isCreator: isCreator,
            initialConfig: config != null
                ? Map<String, dynamic>.from(config as Map)
                : null,
          ),
        ),
      );
    } else if (gameMode == 'point_duel') {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => PointDuelPage(
            networkService: _networkService,
            roomId: roomId,
            myPlayer: myPlayer,
            isCreator: isCreator,
            initialConfig: config != null
                ? Map<String, dynamic>.from(config as Map)
                : null,
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => GamePage(
            networkService: _networkService,
            roomId: roomId,
            myPlayer: myPlayer,
            isCreator: isCreator,
          ),
        ),
      );
    }
  }

  Future<void> _connectAndCreate() async {
    if (_isConnecting) return;

    final serverUrl = _normalizedServerUrl();
    if (serverUrl == null) return;

    _setStatus('正在连接服务器...', _LobbyTone.loading);
    try {
      await _networkService.connect(serverUrl);
      if (!mounted || !_isConnecting) return;
      _setStatus('正在创建房间...', _LobbyTone.loading);
      _networkService.createRoom(widget.gameMode);
    } catch (_) {
      // NetworkService.onError already updates the visible status.
    }
  }

  Future<void> _connectAndJoin() async {
    if (_isConnecting) return;

    final serverUrl = _normalizedServerUrl();
    if (serverUrl == null) return;

    final roomId = _roomController.text.trim();
    if (roomId.isEmpty) {
      _setStatus('请输入房间号', _LobbyTone.error);
      return;
    }

    _roomController.value = TextEditingValue(
      text: roomId,
      selection: TextSelection.collapsed(offset: roomId.length),
    );

    final attemptKey = '$serverUrl|${widget.gameMode}|$roomId';
    final lastErrorAt = _lastJoinErrorAt;
    if (_lastJoinAttemptKey == attemptKey &&
        lastErrorAt != null &&
        DateTime.now().difference(lastErrorAt) <
            const Duration(milliseconds: 1200)) {
      _setStatus('房间仍不存在，请先确认房主页面上的房间号和服务器地址。', _LobbyTone.error);
      return;
    }
    _lastJoinAttemptKey = attemptKey;

    _setStatus('正在连接服务器...', _LobbyTone.loading);
    try {
      await _networkService.connect(serverUrl);
      if (!mounted || !_isConnecting) return;
      _setStatus('正在加入房间 $roomId...', _LobbyTone.loading);
      _networkService.joinRoom(roomId, widget.gameMode);
    } catch (_) {
      // NetworkService.onError already updates the visible status.
    }
  }

  String? _normalizedServerUrl() {
    final serverUrl = _ipController.text.trim();
    final uri = Uri.tryParse(serverUrl);
    final isValid =
        uri != null &&
        (uri.scheme == 'ws' || uri.scheme == 'wss') &&
        uri.host.isNotEmpty;

    if (!isValid) {
      _setStatus('请输入有效的 WebSocket 地址', _LobbyTone.error);
      return null;
    }

    _ipController.value = TextEditingValue(
      text: serverUrl,
      selection: TextSelection.collapsed(offset: serverUrl.length),
    );
    return serverUrl;
  }

  String _friendlyErrorMessage(String message) {
    final normalized = message.trim();
    if (normalized == 'Room not found.') {
      return '房间不存在。请确认房主仍在房间内、房间号未过期，并且双方服务器地址一致。';
    }
    return switch (normalized) {
      'Game type does not match this room.' => '房间类型不匹配，请从对应游戏入口加入',
      'Room is full or waiting for reconnect.' => '房间已满，或正在等待玩家重连',
      'Missing roomId.' => '缺少房间号',
      'This connection is already in a room.' => '当前连接已经在房间内',
      'Room no longer exists.' => '房间已不存在',
      'Unsupported game type.' => '暂不支持该游戏类型，请从正确的游戏入口进入',
      _ when normalized.startsWith('Could not connect') => '无法连接服务器，请检查地址',
      _ when normalized.startsWith('Connection error') => '连接异常，请稍后重试',
      _ when normalized.startsWith('Disconnected') => '服务器连接已断开',
      _ when normalized.startsWith('Not connected') => '尚未连接服务器',
      _ => normalized.isEmpty ? '未知网络错误' : normalized,
    };
  }

  @override
  void dispose() {
    _ipController.dispose();
    _roomController.dispose();
    if (!_networkTransferredToGame) {
      _networkService.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = _modeInfo;

    return Scaffold(
      backgroundColor: _pageBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _LobbyBackdropPainter(
                accent: mode.accent,
                secondaryAccent: mode.secondaryAccent,
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = math.max(0.0, constraints.maxWidth - 32);
                final contentWidth = math.min(availableWidth, 1080.0);
                final isWide = contentWidth >= 820;

                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: contentWidth),
                    child: CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          sliver: SliverToBoxAdapter(
                            child: _TopBar(mode: mode),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                          sliver: SliverToBoxAdapter(
                            child: isWide
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 5,
                                        child: _ModePanel(mode: mode),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        flex: 6,
                                        child: _RoomPanel(
                                          mode: mode,
                                          ipController: _ipController,
                                          roomController: _roomController,
                                          isConnecting: _isConnecting,
                                          statusMessage: _statusMessage,
                                          statusTone: _statusTone,
                                          onCreate: _connectAndCreate,
                                          onJoin: _connectAndJoin,
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _ModePanel(mode: mode),
                                      const SizedBox(height: 14),
                                      _RoomPanel(
                                        mode: mode,
                                        ipController: _ipController,
                                        roomController: _roomController,
                                        isConnecting: _isConnecting,
                                        statusMessage: _statusMessage,
                                        statusTone: _statusTone,
                                        onCreate: _connectAndCreate,
                                        onJoin: _connectAndJoin,
                                      ),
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
}

class _TopBar extends StatelessWidget {
  final _ModeInfo mode;

  const _TopBar({required this.mode});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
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
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: mode.accent,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              '在线房间',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _LobbyPageState._textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
            ),
          ),
          _StatusChip(
            icon: Icons.hub_rounded,
            label: mode.badge,
            color: mode.accent,
          ),
        ],
      ),
    );
  }
}

class _ModePanel extends StatelessWidget {
  final _ModeInfo mode;

  const _ModePanel({required this.mode});

  @override
  Widget build(BuildContext context) {
    return _Panel(
      accent: mode.accent,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _ModeSignalPainter(
                accent: mode.accent,
                secondaryAccent: mode.secondaryAccent,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: mode.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: mode.accent.withValues(alpha: 0.42),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: mode.accent.withValues(alpha: 0.22),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: Icon(mode.icon, color: mode.accent, size: 32),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mode.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _LobbyPageState._textPrimary,
                              fontSize: 25,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            mode.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _LobbyPageState._textMuted,
                              fontSize: 13,
                              height: 1.35,
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatusChip(
                      icon: Icons.person_rounded,
                      label: '创建者 P1',
                      color: mode.accent,
                    ),
                    _StatusChip(
                      icon: Icons.group_add_rounded,
                      label: '加入者 P2+',
                      color: mode.secondaryAccent,
                    ),
                    _StatusChip(
                      icon: Icons.confirmation_number_rounded,
                      label: mode.maxPlayers,
                      color: const Color(0xFF34D399),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  constraints: const BoxConstraints(minHeight: 74),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _LobbyPageState._surfaceHigh.withValues(alpha: 0.64),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.key_rounded,
                        color: mode.secondaryAccent,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          '创建后获得 4 位房间号；好友从同一游戏入口输入房间号加入。',
                          style: TextStyle(
                            color: _LobbyPageState._textMuted,
                            fontSize: 12,
                            height: 1.45,
                            letterSpacing: 0,
                          ),
                        ),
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
}

class _RoomPanel extends StatelessWidget {
  final _ModeInfo mode;
  final TextEditingController ipController;
  final TextEditingController roomController;
  final bool isConnecting;
  final String statusMessage;
  final _LobbyTone statusTone;
  final VoidCallback onCreate;
  final VoidCallback onJoin;

  const _RoomPanel({
    required this.mode,
    required this.ipController,
    required this.roomController,
    required this.isConnecting,
    required this.statusMessage,
    required this.statusTone,
    required this.onCreate,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      accent: mode.accent,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.router_rounded, color: mode.accent, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '房间连接',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _LobbyPageState._textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ArcadeTextField(
              controller: ipController,
              label: '服务器地址',
              icon: Icons.dns_rounded,
              accent: mode.accent,
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 14),
            _RoomActionButton(
              icon: Icons.add_circle_rounded,
              label: '创建房间',
              color: mode.accent,
              isPrimary: true,
              isBusy: isConnecting,
              onTap: isConnecting ? null : onCreate,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Divider(color: Colors.white.withValues(alpha: 0.10)),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    '或',
                    style: TextStyle(
                      color: _LobbyPageState._textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0,
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(color: Colors.white.withValues(alpha: 0.10)),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _ArcadeTextField(
              controller: roomController,
              label: '房间号',
              icon: Icons.confirmation_number_rounded,
              accent: mode.secondaryAccent,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 14),
            _RoomActionButton(
              icon: Icons.login_rounded,
              label: '加入房间',
              color: mode.secondaryAccent,
              isPrimary: false,
              isBusy: isConnecting,
              onTap: isConnecting ? null : onJoin,
            ),
            const SizedBox(height: 16),
            _StatusBanner(mode: mode, message: statusMessage, tone: statusTone),
          ],
        ),
      ),
    );
  }
}

class _ArcadeTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final Color accent;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  const _ArcadeTextField({
    required this.controller,
    required this.label,
    required this.icon,
    required this.accent,
    required this.keyboardType,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      cursorColor: accent,
      style: const TextStyle(
        color: _LobbyPageState._textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: _LobbyPageState._textMuted,
          fontWeight: FontWeight.w700,
          letterSpacing: 0,
        ),
        prefixIcon: Icon(icon, color: accent, size: 20),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.045),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: accent.withValues(alpha: 0.78)),
        ),
      ),
    );
  }
}

class _RoomActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isPrimary;
  final bool isBusy;
  final VoidCallback? onTap;

  const _RoomActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.isPrimary,
    required this.isBusy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final background = isPrimary ? color : Colors.white.withValues(alpha: 0.04);
    final foreground = isPrimary ? _LobbyPageState._pageBg : color;
    final disabledColor = Colors.white.withValues(alpha: 0.08);

    return SizedBox(
      height: 48,
      child: Material(
        color: onTap == null ? disabledColor : background,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: onTap == null
                    ? Colors.white.withValues(alpha: 0.08)
                    : color.withValues(alpha: isPrimary ? 0.14 : 0.38),
              ),
              boxShadow: onTap == null
                  ? null
                  : [
                      BoxShadow(
                        color: color.withValues(alpha: isPrimary ? 0.20 : 0.10),
                        blurRadius: 14,
                      ),
                    ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isBusy)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(foreground),
                    ),
                  )
                else
                  Icon(icon, color: foreground, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final _ModeInfo mode;
  final String message;
  final _LobbyTone tone;

  const _StatusBanner({
    required this.mode,
    required this.message,
    required this.tone,
  });

  Color get _color {
    return switch (tone) {
      _LobbyTone.error => _LobbyPageState._danger,
      _LobbyTone.success => const Color(0xFF34D399),
      _LobbyTone.loading => mode.accent,
      _LobbyTone.idle => _LobbyPageState._textMuted,
    };
  }

  IconData get _icon {
    return switch (tone) {
      _LobbyTone.error => Icons.error_rounded,
      _LobbyTone.success => Icons.check_circle_rounded,
      _LobbyTone.loading => Icons.sync_rounded,
      _LobbyTone.idle => Icons.wifi_tethering_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final displayMessage = message.isEmpty ? '准备连接' : message;
    final color = _color;

    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Icon(_icon, color: color, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              displayMessage,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 12,
                height: 1.25,
                fontWeight: FontWeight.w800,
                letterSpacing: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatusChip({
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
        border: Border.all(color: color.withValues(alpha: 0.32)),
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

class _Panel extends StatelessWidget {
  final Widget child;
  final Color accent;

  const _Panel({required this.child, required this.accent});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _LobbyPageState._surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.13),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.26),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(8), child: child),
    );
  }
}

class _LobbyBackdropPainter extends CustomPainter {
  final Color accent;
  final Color secondaryAccent;

  const _LobbyBackdropPainter({
    required this.accent,
    required this.secondaryAccent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF101218), Color(0xFF151522), Color(0xFF101C22)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.040)
      ..strokeWidth = 1;
    const spacing = 36.0;
    for (double x = -size.height; x < size.width; x += spacing) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height * 0.38, size.height),
        gridPaint,
      );
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 14), gridPaint);
    }

    final sweepPaint = Paint()
      ..color = accent.withValues(alpha: 0.042)
      ..strokeWidth = 2;
    for (double y = 24; y < size.height; y += 120) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 32), sweepPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LobbyBackdropPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.secondaryAccent != secondaryAccent;
  }
}

class _ModeSignalPainter extends CustomPainter {
  final Color accent;
  final Color secondaryAccent;

  const _ModeSignalPainter({
    required this.accent,
    required this.secondaryAccent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final accentPaint = Paint()
      ..color = accent.withValues(alpha: 0.075)
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(size.width * 0.56, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * 0.36, size.height)
      ..quadraticBezierTo(
        size.width * 0.72,
        size.height * 0.58,
        size.width * 0.56,
        0,
      )
      ..close();
    canvas.drawPath(path, accentPaint);

    final linePaint = Paint()
      ..color = secondaryAccent.withValues(alpha: 0.20)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 5; i++) {
      final inset = i * 18.0;
      canvas.drawLine(
        Offset(size.width - 24 - inset, 0),
        Offset(size.width - 78 - inset, size.height),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ModeSignalPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.secondaryAccent != secondaryAccent;
  }
}

class _ModeInfo {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color secondaryAccent;
  final String badge;
  final String maxPlayers;

  const _ModeInfo({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.secondaryAccent,
    required this.badge,
    required this.maxPlayers,
  });
}

enum _LobbyTone { idle, loading, success, error }
