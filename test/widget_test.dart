import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:gomoku/main.dart';

void main() {
  testWidgets('Gomoku app shows game lobby', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const GomokuApp());

    expect(find.text('对战游戏大厅'), findsOneWidget);
    expect(find.text('五子棋 (Gomoku)'), findsOneWidget);
  });

  testWidgets('profile tab shows real empty match records', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const GomokuApp());

    await tester.tap(find.text('我的'));
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('玩家档案'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('对局记录'),
      260,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('对局记录'), findsOneWidget);
    expect(find.text('暂无对局记录'), findsOneWidget);
  });
}
