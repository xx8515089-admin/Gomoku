import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'game_logic.dart'; // To use Point

class BoardWidget extends StatefulWidget {
  final List<List<int>> board;
  final List<Point>? winningLine;
  final Point? lastMove;
  final Point? hintMove;
  final Function(int row, int col) onTap;

  const BoardWidget({
    super.key,
    required this.board,
    this.winningLine,
    this.lastMove,
    this.hintMove,
    required this.onTap,
  });

  @override
  State<BoardWidget> createState() => _BoardWidgetState();
}

class _BoardWidgetState extends State<BoardWidget>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  AnimationController? _breathingController;
  Listenable? _repaintListenable;

  Listenable get repaintListenable {
    _breathingController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: false);
    _repaintListenable ??= Listenable.merge([_controller, _breathingController]);
    return _repaintListenable!;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _breathingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: false);

    _repaintListenable = Listenable.merge([_controller, _breathingController]);

    if (widget.winningLine != null && widget.winningLine!.isNotEmpty) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant BoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.winningLine != oldWidget.winningLine) {
      if (widget.winningLine != null && widget.winningLine!.isNotEmpty) {
        _controller.forward(from: 0.0);
      } else {
        _controller.stop();
        _controller.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _breathingController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.0,
      child: Container(
        padding: const EdgeInsets.all(16.0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return GestureDetector(
              onTapDown: (details) {
                final RenderBox renderBox =
                    context.findRenderObject() as RenderBox;
                final localPosition = renderBox.globalToLocal(
                  details.globalPosition,
                );

                final cellSize = constraints.maxWidth / 15;
                final padding = cellSize / 2;

                final x = localPosition.dx;
                final y = localPosition.dy;

                int col = ((x - padding) / cellSize).round();
                int row = ((y - padding) / cellSize).round();

                widget.onTap(row, col);
              },
              child: AnimatedBuilder(
                animation: repaintListenable,
                builder: (context, child) {
                  return CustomPaint(
                    size: Size(constraints.maxWidth, constraints.maxHeight),
                    painter: BoardPainter(
                      board: widget.board,
                      winningLine: widget.winningLine,
                      lastMove: widget.lastMove,
                      hintMove: widget.hintMove,
                      animationValue: _controller.value,
                      breathingValue: _breathingController?.value ?? 0.0,
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class BoardPainter extends CustomPainter {
  final List<List<int>> board;
  final List<Point>? winningLine;
  final Point? lastMove;
  final Point? hintMove;
  final double animationValue;
  final double breathingValue;
  final int boardSize = 15;

  BoardPainter({
    required this.board,
    this.winningLine,
    this.lastMove,
    this.hintMove,
    required this.animationValue,
    required this.breathingValue,
  });

  int _getWinningIndex(int r, int c) {
    if (winningLine == null) return -1;
    for (int idx = 0; idx < winningLine!.length; idx++) {
      final point = winningLine![idx];
      if (point.x == r && point.y == c) return idx;
    }
    return -1;
  }
  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = size.width / boardSize;
    final padding = cellSize / 2;

    final linePaint = Paint()
      ..color = const Color(0xCC2C1D11) // Increased opacity from 0x55 to 0xCC (80%)
      ..strokeWidth = 1.2 // Increased thickness from 1.0 to 1.2
      ..style = PaintingStyle.stroke;

    // Draw grid
    for (int i = 0; i < boardSize; i++) {
      // Horizontal lines
      canvas.drawLine(
        Offset(padding, padding + i * cellSize),
        Offset(size.width - padding, padding + i * cellSize),
        linePaint,
      );
      // Vertical lines
      canvas.drawLine(
        Offset(padding + i * cellSize, padding),
        Offset(padding + i * cellSize, size.height - padding),
        linePaint,
      );
    }

    // Draw dots
    final dotPaint = Paint()
      ..color = const Color(0xCC2C1D11) // Increased opacity from 0x99 to 0xCC (80%)
      ..style = PaintingStyle.fill;

    final dots = [
      [3, 3],
      [11, 3],
      [3, 11],
      [11, 11],
      [7, 7],
    ];
    for (var dot in dots) {
      canvas.drawCircle(
        Offset(padding + dot[0] * cellSize, padding + dot[1] * cellSize),
        4.0,
        dotPaint,
      );
    }

    // Draw pieces
    for (int i = 0; i < boardSize; i++) {
      for (int j = 0; j < boardSize; j++) {
        if (board[i][j] != 0) {
          final winningIndex = _getWinningIndex(i, j);
          final isLastMove = lastMove != null && lastMove!.x == i && lastMove!.y == j;
          _drawPiece(
            canvas,
            i,
            j,
            board[i][j],
            cellSize,
            padding,
            winningIndex,
            animationValue,
            isLastMove,
            breathingValue,
          );
        }
      }
    }

    // Draw hint if present and target cell is empty
    if (hintMove != null && hintMove!.x >= 0 && hintMove!.x < boardSize && hintMove!.y >= 0 && hintMove!.y < boardSize) {
      if (board[hintMove!.x][hintMove!.y] == 0) {
        final double breathingAlpha = breathingValue < 0.5
            ? (breathingValue * 2.0)
            : (1.0 - breathingValue) * 2.0;
        final hintPaint = Paint()
          ..color = const Color(0xFF2ECC71).withValues(alpha: 0.4 + 0.4 * breathingAlpha)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(
          Offset(padding + hintMove!.y * cellSize, padding + hintMove!.x * cellSize),
          cellSize / 4.5,
          hintPaint,
        );
        // Outer pulsing ring
        final ringPaint = Paint()
          ..color = const Color(0xFF2ECC71).withValues(alpha: 0.3 * (1.0 - breathingValue))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        canvas.drawCircle(
          Offset(padding + hintMove!.y * cellSize, padding + hintMove!.x * cellSize),
          cellSize / 4.5 + breathingValue * 8.0,
          ringPaint,
        );
      }
    }
  }

  void _drawPiece(
    Canvas canvas,
    int row,
    int col,
    int player,
    double cellSize,
    double padding,
    int winningIndex,
    double animValue,
    bool isLastMove,
    double breathingValue,
  ) {
    final x = padding + col * cellSize;
    final y = padding + row * cellSize;
    double radius = cellSize / 2 - 2;
    double offsetY = 0;
    double shadowOffsetMultiplier = 1.0;
    double shadowBlurRadius = 4.0;
    final isWinning = winningIndex != -1;

    if (isWinning) {
      // Stagger start times: index * 0.12 (Index 0 starts at 0.0, Index 4 starts at 0.48)
      // Active duration for each stone: 0.52 of the total timeline
      final double start = winningIndex * 0.12;
      final double end = start + 0.52;
      double individualAnim = 0.0;
      if (animValue > start) {
        if (animValue < end) {
          individualAnim = (animValue - start) / (end - start);
          individualAnim = Curves.easeInOut.transform(individualAnim);
        } else {
          individualAnim = 1.0;
        }
      }

      // Zoom in: up to 15% larger
      final scaleFactor = 1.0 + 0.15 * individualAnim;
      radius = radius * scaleFactor;

      // Hover up: move up by up to 5 pixels
      offsetY = -5.0 * individualAnim;

      // Shadow becomes wider and lighter as the piece hovers up
      shadowOffsetMultiplier = 1.0 + 1.2 * individualAnim;
      shadowBlurRadius = 4.0 + 4.0 * individualAnim;
      
      // Override local animValue for transparency and glow border
      animValue = individualAnim;
    }

    final center = Offset(x, y + offsetY);

    // Draw shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: isWinning ? (0.35 - 0.15 * animValue) : 0.35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlurRadius);

    canvas.drawCircle(
      Offset(x + 2.0, y + 2.0 * shadowOffsetMultiplier),
      radius,
      shadowPaint,
    );

    // Draw ambient warm backglow for the last placed stone
    if (isLastMove) {
      final double breathingAlpha = breathingValue < 0.5
          ? (breathingValue * 2.0)
          : (1.0 - breathingValue) * 2.0;
      final glowPaint = Paint()
        ..color = const Color(0xFFE5C158).withValues(alpha: 0.06 + 0.14 * breathingAlpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5.0 + 3.0 * breathingAlpha);
      canvas.drawCircle(center, radius + 4.0, glowPaint);
    }

    final piecePaint = Paint();
    if (player == 1) {
      // Black piece: 3D slate stone gradient
      piecePaint.shader = ui.Gradient.radial(
        Offset(center.dx - radius / 2.5, center.dy - radius / 2.5),
        radius * 1.3,
        [
          const Color(0xFF6E6E6E), // Specular light reflection on core
          const Color(0xFF1B1B1B), // Natural dark stone body
          const Color(0xFF070707), // Deep shadow boundary
        ],
        [0.0, 0.5, 1.0],
      );
    } else {
      // White piece: 3D clam shell / warm ivory gradient
      piecePaint.shader = ui.Gradient.radial(
        Offset(center.dx - radius / 2.5, center.dy - radius / 2.5),
        radius * 1.3,
        [
          const Color(0xFFFFFFFF), // Specular pure white reflection
          const Color(0xFFF2F2F2), // Premium warm ivory body
          const Color(0xFFD0D0D0), // Soft boundary shading
        ],
        [0.0, 0.45, 1.0],
      );
    }

    canvas.drawCircle(center, radius, piecePaint);

    // Draw a sharp specular highlight oval overlay
    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: player == 1 ? 0.22 : 0.45)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(center.dx - radius / 2.8, center.dy - radius / 2.8),
      radius / 4.5,
      highlightPaint,
    );

    // Draw a subtle bounce light reflection from the wooden board onto the bottom-right edge
    final bouncePaint = Paint()
      ..color = const Color(0xFFE5C158).withValues(alpha: player == 1 ? 0.08 : 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 1.0),
      0.2, // angle
      1.2, // sweep angle
      false,
      bouncePaint,
    );

    // Draw sharp outer edge outline
    final edgePaint = Paint()
      ..color = player == 1
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    canvas.drawCircle(center, radius, edgePaint);

    // Add a pulsing glow border for winning pieces
    if (isWinning) {
      final borderPaint = Paint()
        ..color = Colors.amber.withValues(alpha: 0.8 * animValue)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, radius + 1.0, borderPaint);
    }

    // Draw the water ripple and fine center alignment mark for the last placed stone
    if (isLastMove) {
      final isBlackPiece = player == 1;
      final Color indicatorColor = isBlackPiece ? Colors.white : const Color(0xFF2C3E50);

      // Water ripple expanding outwards (with non-reversing breathingValue for continuous wave)
      final ripplePaint = Paint()
        ..color = indicatorColor.withValues(alpha: (1.0 - breathingValue) * 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      // We expand the ripple up to radius + 11.0 to make it very visible
      canvas.drawCircle(center, radius + 2.0 + breathingValue * 11.0, ripplePaint);

      // Smooth triangle wave for center bezel/dot breathing opacity (since controller does not reverse)
      final double breathingAlpha = breathingValue < 0.5
          ? (breathingValue * 2.0)
          : (1.0 - breathingValue) * 2.0;

      // Fine center calibration circle
      final ringPaint = Paint()
        ..color = indicatorColor.withValues(alpha: 0.35 + 0.45 * breathingAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(center, 3.5, ringPaint);

      // Tiny center point bead
      final centerDotPaint = Paint()
        ..color = indicatorColor.withValues(alpha: 0.5 + 0.45 * breathingAlpha)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, 1.2, centerDotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) {
    return true;
  }
}
