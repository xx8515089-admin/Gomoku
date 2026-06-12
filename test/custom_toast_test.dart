import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/widgets/custom_toast.dart';

void main() {
  testWidgets('custom toast renders arcade styled success message', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    CustomToast.showSuccess(context, '对局开始');
                  },
                  child: const Text('show'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));

    expect(find.text('操作成功'), findsOneWidget);
    expect(find.text('对局开始'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });
}
