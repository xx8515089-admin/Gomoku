class LocalPlayerProfile {
  final String id;
  final String name;
  final DateTime createdAt;

  const LocalPlayerProfile({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  factory LocalPlayerProfile.fromJson(Map<String, dynamic> json) {
    return switch (json) {
      {'id': String id, 'name': String name, 'createdAt': String createdAt} =>
        LocalPlayerProfile(
          id: id,
          name: name,
          createdAt: DateTime.parse(createdAt),
        ),
      _ => throw const FormatException('Invalid local player profile.'),
    };
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'name': name, 'createdAt': createdAt.toIso8601String()};
  }
}
