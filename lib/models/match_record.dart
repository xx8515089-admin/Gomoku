enum MatchResult { win, loss, draw, completed }

class MatchRecord {
  final String id;
  final String profileId;
  final String gameType;
  final String gameTitle;
  final String mode;
  final MatchResult result;
  final DateTime endedAt;
  final int? durationSeconds;
  final int? moves;
  final String detail;

  const MatchRecord({
    required this.id,
    required this.profileId,
    required this.gameType,
    required this.gameTitle,
    required this.mode,
    required this.result,
    required this.endedAt,
    this.durationSeconds,
    this.moves,
    this.detail = '',
  });

  factory MatchRecord.fromJson(Map<String, dynamic> json) {
    return switch (json) {
      {
        'id': String id,
        'profileId': String profileId,
        'gameType': String gameType,
        'gameTitle': String gameTitle,
        'mode': String mode,
        'result': String result,
        'endedAt': String endedAt,
      } =>
        MatchRecord(
          id: id,
          profileId: profileId,
          gameType: gameType,
          gameTitle: gameTitle,
          mode: mode,
          result: _parseResult(result),
          endedAt: DateTime.parse(endedAt),
          durationSeconds: json['durationSeconds'] as int?,
          moves: json['moves'] as int?,
          detail: json['detail'] as String? ?? '',
        ),
      _ => throw const FormatException('Invalid match record.'),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'profileId': profileId,
      'gameType': gameType,
      'gameTitle': gameTitle,
      'mode': mode,
      'result': result.name,
      'endedAt': endedAt.toIso8601String(),
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (moves != null) 'moves': moves,
      if (detail.isNotEmpty) 'detail': detail,
    };
  }
}

MatchResult _parseResult(String value) {
  return MatchResult.values.firstWhere(
    (result) => result.name == value,
    orElse: () => MatchResult.completed,
  );
}
