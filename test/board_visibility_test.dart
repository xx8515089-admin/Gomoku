import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/board_widget.dart';
import 'package:gomoku/chess/chess_board.dart';
import 'package:gomoku/chess/chess_engine.dart';
import 'package:gomoku/game_logic.dart';
import 'package:gomoku/pages/minesweeper_page.dart';

void main() {
  group('board visibility', () {
    testWidgets('gomoku board keeps a visible square area', (tester) async {
      await _pumpPhoneSized(
        tester,
        BoardWidget(
          board: List.generate(
            GameLogic.boardSize,
            (_) => List.filled(GameLogic.boardSize, 0),
          ),
          onTap: (_, _) {},
        ),
      );

      final size = tester.getSize(find.byType(BoardWidget));
      expect(size.width, greaterThanOrEqualTo(300));
      expect(size.height, greaterThanOrEqualTo(300));
      expect(find.byType(CustomPaint), findsAtLeastNWidgets(1));
    });

    testWidgets('chinese chess board keeps a visible board area', (
      tester,
    ) async {
      await _pumpPhoneSized(
        tester,
        ChessBoardWidget(
          board: ChessEngine.createInitialBoard(),
          selectedPosition: null,
          validMoves: const [],
          isRotated: false,
          onTap: (_, _) {},
        ),
      );

      final size = tester.getSize(find.byType(ChessBoardWidget));
      expect(size.width, greaterThanOrEqualTo(300));
      expect(size.height, greaterThanOrEqualTo(330));
      expect(find.byType(CustomPaint), findsAtLeastNWidgets(1));
    });

    testWidgets('minesweeper board painter is present on phone layout', (
      tester,
    ) async {
      await _setPhoneSurface(tester);
      await tester.pumpWidget(const MaterialApp(home: MinesweeperPage()));

      final boardPaint = find.byWidgetPredicate((widget) {
        return widget is CustomPaint &&
            widget.painter is MinesweeperBoardPainter;
      });

      expect(boardPaint, findsOneWidget);
      final size = tester.getSize(boardPaint);
      expect(size.width, greaterThanOrEqualTo(300));
      expect(size.height, greaterThanOrEqualTo(300));
    });
  });
}

Future<void> _pumpPhoneSized(WidgetTester tester, Widget child) async {
  await _setPhoneSurface(tester);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: Center(child: SizedBox(width: 360, child: child)),
        ),
      ),
    ),
  );
}

Future<void> _setPhoneSurface(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}
