import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/local_player_profile.dart';
import '../models/match_record.dart';
import '../services/match_record_store.dart';

class ProfileRecordsPage extends StatelessWidget {
  const ProfileRecordsPage({super.key});

  static const _pageBg = Color(0xFF101218);
  static const _surface = Color(0xFF181B24);
  static const _textPrimary = Color(0xFFF4F7FB);
  static const _textMuted = Color(0xFFA6B0C2);
  static const _cyan = Color(0xFF22D3EE);
  static const _amber = Color(0xFFFBBF24);
  static const _purple = Color(0xFFA78BFA);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MatchRecordSummary>(
      future: MatchRecordStore.instance.loadSummary(),
      builder: (context, snapshot) {
        final summary = snapshot.data;
        final isLoading = snapshot.connectionState != ConnectionState.done;
        final hasError = snapshot.hasError;

        return Scaffold(
          backgroundColor: _pageBg,
          body: Stack(
            children: [
              const Positioned.fill(
                child: CustomPaint(painter: _ProfileBackdropPainter()),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final availableWidth = math.max(
                      0.0,
                      constraints.maxWidth - 32,
                    );
                    final contentWidth = math.min(availableWidth, 1120.0);
                    final isWide = contentWidth >= 820;

                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: contentWidth),
                        child: CustomScrollView(
                          slivers: [
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                18,
                                16,
                                14,
                              ),
                              sliver: SliverToBoxAdapter(
                                child: _ProfileHeader(
                                  isWide: isWide,
                                  profile: summary?.profile,
                                  isLoading: isLoading,
                                  hasError: hasError,
                                ),
                              ),
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                              sliver: SliverToBoxAdapter(
                                child: _StatsPanel(
                                  isWide: isWide,
                                  summary: summary,
                                ),
                              ),
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                              sliver: SliverToBoxAdapter(
                                child: _RecordsPanel(
                                  records: summary?.records ?? const [],
                                  isLoading: isLoading,
                                  hasError: hasError,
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
      },
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final bool isWide;
  final LocalPlayerProfile? profile;
  final bool isLoading;
  final bool hasError;

  const _ProfileHeader({
    required this.isWide,
    required this.profile,
    required this.isLoading,
    required this.hasError,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = hasError
        ? '本地档案读取失败'
        : isLoading
        ? '正在读取本地档案...'
        : '本地玩家 · ${_shortProfileId(profile!.id)} · 本机记录';

    final identity = Row(
      children: [
        Container(
          width: 70,
          height: 70,
          decoration: BoxDecoration(
            color: ProfileRecordsPage._cyan.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: ProfileRecordsPage._cyan.withValues(alpha: 0.42),
            ),
            boxShadow: [
              BoxShadow(
                color: ProfileRecordsPage._cyan.withValues(alpha: 0.18),
                blurRadius: 18,
              ),
            ],
          ),
          child: const Icon(
            Icons.person_rounded,
            color: ProfileRecordsPage._cyan,
            size: 38,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '玩家档案',
                style: TextStyle(
                  color: ProfileRecordsPage._textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ProfileRecordsPage._textMuted,
                  fontSize: 13,
                  height: 1.35,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: isWide ? WrapAlignment.end : WrapAlignment.start,
      children: [
        const _StatusChip(
          icon: Icons.person_rounded,
          label: '本地档案',
          color: ProfileRecordsPage._cyan,
        ),
        _StatusChip(
          icon: hasError ? Icons.error_rounded : Icons.storage_rounded,
          label: hasError ? '读取异常' : '真实记录',
          color: hasError ? const Color(0xFFFB7185) : ProfileRecordsPage._amber,
        ),
        const _StatusChip(
          icon: Icons.cloud_off_rounded,
          label: '不同步',
          color: ProfileRecordsPage._purple,
        ),
      ],
    );

    return _Panel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: isWide
            ? Row(
                children: [
                  Expanded(child: identity),
                  const SizedBox(width: 18),
                  Flexible(child: chips),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [identity, const SizedBox(height: 14), chips],
              ),
      ),
    );
  }
}

class _StatsPanel extends StatelessWidget {
  final bool isWide;
  final MatchRecordSummary? summary;

  const _StatsPanel({required this.isWide, required this.summary});

  @override
  Widget build(BuildContext context) {
    final winRate = summary?.winRate;
    final stats = [
      _StatItem(
        '总对局',
        '${summary?.total ?? 0}',
        Icons.sports_score_rounded,
        ProfileRecordsPage._cyan,
      ),
      _StatItem(
        '胜率',
        winRate == null ? '--' : '${(winRate * 100).round()}%',
        Icons.trending_up_rounded,
        ProfileRecordsPage._amber,
      ),
      _StatItem(
        '胜场',
        '${summary?.wins ?? 0}',
        Icons.emoji_events_rounded,
        const Color(0xFF34D399),
      ),
      _StatItem(
        '和局',
        '${summary?.draws ?? 0}',
        Icons.balance_rounded,
        ProfileRecordsPage._purple,
      ),
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final stat in stats)
          SizedBox(
            width: isWide ? null : double.infinity,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: isWide ? 190 : 0,
                maxWidth: isWide ? 268 : double.infinity,
              ),
              child: _StatTile(stat: stat),
            ),
          ),
      ],
    );
  }
}

class _RecordsPanel extends StatelessWidget {
  final List<MatchRecord> records;
  final bool isLoading;
  final bool hasError;

  const _RecordsPanel({
    required this.records,
    required this.isLoading,
    required this.hasError,
  });

  @override
  Widget build(BuildContext context) {
    final chipLabel = hasError
        ? '读取失败'
        : isLoading
        ? '读取中'
        : '最近 ${records.length} 局';

    return _Panel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.receipt_long_rounded,
                  color: ProfileRecordsPage._cyan,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '对局记录',
                    style: TextStyle(
                      color: ProfileRecordsPage._textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
                    ),
                  ),
                ),
                _StatusChip(
                  icon: hasError
                      ? Icons.error_rounded
                      : Icons.verified_user_rounded,
                  label: chipLabel,
                  color: hasError
                      ? const Color(0xFFFB7185)
                      : ProfileRecordsPage._cyan,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (hasError)
              const _EmptyRecordsState(
                icon: Icons.error_outline_rounded,
                title: '记录读取失败',
                message: '本机记录暂时无法读取，请稍后再试。',
              )
            else if (isLoading)
              const _EmptyRecordsState(
                icon: Icons.sync_rounded,
                title: '正在读取记录',
                message: '正在从本机存储加载真实对局记录。',
              )
            else if (records.isEmpty)
              const _EmptyRecordsState(
                icon: Icons.inbox_rounded,
                title: '暂无对局记录',
                message: '从现在开始，完成的对局会写入本机记录；不会补造历史数据。',
              )
            else
              for (var i = 0; i < records.length; i++) ...[
                _RecordRow(record: records[i]),
                if (i != records.length - 1)
                  Divider(
                    height: 14,
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
              ],
          ],
        ),
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  final MatchRecord record;

  const _RecordRow({required this.record});

  @override
  Widget build(BuildContext context) {
    final color = _resultColor(record.result);

    return Container(
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: 0.32)),
            ),
            child: Icon(_gameIcon(record.gameType), color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.gameTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ProfileRecordsPage._textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${record.mode} · ${_formatEndedAt(record.endedAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ProfileRecordsPage._textMuted,
                    fontSize: 12,
                    letterSpacing: 0,
                  ),
                ),
                if (record.detail.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    record.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ProfileRecordsPage._textMuted,
                      fontSize: 11,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _resultLabel(record.result),
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _recordMeta(record),
                style: const TextStyle(
                  color: ProfileRecordsPage._textMuted,
                  fontSize: 11,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyRecordsState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const _EmptyRecordsState({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 154),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: ProfileRecordsPage._textMuted, size: 38),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ProfileRecordsPage._textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w900,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ProfileRecordsPage._textMuted,
              fontSize: 12,
              height: 1.45,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final _StatItem stat;

  const _StatTile({required this.stat});

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: stat.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: stat.color.withValues(alpha: 0.30)),
              ),
              child: Icon(stat.icon, color: stat.color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stat.label,
                    style: const TextStyle(
                      color: ProfileRecordsPage._textMuted,
                      fontSize: 12,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stat.value,
                    style: const TextStyle(
                      color: ProfileRecordsPage._textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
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

  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ProfileRecordsPage._surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ProfileBackdropPainter extends CustomPainter {
  const _ProfileBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF101218), Color(0xFF171421), Color(0xFF0F1A20)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, paint);

    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.038)
      ..strokeWidth = 1;
    const spacing = 38.0;
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 22), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StatItem {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatItem(this.label, this.value, this.icon, this.color);
}

String _shortProfileId(String id) {
  if (id.length <= 10) return id;
  return '#${id.substring(id.length - 6)}';
}

String _resultLabel(MatchResult result) {
  return switch (result) {
    MatchResult.win => '胜利',
    MatchResult.loss => '失败',
    MatchResult.draw => '和局',
    MatchResult.completed => '完成',
  };
}

Color _resultColor(MatchResult result) {
  return switch (result) {
    MatchResult.win => const Color(0xFF34D399),
    MatchResult.loss => const Color(0xFFFB7185),
    MatchResult.draw => ProfileRecordsPage._amber,
    MatchResult.completed => ProfileRecordsPage._cyan,
  };
}

IconData _gameIcon(String gameType) {
  return switch (gameType) {
    'chess' => Icons.sports_esports_rounded,
    'minesweeper' => Icons.brightness_7_rounded,
    'draw_guess' => Icons.palette_rounded,
    'point_duel' => Icons.bolt_rounded,
    _ => Icons.grid_on_rounded,
  };
}

String _recordMeta(MatchRecord record) {
  if (record.moves != null) {
    if (record.gameType == 'draw_guess') {
      return '${record.moves} 轮';
    }
    return '${record.moves} 步';
  }
  if (record.durationSeconds != null) {
    return _formatDuration(record.durationSeconds!);
  }
  return '--';
}

String _formatDuration(int seconds) {
  final minutes = seconds ~/ 60;
  final restSeconds = seconds % 60;
  if (minutes == 0) {
    return '${restSeconds}s';
  }
  return '${minutes}m ${restSeconds}s';
}

String _formatEndedAt(DateTime endedAt) {
  final now = DateTime.now();
  final local = endedAt.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final time =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';

  if (day == today) {
    return '今天 $time';
  }
  if (day == today.subtract(const Duration(days: 1))) {
    return '昨天 $time';
  }
  return '${local.month}/${local.day} $time';
}
