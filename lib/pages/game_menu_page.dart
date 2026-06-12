import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../lobby_page.dart';
import 'ai_battle_page.dart';
import 'chess_page.dart';
import 'draw_guess_page.dart';
import 'minesweeper_page.dart';
import 'two_player_minesweeper_page.dart';

class GameMenuPage extends StatelessWidget {
  const GameMenuPage({super.key});

  static const _pageBg = Color(0xFF101218);
  static const _surface = Color(0xFF181B24);
  static const _surfaceHigh = Color(0xFF202431);
  static const _textPrimary = Color(0xFFF4F7FB);
  static const _textMuted = Color(0xFFA6B0C2);

  @override
  Widget build(BuildContext context) {
    final entries = _buildEntries(context);

    return Scaffold(
      backgroundColor: _pageBg,
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _ArcadeBackdropPainter()),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = math.max(0.0, constraints.maxWidth - 32);
                final contentWidth = math.min(availableWidth, 1120.0);
                final isWide = contentWidth >= 780;
                final cardWidth = isWide
                    ? (contentWidth - 16) / 2
                    : contentWidth;

                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: contentWidth),
                    child: CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                          sliver: SliverToBoxAdapter(
                            child: _LobbyHeader(isWide: isWide),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                          sliver: SliverToBoxAdapter(
                            child: Wrap(
                              spacing: 16,
                              runSpacing: 16,
                              children: [
                                for (final entry in entries)
                                  SizedBox(
                                    width: cardWidth,
                                    child: _GameEntryCard(entry: entry),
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

  List<_GameEntry> _buildEntries(BuildContext context) {
    return [
      _GameEntry(
        title: '\u4e94\u5b50\u68cb (Gomoku)',
        subtitle: '黑白棋子交锋，抢下连续五子就是胜利。',
        icon: Icons.grid_on_rounded,
        accent: const Color(0xFF22D3EE),
        secondaryAccent: const Color(0xFF2DD4BF),
        meta: '15 x 15',
        badge: '经典',
        actions: [
          _GameAction(
            label: '人机对战',
            icon: Icons.smart_toy_rounded,
            style: _ActionStyle.ghost,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const AIBattlePage()),
              );
            },
          ),
          _GameAction(
            label: '在线联机',
            icon: Icons.people_alt_rounded,
            style: _ActionStyle.primary,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const LobbyPage(gameMode: 'gomoku'),
                ),
              );
            },
          ),
        ],
      ),
      _GameEntry(
        title: '经典扫雷 (Minesweeper)',
        subtitle: '翻开安全格、标记地雷，单人练手或双人抢分。',
        icon: Icons.brightness_7_rounded,
        accent: const Color(0xFFF97316),
        secondaryAccent: const Color(0xFFEF4444),
        meta: '96 x 96',
        badge: '高压',
        actions: [
          _GameAction(
            label: '单人经典',
            icon: Icons.flag_rounded,
            style: _ActionStyle.ghost,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const MinesweeperPage(),
                ),
              );
            },
          ),
          _GameAction(
            label: '双人排雷',
            icon: Icons.bolt_rounded,
            style: _ActionStyle.primary,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const TwoPlayerMinesweeperPage(),
                ),
              );
            },
          ),
        ],
      ),
      _GameEntry(
        title: '抢点大作战 (Point Duel)',
        subtitle: '双人在 9x9 能量棋盘上抢点、避坑，先到 15 分获胜。',
        icon: Icons.bolt_rounded,
        accent: const Color(0xFF34D399),
        secondaryAccent: const Color(0xFFFBBF24),
        meta: '9 x 9',
        badge: '轻竞技',
        actions: [
          _GameAction(
            label: '在线联机',
            icon: Icons.hub_rounded,
            style: _ActionStyle.primary,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const LobbyPage(gameMode: 'point_duel'),
                ),
              );
            },
          ),
          _GameAction(
            label: '盲翻联机',
            icon: Icons.visibility_off_rounded,
            style: _ActionStyle.primary,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) =>
                      const LobbyPage(gameMode: 'blind_chess'),
                ),
              );
            },
          ),
        ],
      ),
      _GameEntry(
        title: '中国象棋 (Chinese Chess)',
        subtitle: '楚河汉界排兵布阵，支持联机、同屏和残局挑战。',
        icon: Icons.sports_esports_rounded,
        accent: const Color(0xFFFBBF24),
        secondaryAccent: const Color(0xFFFB7185),
        meta: '10 x 9',
        badge: '策略',
        actions: [
          _GameAction(
            label: '单机/同屏',
            icon: Icons.psychology_rounded,
            style: _ActionStyle.ghost,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const ChessPage()),
              );
            },
          ),
          _GameAction(
            label: '在线联机',
            icon: Icons.hub_rounded,
            style: _ActionStyle.primary,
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
      _GameEntry(
        title: '你画我猜 (Draw & Guess)',
        subtitle: '一人作画一人猜，适合同屏派对和在线联机。',
        icon: Icons.palette_rounded,
        accent: const Color(0xFFA78BFA),
        secondaryAccent: const Color(0xFFF472B6),
        meta: 'PARTY',
        badge: '欢乐',
        actions: [
          _GameAction(
            label: '单机同屏',
            icon: Icons.edit_rounded,
            style: _ActionStyle.ghost,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const DrawGuessPage(isLocalMode: true),
                ),
              );
            },
          ),
          _GameAction(
            label: '在线联机',
            icon: Icons.wifi_tethering_rounded,
            style: _ActionStyle.primary,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const LobbyPage(gameMode: 'draw_guess'),
                ),
              );
            },
          ),
        ],
      ),
    ];
  }
}

