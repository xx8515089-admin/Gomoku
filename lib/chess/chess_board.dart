import 'package:flutter/material.dart';
import 'chess_piece.dart';

class ChessBoardWidget extends StatelessWidget {
  final List<List<ChessPiece?>> board;
  final ChessPosition? selectedPosition;
  final List<ChessPosition> validMoves;
  final ChessPosition? lastMoveFrom;
  final ChessPosition? lastMoveTo;
  final ChessPosition? checkedKingPosition; // King position currently in check
  final ChessPosition? hintFrom;
  final ChessPosition? hintTo;
  final bool isRotated;
  final Set<String> hiddenPositions;
  final Function(int row, int col) onTap;

  const ChessBoardWidget({
    super.key,
    required this.board,
    required this.selectedPosition,
    required this.validMoves,
    this.lastMoveFrom,
    this.lastMoveTo,
    this.checkedKingPosition,
    this.hintFrom,
    this.hintTo,
    required this.isRotated,
    this.hiddenPositions = const <String>{},
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio:
          9 /
          10, // Perfect Chinese Chess board proportions (9 columns by 10 rows)
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double width = constraints.maxWidth;
          final double height = constraints.maxHeight;

          // Board configuration
          final double dx = width / 9;
          final double dy = height / 10;
          final double paddingX = dx / 2;
          final double paddingY = dy / 2;

          final double gridWidth = width - (paddingX * 2);
          final double gridHeight = height - (paddingY * 2);

          // Piece radius - should fit within the grid square safely (enlarged to 0.90)
          final double pieceRadius = (dx * 0.90) / 2;

          // Helper to get pixel coordinates from (row, col)
          Offset getOffset(int r, int c) {
            final displayR = isRotated ? 9 - r : r;
            final displayC = isRotated ? 8 - c : c;
            final x = paddingX + (displayC * dx);
            final y = paddingY + (displayR * dy);
            return Offset(x, y);
          }

          // Build valid moves overlays
          final List<Widget> overlayWidgets = [];

          // Highlight last move
          if (lastMoveFrom != null) {
            final offset = getOffset(lastMoveFrom!.row, lastMoveFrom!.col);
            overlayWidgets.add(
              Positioned(
                key: const ValueKey('last_move_from'),
                left: offset.dx - dx / 2,
                top: offset.dy - dy / 2,
                width: dx,
                height: dy,
                child: Center(
                  child: Container(
                    width: dx * 0.7,
                    height: dy * 0.7,
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.15),
                      border: Border.all(
                        color: Colors.blue.shade400,
                        width: 2,
                        style: BorderStyle.solid,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }

          if (lastMoveTo != null) {
            final offset = getOffset(lastMoveTo!.row, lastMoveTo!.col);
            overlayWidgets.add(
              Positioned(
                key: const ValueKey('last_move_to'),
                left: offset.dx - dx / 2,
                top: offset.dy - dy / 2,
                width: dx,
                height: dy,
                child: Center(
                  child: Container(
                    width: dx * 0.7,
                    height: dy * 0.7,
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.25),
                      border: Border.all(color: Colors.blue.shade600, width: 2),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }

          // Highlight checked King
          if (checkedKingPosition != null) {
            final offset = getOffset(
              checkedKingPosition!.row,
              checkedKingPosition!.col,
            );
            overlayWidgets.add(
              Positioned(
                key: const ValueKey('checked_king'),
                left: offset.dx - dx / 2,
                top: offset.dy - dy / 2,
                width: dx,
                height: dy,
                child: Center(
                  child: Container(
                    width: dx * 0.8,
                    height: dy * 0.8,
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.3),
                      border: Border.all(color: Colors.red.shade700, width: 2),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }

          // Highlight recommended move (Hint)
          if (hintFrom != null) {
            final offset = getOffset(hintFrom!.row, hintFrom!.col);
            overlayWidgets.add(
              Positioned(
                key: const ValueKey('hint_from'),
                left: offset.dx - dx / 2,
                top: offset.dy - dy / 2,
                width: dx,
                height: dy,
                child: Center(
                  child: Container(
                    width: dx * 0.82,
                    height: dy * 0.82,
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.15),
                      border: Border.all(
                        color: Colors.greenAccent.shade400,
                        width: 2.5,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }

          if (hintTo != null) {
            final offset = getOffset(hintTo!.row, hintTo!.col);
            overlayWidgets.add(
              Positioned(
                key: const ValueKey('hint_to'),
                left: offset.dx - dx / 2,
                top: offset.dy - dy / 2,
                width: dx,
                height: dy,
                child: Center(
                  child: Container(
                    width: dx * 0.82,
                    height: dy * 0.82,
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.25),
                      border: Border.all(
                        color: Colors.greenAccent.shade700,
                        width: 2.5,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }

          // Build Pieces
          final List<Widget> pieceWidgets = [];
          for (int r = 0; r < 10; r++) {
            for (int c = 0; c < 9; c++) {
              final piece = board[r][c];
              if (piece == null) continue;

              final offset = getOffset(r, c);
              final isSelected =
                  selectedPosition != null &&
                  selectedPosition!.row == r &&
                  selectedPosition!.col == c;
              final isHidden = hiddenPositions.contains('$r,$c');

              pieceWidgets.add(
                AnimatedPositioned(
                  key: ValueKey(piece.id),
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  left: offset.dx - pieceRadius,
                  top: offset.dy - pieceRadius,
                  child: GestureDetector(
                    onTap: () => onTap(r, c),
                    child: _ChessPieceWidget(
                      piece: piece,
                      radius: pieceRadius,
                      isSelected: isSelected,
                      isRotated: isRotated,
                      isHidden: isHidden,
                    ),
                  ),
                ),
              );
            }
          }

          // Valid Moves Dots (Tappable dots on empty squares, or red rings on opponent pieces)
          for (final move in validMoves) {
            final offset = getOffset(move.row, move.col);
            final targetPiece = board[move.row][move.col];

            pieceWidgets.add(
              Positioned(
                key: ValueKey('valid_move_${move.row}_${move.col}'),
                left: offset.dx - dx / 2,
                top: offset.dy - dy / 2,
                width: dx,
                height: dy,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(move.row, move.col),
                  child: Center(
                    child: targetPiece == null
                        ? Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.7),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.green.withValues(alpha: 0.3),
                                  blurRadius: 4,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          )
                        : Container(
                            width: dx * 0.8,
                            height: dy * 0.8,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.red.shade400,
                                width: 3,
                              ),
                              shape: BoxShape.circle,
                            ),
                          ),
                  ),
                ),
              ),
            );
          }

          // Invisible Tap Grid for Empty Squares (except when valid move dots are clicked)
          final List<Widget> tapGrid = [];
          for (int r = 0; r < 10; r++) {
            for (int c = 0; c < 9; c++) {
              // Only draw if there's no piece and it's not a valid move (to avoid tapping conflict)
              if (board[r][c] == null &&
                  !validMoves.any((pos) => pos.row == r && pos.col == c)) {
                final offset = getOffset(r, c);
                tapGrid.add(
                  Positioned(
                    key: ValueKey('tap_grid_${r}_$c'),
                    left: offset.dx - dx / 2,
                    top: offset.dy - dy / 2,
                    width: dx,
                    height: dy,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onTap(r, c),
                      child: const SizedBox.expand(),
                    ),
                  ),
                );
              }
            }
          }

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // 1. Board Painter Background
              Positioned.fill(
                child: CustomPaint(
                  painter: ChessBoardPainter(
                    isRotated: isRotated,
                    paddingX: paddingX,
                    paddingY: paddingY,
                    gridWidth: gridWidth,
                    gridHeight: gridHeight,
                    dx: dx,
                    dy: dy,
                  ),
                ),
              ),
              // 2. Under-piece Overlays (Last Move / Checked King highlights)
              ...overlayWidgets,
              // 3. Invisible tap targets
              ...tapGrid,
              // 4. Pieces & Move Dots
              ...pieceWidgets,
            ],
          );
        },
      ),
    );
  }
}

// Custom Painter to draw grid lines, river, palaces and markings
class ChessBoardPainter extends CustomPainter {
  final bool isRotated;
  final double paddingX;
  final double paddingY;
  final double gridWidth;
  final double gridHeight;
  final double dx;
  final double dy;

  ChessBoardPainter({
    required this.isRotated,
    required this.paddingX,
    required this.paddingY,
    required this.gridWidth,
    required this.gridHeight,
    required this.dx,
    required this.dy,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double yOffset =
        0.0; // Clean, perfectly centered mathematical grid without arbitrary offset

    // Draw Board Background wood gradient
    final bgRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFF7DCA4), Color(0xFFE9C382)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(bgRect);
    canvas.drawRect(
      bgRect,
      bgPaint,
    ); // Draw full rect and let ClipRRect handle the rounding perfectly

    // Board Border frame
    final outerBorderPaint = Paint()
      ..color = const Color(0xFF8E6A3B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0;

    final innerBorderPaint = Paint()
      ..color = const Color(0xFF8E6A3B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Draw outer frame slightly larger than grid
    final outerFrame = Rect.fromLTWH(
      paddingX - 8,
      paddingY - 8 + yOffset,
      gridWidth + 16,
      gridHeight + 16,
    );
    canvas.drawRect(outerFrame, outerBorderPaint);

    final innerFrame = Rect.fromLTWH(
      paddingX,
      paddingY + yOffset,
      gridWidth,
      gridHeight,
    );
    canvas.drawRect(innerFrame, innerBorderPaint);

    // Draw Grid Lines
    final linePaint = Paint()
      ..color = const Color(0xFF9E7E55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // Horizontal Lines (10 ranks)
    for (int r = 0; r < 10; r++) {
      final y = paddingY + (r * dy) + yOffset;
      canvas.drawLine(
        Offset(paddingX, y),
        Offset(paddingX + gridWidth, y),
        linePaint,
      );
    }

    // Vertical Lines (9 files)
    // Note: Vertical lines are broken by the River (between row 4 and row 5)
    // Border columns (0 and 8) are NOT broken
    for (int c = 0; c < 9; c++) {
      final x = paddingX + (c * dx);
      if (c == 0 || c == 8) {
        // Full border line
        canvas.drawLine(
          Offset(x, paddingY + yOffset),
          Offset(x, paddingY + gridHeight + yOffset),
          linePaint,
        );
      } else {
        // Top half (row 0 to 4)
        canvas.drawLine(
          Offset(x, paddingY + yOffset),
          Offset(x, paddingY + (4 * dy) + yOffset),
          linePaint,
        );
        // Bottom half (row 5 to 9)
        canvas.drawLine(
          Offset(x, paddingY + (5 * dy) + yOffset),
          Offset(x, paddingY + gridHeight + yOffset),
          linePaint,
        );
      }
    }

    // Draw Palaces (九宫格)
    // Red Palace (rows 7..9, cols 3..5)
    // Black Palace (rows 0..2, cols 3..5)
    final pLeft = paddingX + (3 * dx);
    final pRight = paddingX + (5 * dx);

    // Black Palace diagonal lines
    final bpTop = paddingY + yOffset;
    final bpBottom = paddingY + (2 * dy) + yOffset;
    canvas.drawLine(Offset(pLeft, bpTop), Offset(pRight, bpBottom), linePaint);
    canvas.drawLine(Offset(pRight, bpTop), Offset(pLeft, bpBottom), linePaint);

    // Red Palace diagonal lines
    final rpTop = paddingY + (7 * dy) + yOffset;
    final rpBottom = paddingY + gridHeight + yOffset;
    canvas.drawLine(Offset(pLeft, rpTop), Offset(pRight, rpBottom), linePaint);
    canvas.drawLine(Offset(pRight, rpTop), Offset(pLeft, rpBottom), linePaint);

    // Draw Small Cross Markers (炮/兵位置)
    void drawCrossMarker(int r, int c) {
      final cx = paddingX + (c * dx);
      final cy = paddingY + (r * dy) + yOffset;
      final size = dx * 0.15;
      final dist = dx * 0.04; // distance from intersection point

      final markerPaint = Paint()
        ..color = const Color(0xFF9E7E55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      // Draw Top-Left quadrant marker
      if (c > 0) {
        canvas.drawLine(
          Offset(cx - dist - size, cy - dist),
          Offset(cx - dist, cy - dist),
          markerPaint,
        );
        canvas.drawLine(
          Offset(cx - dist, cy - dist - size),
          Offset(cx - dist, cy - dist),
          markerPaint,
        );
      }
      // Draw Top-Right quadrant marker
      if (c < 8) {
        canvas.drawLine(
          Offset(cx + dist, cy - dist),
          Offset(cx + dist + size, cy - dist),
          markerPaint,
        );
        canvas.drawLine(
          Offset(cx + dist, cy - dist - size),
          Offset(cx + dist, cy - dist),
          markerPaint,
        );
      }
      // Draw Bottom-Left quadrant marker
      if (c > 0) {
        canvas.drawLine(
          Offset(cx - dist - size, cy + dist),
          Offset(cx - dist, cy + dist),
          markerPaint,
        );
        canvas.drawLine(
          Offset(cx - dist, cy + dist),
          Offset(cx - dist, cy + dist + size),
          markerPaint,
        );
      }
      // Draw Bottom-Right quadrant marker
      if (c < 8) {
        canvas.drawLine(
          Offset(cx + dist, cy + dist),
          Offset(cx + dist + size, cy + dist),
          markerPaint,
        );
        canvas.drawLine(
          Offset(cx + dist, cy + dist),
          Offset(cx + dist, cy + dist + size),
          markerPaint,
        );
      }
    }

    // Cannon spots
    drawCrossMarker(2, 1);
    drawCrossMarker(2, 7);
    drawCrossMarker(7, 1);
    drawCrossMarker(7, 7);

    // Pawn spots
    for (int col = 0; col < 9; col += 2) {
      drawCrossMarker(3, col);
      drawCrossMarker(6, col);
    }

    // Draw River Text (楚河 漢界)
    // River center y
    final ry = paddingY + (4.5 * dy) + yOffset;

    // Draw texts in the river
    final fontStyle = TextStyle(
      color: const Color(0xFF7E5C32),
      fontSize: dy * 0.45,
      fontWeight: FontWeight.bold,
      fontFamily: 'Courier',
    );

    // Draw '楚 河' on the left side, '漢 界' on the right side
    final textPainterLeft = TextPainter(textDirection: TextDirection.ltr);
    final textPainterRight = TextPainter(textDirection: TextDirection.ltr);

    // Rotate text based on board orientation
    if (isRotated) {
      textPainterLeft.text = TextSpan(text: '界 漢', style: fontStyle);
      textPainterRight.text = TextSpan(text: '河 楚', style: fontStyle);
    } else {
      textPainterLeft.text = TextSpan(text: '楚 河', style: fontStyle);
      textPainterRight.text = TextSpan(text: '漢 界', style: fontStyle);
    }

    textPainterLeft.layout();
    textPainterRight.layout();

    // Place them centered horizontally in files 1-2 and 5-6
    final leftX = paddingX + (1.5 * dx) - (textPainterLeft.width / 2);
    final rightX = paddingX + (5.5 * dx) - (textPainterRight.width / 2);

    textPainterLeft.paint(
      canvas,
      Offset(leftX, ry - (textPainterLeft.height / 2)),
    );
    textPainterRight.paint(
      canvas,
      Offset(rightX, ry - (textPainterRight.height / 2)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Widget that displays a 3D-styled wooden chess piece
class _ChessPieceWidget extends StatelessWidget {
  final ChessPiece piece;
  final double radius;
  final bool isSelected;
  final bool isRotated;
  final bool isHidden;

  const _ChessPieceWidget({
    required this.piece,
    required this.radius,
    required this.isSelected,
    required this.isRotated,
    required this.isHidden,
  });

  @override
  Widget build(BuildContext context) {
    final double diameter = radius * 2;
    final isRed = piece.color == ChessColor.red;

    // Setup colors
    final Color ringColor = isHidden
        ? const Color(0xFF6D4C2F)
        : (isRed ? const Color(0xFFC0392B) : const Color(0xFF2C3E50));
    final Color textColor = isHidden
        ? const Color(0xFF5B371A)
        : (isRed ? const Color(0xFFB0120A) : const Color(0xFF1E272C));

    // Rotation angle
    // If the board is rotated, we rotate the piece 180 degrees so the player sitting on the other side can read it
    // But actually, in AI mode we might want pieces to face the player. In 2-player local mode, we might want
    // Black pieces to be upside down from Red's perspective, or vice versa.
    // If board is rotated, everything flips 180 degrees.
    // If same-device local PvP: we want the active player's pieces to be right-side up.
    // Let's rotate the piece based on color or rotation.
    // Let's make Red pieces always face Red (0 rad), and Black pieces face Black (pi rad) if same-device local,
    // or just let them face the bottom player normally. Let's make them face normal, but rotated 180 degrees
    // if `isRotated` is true. That way, whoever is at the bottom reads them normally!
    final double rotationAngle = isRotated ? 3.14159 : 0.0;

    return Transform.rotate(
      angle: rotationAngle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: isHidden
              ? const RadialGradient(
                  center: Alignment(-0.15, -0.15),
                  radius: 0.8,
                  colors: [
                    Color(0xFFD2A462),
                    Color(0xFF8A5A2B),
                    Color(0xFF5A3418),
                  ],
                )
              : const RadialGradient(
                  center: Alignment(-0.15, -0.15),
                  radius: 0.8,
                  colors: [
                    Color(0xFFFFF6E5), // Soft maple wood light color
                    Color(0xFFE8D4B4), // Darker wood edge
                  ],
                ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isSelected ? 0.35 : 0.22),
              blurRadius: isSelected ? 8 : 4,
              offset: isSelected ? const Offset(0, 5) : const Offset(0, 2.5),
              spreadRadius: isSelected ? 1 : 0,
            ),
            if (isSelected)
              BoxShadow(
                color: Colors.amber.shade600.withValues(alpha: 0.8),
                blurRadius: 10,
                spreadRadius: 2.5,
              ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Inner decorative ring
            Container(
              margin: const EdgeInsets.all(3.0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ringColor.withValues(alpha: 0.75),
                  width: 1.2,
                ),
              ),
            ),
            // Text in the center
            Center(
              child: Text(
                isHidden ? '暗' : piece.displayName,
                style: TextStyle(
                  color: textColor,
                  fontSize: diameter * 0.52, // Larger font size safely centered
                  fontWeight: FontWeight.bold,
                  fontFamily: 'STKaiti',
                  height: 1.0,
                  shadows: [
                    Shadow(
                      color: Colors.white.withValues(alpha: 0.8),
                      offset: const Offset(0.5, 0.5),
                      blurRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
