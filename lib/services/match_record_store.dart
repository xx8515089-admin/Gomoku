import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../models/local_player_profile.dart';
import '../models/match_record.dart';

class MatchRecordStore {
  MatchRecordStore._();

  static final MatchRecordStore instance = MatchRecordStore._();

  static const _profileKey = 'local_player_profile_v1';
  static const _recordsKey = 'match_records_v1';
  static const _maxRecords = 100;
  static final _random = math.Random();

  Future<LocalPlayerProfile> getOrCreateProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final rawProfile = prefs.getString(_profileKey);

    if (rawProfile != null) {
      try {
        final decoded = jsonDecode(rawProfile);
        if (decoded is Map) {
          return LocalPlayerProfile.fromJson(
            Map<String, dynamic>.from(decoded),
          );
        }
      } catch (_) {
        // Corrupted local data falls through to profile recreation.
      }
    }

    final profile = LocalPlayerProfile(
      id: 'local_${DateTime.now().millisecondsSinceEpoch}_${_random.nextInt(900000) + 100000}',
      name: '本地玩家',
      createdAt: DateTime.now(),
    );
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
    return profile;
  }

  Future<MatchRecordSummary> loadSummary() async {
    final profile = await getOrCreateProfile();
    final records = await loadRecords(profileId: profile.id);
    return MatchRecordSummary(profile: profile, records: records);
  }

  Future<List<MatchRecord>> loadRecords({String? profileId}) async {
    final prefs = await SharedPreferences.getInstance();
    final rawRecords = prefs.getStringList(_recordsKey) ?? const [];
    final records = <MatchRecord>[];

    for (final rawRecord in rawRecords) {
      try {
        final decoded = jsonDecode(rawRecord);
        if (decoded is Map) {
          final record = MatchRecord.fromJson(
            Map<String, dynamic>.from(decoded),
          );
          if (profileId == null || record.profileId == profileId) {
            records.add(record);
          }
        }
      } catch (_) {
        // Ignore malformed local records instead of breaking the profile page.
      }
    }

    records.sort((a, b) => b.endedAt.compareTo(a.endedAt));
    return records;
  }

  Future<void> addRecord({
    required String gameType,
    required String gameTitle,
    required String mode,
    required MatchResult result,
    required String detail,
    int? durationSeconds,
    int? moves,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final profile = await getOrCreateProfile();
    final existing = prefs.getStringList(_recordsKey) ?? const [];

    final record = MatchRecord(
      id: 'match_${DateTime.now().microsecondsSinceEpoch}_${_random.nextInt(900000) + 100000}',
      profileId: profile.id,
      gameType: gameType,
      gameTitle: gameTitle,
      mode: mode,
      result: result,
      endedAt: DateTime.now(),
      durationSeconds: durationSeconds,
      moves: moves,
      detail: detail,
    );

    final nextRecords = [
      jsonEncode(record.toJson()),
      ...existing,
    ].take(_maxRecords).toList();
    await prefs.setStringList(_recordsKey, nextRecords);
  }

  Future<void> clearRecords() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_recordsKey);
  }
}

class MatchRecordSummary {
  final LocalPlayerProfile profile;
  final List<MatchRecord> records;

  const MatchRecordSummary({required this.profile, required this.records});

  int get total => records.length;

  int get wins =>
      records.where((record) => record.result == MatchResult.win).length;

  int get losses =>
      records.where((record) => record.result == MatchResult.loss).length;

  int get draws =>
      records.where((record) => record.result == MatchResult.draw).length;

  int get ratedGames => wins + losses;

  double? get winRate {
    if (ratedGames == 0) return null;
    return wins / ratedGames;
  }
}
