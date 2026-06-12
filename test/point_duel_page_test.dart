import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/pages/point_duel_page.dart';

void main() {
  testWidgets('point duel page renders board hud and accepts a local move', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(430, 932);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const MaterialApp(home: PointDuelPage()));

    expect(find.text('抢点大作战'), findsOneWidget);
    expect(find.byKey(const Key('point-duel-board')), findsOneWidget);
    expect(find.text('目标 15'), findsOneWidget);
    expect(find.text('本地练习'), findsOneWidget);

    final pageScroll = find.byWidgetPredicate((widget) {
      return widget is Scrollable &&
          widget.axisDirection == AxisDirection.down &&
          widget.physics is! NeverScrollableScrollPhysics;
    });

    await tester.scrollUntilVisible(
      find.byKey(const Key('point-duel-stay')),
      160,
      scrollable: pageScroll,
    );
    await tester.tap(find.byKey(const Key('point-duel-stay')));
    await tester.pump();

    expect(find.text('本地练习 · P2 行动'), findsOneWidget);
    expect(find.byKey(const Key('point-duel-restart')), findsOneWidget);
  });
}
