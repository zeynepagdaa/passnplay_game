import 'card_assignment.dart';
import 'word_pair.dart';

enum SpyMode { blackOnly, whiteOnly, mixed }

enum RoundPhase { dealing, discussion, voting, reveal, whiteGuess, result }

enum RoundWinner { innocents, spies, whiteCardSolo }

class WhiteCardGuess {
  final String playerId;
  final String guessedWord;
  final bool isCorrect;

  WhiteCardGuess({
    required this.playerId,
    required this.guessedWord,
    required this.isCorrect,
  });

  Map<String, dynamic> toJson() => {
      'playerId': playerId,
      'guessedWord': guessedWord,
      'isCorrect': isCorrect,
    };

factory WhiteCardGuess.fromJson(Map<String, dynamic> json) => WhiteCardGuess(
      playerId: json['playerId'] as String,
      guessedWord: json['guessedWord'] as String,
      isCorrect: json['isCorrect'] as bool,
    );
}

class SpyCount {
  final int black;
  final int white;
  const SpyCount({required this.black, required this.white});

  Map<String, dynamic> toJson() => {'black': black, 'white': white};

factory SpyCount.fromJson(Map<String, dynamic> json) => SpyCount(
      black: (json['black'] as num).toInt(),
      white: (json['white'] as num).toInt(),
    );
}

class RoundState {
  final int roundNumber;
  final WordPair wordPair;
  final List<CardAssignment> assignments;
  final List<String> turnOrder; // SABİT kart bakma sırası (DEALING için)
  List<String> activeOrder; // AKTİF (henüz elenmemiş) oyuncular — Karma Mod devam kuralı
  int currentTurnIndex;
  RoundPhase phase;
  final SpyCount spyCount;
  Map<String, String> votes; // voterId -> votedPlayerId
  String? eliminatedPlayerId; // bu döngüde EN SON reveal edilen oyuncu
  final List<String> eliminatedPlayerIds; // tur boyunca elenen TÜM oyuncular (kronolojik)
  RoundWinner? winner;
  WhiteCardGuess? whiteCardGuess;
  bool isDiscussionRoundComplete; // ilk konuşma turu tamamlandı mı (ek tur döngüsü için)

  /// Üst üste kaç eşit oy (yeniden oylama) yaşandı. Kesin sonuçta sıfırlanır.
  int tieRevoteCount;

  /// Boş değilse: yeniden oylamadayız ve OY VERİLEBİLECEK adaylar bunlardır
  /// (eşitlikte kalan oyuncular). Boşsa aktif herkes aday olabilir.
  List<String> voteCandidates;

  RoundState({
    required this.roundNumber,
    required this.wordPair,
    required this.assignments,
    required this.turnOrder,
    required this.activeOrder,
    this.currentTurnIndex = 0,
    this.phase = RoundPhase.dealing,
    required this.spyCount,
    Map<String, String>? votes,
    this.eliminatedPlayerId,
    List<String>? eliminatedPlayerIds,
    this.winner,
    this.whiteCardGuess,
    this.isDiscussionRoundComplete = false,
    this.tieRevoteCount = 0,
    List<String>? voteCandidates,
  })  : votes = votes ?? {},
        eliminatedPlayerIds = eliminatedPlayerIds ?? [],
        voteCandidates = voteCandidates ?? [];



      Map<String, dynamic> toJson() => {
        'roundNumber': roundNumber,
        'wordPair': wordPair.toJson(),
        'assignments': assignments.map((a) => a.toJson()).toList(),
        'turnOrder': turnOrder,
        'activeOrder': activeOrder,
        'currentTurnIndex': currentTurnIndex,
        'phase': phase.name,
        'spyCount': spyCount.toJson(),
        'votes': votes,
        'eliminatedPlayerId': eliminatedPlayerId,
        'eliminatedPlayerIds': eliminatedPlayerIds,
        'winner': winner?.name,
        'whiteCardGuess': whiteCardGuess?.toJson(),
        'isDiscussionRoundComplete': isDiscussionRoundComplete,
        'tieRevoteCount': tieRevoteCount,
        'voteCandidates': voteCandidates,
      };

  factory RoundState.fromJson(Map<String, dynamic> json) {
    List<String> strings(String key) =>
        (json[key] as List<dynamic>?)?.map((e) => e as String).toList() ?? [];
    final winnerName = json['winner'] as String?;
    final guess = json['whiteCardGuess'];
    return RoundState(
      roundNumber: (json['roundNumber'] as num).toInt(),
      wordPair: WordPair.fromJson(json['wordPair'] as Map<String, dynamic>),
      assignments: (json['assignments'] as List<dynamic>)
          .map((e) => CardAssignment.fromJson(e as Map<String, dynamic>))
          .toList(),
      turnOrder: strings('turnOrder'),
      activeOrder: strings('activeOrder'),
      currentTurnIndex: (json['currentTurnIndex'] as num).toInt(),
      phase: RoundPhase.values.byName(json['phase'] as String),
      spyCount: SpyCount.fromJson(json['spyCount'] as Map<String, dynamic>),
      votes: (json['votes'] as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, v as String)),
      eliminatedPlayerId: json['eliminatedPlayerId'] as String?,
      eliminatedPlayerIds: strings('eliminatedPlayerIds'),
      winner: winnerName == null ? null : RoundWinner.values.byName(winnerName),
      whiteCardGuess: guess == null
          ? null
          : WhiteCardGuess.fromJson(guess as Map<String, dynamic>),
      isDiscussionRoundComplete:
          (json['isDiscussionRoundComplete'] as bool?) ?? false,
      tieRevoteCount: (json['tieRevoteCount'] as num?)?.toInt() ?? 0,
      voteCandidates: strings('voteCandidates'),
    );
  }
}

class GameSettings {
  final int playerCount;
  final double maxSpyRatio;
  final bool allowMixedMode;
  final SpyMode spyMode;
  final int spyCount;

  const GameSettings({
    required this.playerCount,
    this.maxSpyRatio = 0.30,
    this.allowMixedMode = true,
    required this.spyMode,
    this.spyCount = 1,
  });

  Map<String, dynamic> toJson() => {
        'playerCount': playerCount,
        'maxSpyRatio': maxSpyRatio,
        'allowMixedMode': allowMixedMode,
        'spyMode': spyMode.name,
        'spyCount': spyCount,
      };

  factory GameSettings.fromJson(Map<String, dynamic> json) => GameSettings(
        playerCount: (json['playerCount'] as num).toInt(),
        maxSpyRatio: (json['maxSpyRatio'] as num?)?.toDouble() ?? 0.30,
        allowMixedMode: (json['allowMixedMode'] as bool?) ?? true,
        spyMode: SpyMode.values.byName(json['spyMode'] as String),
        spyCount: (json['spyCount'] as num?)?.toInt() ?? 1,
      );
}

enum GameStatus { setup, inProgress, finished }

class GameState {
  final GameSettings settings;
  final List<String> players; // playerId dizisi
  final List<RoundState> rounds;
  int currentRoundIndex;
  GameStatus status;

  GameState({
    required this.settings,
    required this.players,
    List<RoundState>? rounds,
    this.currentRoundIndex = -1,
    this.status = GameStatus.setup,
  }) : rounds = rounds ?? [];
}