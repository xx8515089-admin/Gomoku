import 'package:flutter_test/flutter_test.dart';
import 'package:gomoku/models/local_player_profile.dart';
import 'package:gomoku/models/match_record.dart';
import 'package:gomoku/services/match_record_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('match record serializes to and from json', () {
    final record = MatchRecord(
      id: 'match_1',
      profileId: 'local_1',
      gameType: 'gomoku',
      gameTitle: '五子棋',
      mode: '人机对战',
      result: MatchResult.win,
      endedAt: DateTime.parse('2026-06-11T12:00:00.000'),
      durationSeconds: 90,
      moves: 21,
      detail: '玩家胜利',
    );

    final restored = MatchRecord.fromJson(record.toJson());

    expect(restored.id, record.id);
    expect(restored.profileId, record.profileId);
    expect(restored.result, MatchResult.win);
    expect(restored.durationSeconds, 90);
    expect(restored.moves, 21);
    expect(restored.detail, '玩家胜利');
  });

  test('local player profile serializes to and from json', () {
    final profile = LocalPlayerProfile(
      id: 'local_1',
      name: '本地玩家',
      createdAt: DateTime.parse('2026-06-11T12:00:00.000'),
    );

    final restored = LocalPlayerProfile.fromJson(profile.toJson());

    expect(restored.id, profile.id);
    expect(restored.name, profile.name);
    expect(restored.createdAt, profile.createdAt);
  });

  test(
    'match record store creates profile and stores records locally',
    () async {
      SharedPreferences.setMockInitialValues({});

      await MatchRecordStore.instance.addRecord(
        gameType: 'gomoku',
        gameTitle: '五子棋',
        mode: '人机对战',
        result: MatchResult.win,
        detail: '玩家胜利',
        durationSeconds: 30,
        moves: 9,
      );

      final summary = await MatchRecordStore.instance.loadSummary();

      expect(summary.profile.id, startsWith('local_'));
      expect(summary.total, 1);
      expect(summary.wins, 1);
      expect(summary.winRate, 1);
      expect(summary.records.single.gameTitle, '五子棋');
    },
  );
}
