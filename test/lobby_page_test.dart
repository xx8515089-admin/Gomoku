import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/lobby_page.dart';

void main() {
  testWidgets('lobby page exposes room actions and status validation', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(home: LobbyPage(gameMode: 'gomoku')),
    );

    expect(find.text('在线房间'), findsOneWidget);
    expect(find.text('五子棋联机'), findsOneWidget);
    expect(find.text('服务器地址'), findsOneWidget);
    expect(find.text('房间号'), findsOneWidget);
    expect(find.text('创建房间'), findsOneWidget);
    expect(find.text('加入房间'), findsOneWidget);

    final pageScroll = find.byWidgetPredicate((widget) {
      return widget is Scrollable && widget.axisDirection == AxisDirection.down;
    });

    await tester.scrollUntilVisible(
      find.text('加入房间'),
      160,
      scrollable: pageScroll,
    );
    await tester.tap(find.text('加入房间'));
    await tester.pump();

    await tester.scrollUntilVisible(
      find.text('请输入房间号'),
      120,
      scrollable: pageScroll,
    );
    expect(find.text('请输入房间号'), findsOneWidget);
  });
}
