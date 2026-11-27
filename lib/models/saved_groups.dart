class SavedGroup {
  final String id;
  final String name;
  final List<String> playerNames;
  final int createdAt;

  const SavedGroup({
    required this.id,
    required this.name,
    required this.playerNames,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'playerNames': playerNames,
        'createdAt': createdAt,
      };

  factory SavedGroup.fromJson(Map<String, dynamic> json) => SavedGroup(
        id: json['id'] as String,
        name: json['name'] as String,
        playerNames: List<String>.from(json['playerNames'] as List),
        createdAt: json['createdAt'] as int,
      );
}