class _LobbyHeader extends StatelessWidget {
  final bool isWide;

  const _LobbyHeader({required this.isWide});

  @override
  Widget build(BuildContext context) {
    final titleBlock = const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '\u5bf9\u6218\u6e38\u620f\u5927\u5385',
          style: TextStyle(
            color: GameMenuPage._textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 30,
            letterSpacing: 0,
          ),
        ),
        SizedBox(height: 8),
        Text(
          '选一个战场，直接开局。棋盘、雷区和画布都给主体验让路。',
          style: TextStyle(
            color: GameMenuPage._textMuted,
            fontSize: 13,
            height: 1.35,
            letterSpacing: 0,
          ),
        ),
      ],
    );

    final statusPanel = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: isWide ? WrapAlignment.end : WrapAlignment.start,
      children: const [
        _StatusChip(
          icon: Icons.flash_on_rounded,
          label: 'ARCADE',
          color: Color(0xFF22D3EE),
        ),
        _StatusChip(
          icon: Icons.groups_rounded,
          label: 'ONLINE',
          color: Color(0xFFFBBF24),
        ),
        _StatusChip(
          icon: Icons.auto_awesome_rounded,
          label: 'AI READY',
          color: Color(0xFFA78BFA),
        ),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: GameMenuPage._surface.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _HeaderCircuitPainter()),
          ),
          Padding(
            padding: EdgeInsets.all(isWide ? 18 : 16),
            child: isWide
                ? Row(
                    children: [
                      Expanded(child: titleBlock),
                      const SizedBox(width: 18),
                      Flexible(child: statusPanel),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleBlock,
                      const SizedBox(height: 14),
                      statusPanel,
                    ],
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
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.34)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 11,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _GameEntryCard extends StatelessWidget {
  final _GameEntry entry;

  const _GameEntryCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GameMenuPage._surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: entry.accent.withValues(alpha: 0.26)),
        boxShadow: [
          BoxShadow(
            color: entry.accent.withValues(alpha: 0.13),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _CardEnergyPainter(
                  accent: entry.accent,
                  secondaryAccent: entry.secondaryAccent,
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 4,
              child: ColoredBox(color: entry.accent),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final useCompactButtons = constraints.maxWidth < 390;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _EntryIcon(entry: entry),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        entry.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: GameMenuPage._textPrimary,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 17,
                                          letterSpacing: 0,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _MiniBadge(
                                      label: entry.badge,
                                      color: entry.accent,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  entry.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: GameMenuPage._textMuted,
                                    fontSize: 12,
                                    height: 1.35,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          _MetaBadge(text: entry.meta, color: entry.accent),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (useCompactButtons)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < entry.actions.length; i++) ...[
                              _ActionButton(
                                action: entry.actions[i],
                                color: entry.accent,
                                expanded: true,
                              ),
                              if (i != entry.actions.length - 1)
                                const SizedBox(height: 9),
                            ],
                          ],
                        )
                      else
                        Row(
                          children: [
                            for (var i = 0; i < entry.actions.length; i++) ...[
                              Expanded(
                                child: _ActionButton(
                                  action: entry.actions[i],
                                  color: entry.accent,
                                  expanded: true,
                                ),
                              ),
                              if (i != entry.actions.length - 1)
                                const SizedBox(width: 10),
                            ],
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryIcon extends StatelessWidget {
  final _GameEntry entry;

  const _EntryIcon({required this.entry});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: entry.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: entry.accent.withValues(alpha: 0.42)),
      ),
      child: Icon(entry.icon, color: entry.accent, size: 27),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w900,
          fontSize: 10,
          letterSpacing: 0,
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _MetaBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 56),
      height: 28,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: GameMenuPage._surfaceHigh,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w900,
          fontSize: 10,
          letterSpacing: 0,
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final _GameAction action;
  final Color color;
  final bool expanded;

  const _ActionButton({
    required this.action,
    required this.color,
    required this.expanded,
  });

  @override
  Widget build(BuildContext context) {
    final isPrimary = action.style == _ActionStyle.primary;
    final bgColor = isPrimary ? color : Colors.white.withValues(alpha: 0.035);
    final fgColor = isPrimary ? const Color(0xFF101218) : color;

    return SizedBox(
      height: 42,
      width: expanded ? double.infinity : null,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: action.onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isPrimary
                    ? Colors.white.withValues(alpha: 0.16)
                    : color.withValues(alpha: 0.34),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
              children: [
                Icon(action.icon, color: fgColor, size: 18),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    action.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fgColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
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

class _GameEntry {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color secondaryAccent;
  final String meta;
  final String badge;
  final List<_GameAction> actions;

  const _GameEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.secondaryAccent,
    required this.meta,
    required this.badge,
    required this.actions,
  });
}

class _GameAction {
  final String label;
  final IconData icon;
  final _ActionStyle style;
  final VoidCallback onTap;

  const _GameAction({
    required this.label,
    required this.icon,
    required this.style,
    required this.onTap,
  });
}

enum _ActionStyle { primary, ghost }

class _ArcadeBackdropPainter extends CustomPainter {
  const _ArcadeBackdropPainter();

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
      ..color = const Color(0xFF22D3EE).withValues(alpha: 0.036)
      ..strokeWidth = 2;
    for (double y = 24; y < size.height; y += 120) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 32), sweepPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HeaderCircuitPainter extends CustomPainter {
  const _HeaderCircuitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.050)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final startX = size.width * 0.56;
    for (var i = 0; i < 5; i++) {
      final y = 12.0 + i * 16;
      final path = Path()
        ..moveTo(startX + i * 10, y)
        ..lineTo(size.width - 34, y)
        ..lineTo(size.width - 20, y + 10);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CardEnergyPainter extends CustomPainter {
  final Color accent;
  final Color secondaryAccent;

  const _CardEnergyPainter({
    required this.accent,
    required this.secondaryAccent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final accentPaint = Paint()
      ..color = accent.withValues(alpha: 0.075)
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(size.width * 0.62, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * 0.42, size.height)
      ..quadraticBezierTo(
        size.width * 0.72,
        size.height * 0.58,
        size.width * 0.62,
        0,
      )
      ..close();
    canvas.drawPath(path, accentPaint);

    final linePaint = Paint()
      ..color = secondaryAccent.withValues(alpha: 0.20)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 4; i++) {
      final inset = i * 17.0;
      canvas.drawLine(
        Offset(size.width - 22 - inset, 0),
        Offset(size.width - 76 - inset, size.height),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CardEnergyPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.secondaryAccent != secondaryAccent;
  }
}
