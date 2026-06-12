import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/models/match_record.dart';
import 'package:gomoku/pages/profile_records_page.dart';
import 'package:gomoku/services/match_record_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('profile page renders stored local match records', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await MatchRecordStore.instance.addRecord(
      gameType: 'gomoku',
      gameTitle: '五子棋',
      mode: '人机对战',
      result: MatchResult.win,
      detail: 'AI 难度：Medium',
      durationSeconds: 42,
      moves: 13,
    );

    await tester.pumpWidget(const MaterialApp(home: ProfileRecordsPage()));
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.text('玩家档案'), findsOneWidget);
    expect(find.text('五子棋'), findsOneWidget);
    expect(find.text('胜利'), findsOneWidget);
    expect(find.text('AI 难度：Medium'), findsOneWidget);
  });
}
