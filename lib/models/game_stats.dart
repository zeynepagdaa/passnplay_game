class PlayerStat {
  final String name;
  int gamesPlayed;
  int gameWins;
  int roundsPlayed;
  int totalScore;

  PlayerStat({
    required this.name,
    this.gamesPlayed = 0,
    this.gameWins = 0,
    this.roundsPlayed = 0,
    this.totalScore = 0,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'gamesPlayed': gamesPlayed,
        'gameWins': gameWins,
        'roundsPlayed': roundsPlayed,
        'totalScore': totalScore,
      };

  factory PlayerStat.fromJson(Map<String, dynamic> json) => PlayerStat(
        name: json['name'] as String,
        gamesPlayed: (json['gamesPlayed'] as num?)?.toInt() ?? 0,
        gameWins: (json['gameWins'] as num?)?.toInt() ?? 0,
        roundsPlayed: (json['roundsPlayed'] as num?)?.toInt() ?? 0,
        totalScore: (json['totalScore'] as num?)?.toInt() ?? 0,
      );
}

class GameStats {
  int totalGamesPlayed;
  int totalRoundsPlayed;
  int innocentWins;
  int spyWins;
  int whiteSoloWins;
  Map<String, PlayerStat> playerStats;

  GameStats({
    this.totalGamesPlayed = 0,
    this.totalRoundsPlayed = 0,
    this.innocentWins = 0,
    this.spyWins = 0,
    this.whiteSoloWins = 0,
    Map<String, PlayerStat>? playerStats,
  }) : playerStats = playerStats ?? {};

  Map<String, dynamic> toJson() => {
        'totalGamesPlayed': totalGamesPlayed,
        'totalRoundsPlayed': totalRoundsPlayed,
        'innocentWins': innocentWins,
        'spyWins': spyWins,
        'whiteSoloWins': whiteSoloWins,
        'playerStats': playerStats.map((k, v) => MapEntry(k, v.toJson())),
      };

  factory GameStats.fromJson(Map<String, dynamic> json) {
    final rawPlayers = (json['playerStats'] as Map<String, dynamic>?) ?? {};
    return GameStats(
      totalGamesPlayed: (json['totalGamesPlayed'] as num?)?.toInt() ?? 0,
      totalRoundsPlayed: (json['totalRoundsPlayed'] as num?)?.toInt() ?? 0,
      innocentWins: (json['innocentWins'] as num?)?.toInt() ?? 0,
      spyWins: (json['spyWins'] as num?)?.toInt() ?? 0,
      whiteSoloWins: (json['whiteSoloWins'] as num?)?.toInt() ?? 0,
      playerStats: rawPlayers.map(
        (k, v) => MapEntry(k, PlayerStat.fromJson(v as Map<String, dynamic>)),
      ),
    );
  }
}