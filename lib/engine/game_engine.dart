import '../models/player.dart';
import '../models/word_pair.dart';
import '../models/card_assignment.dart';
import '../models/game_state.dart';
import 'spy_distribution.dart';
import 'turn_order.dart';
import 'word_selection.dart';

const int scoreInnocentWin = 1;
const int scoreSpyWin = 2;
const int scoreWhiteSoloWin = 3;

/// Üst üste en fazla kaç kez yeniden oylama yapılır. Bu sayıdan sonra yine
/// eşitlik çıkarsa, kilitlenmeyi önlemek için eşit adaylardan biri rastgele elenir.
const int maxTieRevotes = 2;

class GameEngine {
  late final GameState _state;
  final Map<String, Player> _players;
  final List<WordPair> _wordPool;
  final Set<String> _usedPairIds = {};

  GameEngine(List<Player> players, GameSettings settings, List<WordPair> wordPool)
      : _players = {for (final p in players) p.id: p},
        _wordPool = List<WordPair>.of(wordPool) {
    _state = GameState(
      settings: settings,
      players: players.map((p) => p.id).toList(),
    );
  }

  GameState getState() => _state;

  /// Oyuncular (ekleniş sırasıyla).
  List<Player> get players => List.unmodifiable(_players.values);

  Player getPlayer(String playerId) {
    final player = _players[playerId];
    if (player == null) throw StateError('Bilinmeyen oyuncu id: $playerId');
    return player;
  }

  RoundState getCurrentRound() {
    if (_state.currentRoundIndex < 0 ||
        _state.currentRoundIndex >= _state.rounds.length) {
      throw StateError('Aktif bir tur yok. startNewRound() çağırın.');
    }
    return _state.rounds[_state.currentRoundIndex];
  }

  void _assertPhase(RoundPhase expected) {
    final round = getCurrentRound();
    if (round.phase != expected) {
      throw StateError(
          "Geçersiz faz: '$expected' bekleniyordu, mevcut faz '${round.phase}'.");
    }
  }

  SpyModePreference _toPreference(SpyMode mode) {
    switch (mode) {
      case SpyMode.blackOnly:
        return SpyModePreference.blackOnly;
      case SpyMode.whiteOnly:
        return SpyModePreference.whiteOnly;
      case SpyMode.mixed:
        return SpyModePreference.mixed;
    }
  }
//Kütüphaneden silinen kelimeyi oyundan da düşürmek için
  void removeFromPool(String pairId) {
  _wordPool.removeWhere((p) => p.id == pairId);
}

  // -----------------------------------------------------------------
  // 1) TUR BAŞLATMA (SETUP -> DEALING)
  // -----------------------------------------------------------------
  RoundState startNewRound({SpyMode? spyMode, SpyModePreference? spyPreference}) {
    final activeMode = spyMode ?? _state.settings.spyMode;
    final preference = spyPreference ?? _toPreference(activeMode);

    final roundNumber = _state.rounds.length + 1;
    final allPlayers = _players.values.toList();
    final playerIds = allPlayers.map((p) => p.id).toList();

    final wordPair = pickNextWordPair(_wordPool, _usedPairIds);
    _usedPairIds.add(wordPair.id);

    final distribution = calculateSpyDistribution(
      playerIds.length,
      spyCount: _state.settings.spyCount,
      preference: preference,
      maxSpyRatio: _state.settings.maxSpyRatio,
    );
    final selection = pickSpyPlayers(playerIds, distribution);

    final assignments = buildAssignments(
      playerIds,
      wordPair.mainWord,
      wordPair.spyWord,
      selection.blackCardPlayerIds,
      selection.whiteCardPlayerIds,
    );

    final previousRound = _state.rounds.isNotEmpty ? _state.rounds.last : null;
    final turnOrder = getTurnOrder(
      roundNumber,
      allPlayers,
      previousTurnOrder: previousRound?.turnOrder ?? const [],
    );

    final round = RoundState(
      roundNumber: roundNumber,
      wordPair: wordPair,
      assignments: assignments,
      turnOrder: turnOrder,
      activeOrder: List<String>.from(turnOrder),
      spyCount: SpyCount(black: distribution.blackCount, white: distribution.whiteCount),
    );

    _state.rounds.add(round);
    _state.currentRoundIndex = _state.rounds.length - 1;
    _state.status = GameStatus.inProgress;
    return round;
  }

  /// Mevcut turdaki kelime çiftini atlar ve yeni kelimelerle rolleri baştan dağıtır.
  RoundState rerollCurrentRoundWords({SpyMode? spyMode, SpyModePreference? spyPreference}) {
    _assertPhase(RoundPhase.dealing);
    final activeMode = spyMode ?? _state.settings.spyMode;
    final preference = spyPreference ?? _toPreference(activeMode);
    final currentRound = getCurrentRound();

    final newWordPair = pickNextWordPair(_wordPool, _usedPairIds);
    _usedPairIds.add(newWordPair.id);

    final playerIds = _players.keys.toList();

    final distribution = calculateSpyDistribution(
      playerIds.length,
      spyCount: _state.settings.spyCount,
      preference: preference,
      maxSpyRatio: _state.settings.maxSpyRatio,
    );
    final selection = pickSpyPlayers(playerIds, distribution);

    final newAssignments = buildAssignments(
      playerIds,
      newWordPair.mainWord,
      newWordPair.spyWord,
      selection.blackCardPlayerIds,
      selection.whiteCardPlayerIds,
    );

    final updatedRound = RoundState(
      roundNumber: currentRound.roundNumber,
      wordPair: newWordPair,
      assignments: newAssignments,
      turnOrder: currentRound.turnOrder,
      activeOrder: List<String>.from(currentRound.turnOrder),
      spyCount: SpyCount(black: distribution.blackCount, white: distribution.whiteCount),
    );

    _state.rounds[_state.currentRoundIndex] = updatedRound;
    return updatedRound;
  }

  // -----------------------------------------------------------------
  // 2) DEALING FAZI — Pass & Play kart görüntüleme sırası
  // -----------------------------------------------------------------
  String getPlayerAwaitingCardView() {
    _assertPhase(RoundPhase.dealing);
    final round = getCurrentRound();
    return round.turnOrder[round.currentTurnIndex];
  }

  void confirmCardViewed(String playerId) {
    _assertPhase(RoundPhase.dealing);
    final round = getCurrentRound();
    final expected = round.turnOrder[round.currentTurnIndex];
    if (playerId != expected) {
      throw StateError('Sıra bu oyuncuda değil. Beklenen: $expected, gelen: $playerId');
    }
    final assignment = round.assignments.firstWhere((a) => a.playerId == playerId);
    assignment.hasViewed = true;

    round.currentTurnIndex++;
    if (round.currentTurnIndex >= round.turnOrder.length) {
      round.phase = RoundPhase.discussion;
      round.currentTurnIndex = 0;
    }
  }

  // -----------------------------------------------------------------
  // 3) DISCUSSION FAZI — ipucu söyleme sırası (activeOrder üzerinden)
  // -----------------------------------------------------------------
  String getPlayerAwaitingClue() {
    _assertPhase(RoundPhase.discussion);
    final round = getCurrentRound();
    return round.activeOrder[round.currentTurnIndex];
  }

  void advanceDiscussionTurn() {
    _assertPhase(RoundPhase.discussion);
    final round = getCurrentRound();
    round.currentTurnIndex++;
    if (round.currentTurnIndex >= round.activeOrder.length) {
      round.phase = RoundPhase.voting;
      round.currentTurnIndex = 0;
    }
  }

  /// Serbest tartışmayı bitirip doğrudan VOTING fazına geçer.
  void proceedToVoting() {
    _assertPhase(RoundPhase.discussion);
    final round = getCurrentRound();
    round.currentTurnIndex = 0;
    round.phase = RoundPhase.voting;
  }

  // -----------------------------------------------------------------
  // 4) VOTING FAZI
  // -----------------------------------------------------------------
  void submitVote(String voterId, String votedPlayerId) {
    _assertPhase(RoundPhase.voting);
    final round = getCurrentRound();

    if (!round.activeOrder.contains(voterId)) {
      throw StateError('Elenen oyuncu ($voterId) oy kullanamaz.');
    }
    if (!round.activeOrder.contains(votedPlayerId)) {
      throw StateError('Elenen oyuncu ($votedPlayerId) oylanamaz.');
    }
    if (voterId == votedPlayerId) {
      throw StateError('Oyuncu kendine oy veremez.');
    }
    // Yeniden oylamada sadece eşitlikte kalan adaylara oy verilebilir.
    if (round.voteCandidates.isNotEmpty &&
        !round.voteCandidates.contains(votedPlayerId)) {
      throw StateError(
          'Yeniden oylamada sadece eşit oy alan oyunculara oy verilebilir.');
    }

    round.votes[voterId] = votedPlayerId;

    final allVoted = round.activeOrder.every((id) => round.votes.containsKey(id));
    if (allVoted) {
      _finishVoting(round);
    }
  }

  /// Verilen oyları sayar. En yüksek oyu alan tek oyuncu varsa onu eler ve
  /// REVEAL fazına geçer. Eşitlik varsa oylar sıfırlanır ve (sınıra kadar)
  /// sadece eşit adaylar arasında YENİDEN OYLAMA yapılır.
  void _finishVoting(RoundState round) {
    final counts = <String, int>{};
    for (final votedId in round.votes.values) {
      counts[votedId] = (counts[votedId] ?? 0) + 1;
    }
    final maxVotes = counts.values.reduce((a, b) => a > b ? a : b);
    // activeOrder sırasını koruyarak liderleri topla (deterministik sıra).
    final leaders = round.activeOrder
        .where((id) => (counts[id] ?? 0) == maxVotes)
        .toList();

    if (leaders.length == 1) {
      _setEliminated(round, leaders.first);
      return;
    }

    if (round.tieRevoteCount >= maxTieRevotes) {
      // Kilitlenme koruması: eşit adaylardan birini rastgele ele.
      _setEliminated(round, shuffleList(leaders).first);
      return;
    }

    round.tieRevoteCount++;
    round.voteCandidates = leaders;
    round.votes = {};
    round.eliminatedPlayerId = null;
    // phase VOTING olarak kalır.
  }

  void _setEliminated(RoundState round, String playerId) {
    round.eliminatedPlayerId = playerId;
    round.tieRevoteCount = 0;
    round.voteCandidates = [];
    round.phase = RoundPhase.reveal;
  }

  /// Henüz herkes oy vermeden mevcut oylarla sonucu bağlar.
  void resolveVotingResult() {
    _assertPhase(RoundPhase.voting);
    final round = getCurrentRound();

    if (round.votes.isEmpty) {
      throw StateError('Henüz hiç oy kullanılmadı.');
    }
    _finishVoting(round);
  }

  // -----------------------------------------------------------------
  // 5) REVEAL FAZI — oylanan oyuncunun kartı açığa çıkar
  // -----------------------------------------------------------------
  RoundState resolveReveal() {
    _assertPhase(RoundPhase.reveal);
    final round = getCurrentRound();
    final eliminatedId = round.eliminatedPlayerId!;
    final eliminated = _getAssignment(round, eliminatedId);

    switch (eliminated.cardType) {
      case CardType.white:
        // Yakalansa bile ana kelimeyi tahmin etme hakkı vardır.
        round.phase = RoundPhase.whiteGuess;
        return round;
      case CardType.main:
        // Masum biri elendi -> casuslar kazanır.
        round.winner = RoundWinner.spies;
        _applyScoring(round);
        round.phase = RoundPhase.result;
        return round;
      case CardType.black:
        return _afterSpyCaught(round, eliminatedId);
    }
  }

  /// Bir casus (Siyah ya da yanlış tahmin eden Beyaz) yakalandıktan sonraki
  /// ortak akış:
  ///  - Gizli casus kalmadıysa -> MASUMLAR kazanır.
  ///  - Gizli casus kaldı ve masumlar artık casus sayısından fazla değilse
  ///    -> CASUSLAR kazanır.
  ///  - Aksi halde tartışma yeni aktif oyuncularla devam eder.
  RoundState _afterSpyCaught(RoundState round, String caughtId) {
    round.eliminatedPlayerIds.add(caughtId);
    round.activeOrder = round.activeOrder.where((id) => id != caughtId).toList();

    final hiddenSpies = round.assignments
        .where((a) =>
            (a.cardType == CardType.black || a.cardType == CardType.white) &&
            !round.eliminatedPlayerIds.contains(a.playerId))
        .length;

    if (hiddenSpies == 0) {
      round.winner = RoundWinner.innocents;
      _applyScoring(round);
      round.phase = RoundPhase.result;
      return round;
    }

    final innocentsLeft = round.activeOrder.length - hiddenSpies;
    if (innocentsLeft <= hiddenSpies) {
      round.winner = RoundWinner.spies;
      _applyScoring(round);
      round.phase = RoundPhase.result;
      return round;
    }

    round.votes = {};
    round.eliminatedPlayerId = null;
    round.tieRevoteCount = 0;
    round.voteCandidates = [];
    round.currentTurnIndex = 0;
    round.phase = RoundPhase.discussion;
    return round;
  }

  CardAssignment _getAssignment(RoundState round, String playerId) {
    return round.assignments.firstWhere(
      (a) => a.playerId == playerId,
      orElse: () => throw StateError('Atama bulunamadı: $playerId'),
    );
  }

  // -----------------------------------------------------------------
  // 6) WHITE_GUESS FAZI — özel Beyaz Kart kuralı
  // -----------------------------------------------------------------
  RoundState submitWhiteCardGuess(String playerId, String guessedWord) {
    _assertPhase(RoundPhase.whiteGuess);
    final round = getCurrentRound();

    if (round.eliminatedPlayerId != playerId) {
      throw StateError('Sadece elenen Beyaz Kart sahibi ana kelimeyi tahmin edebilir.');
    }

    final isCorrect = normalizeTr(guessedWord) == normalizeTr(round.wordPair.mainWord);

    round.whiteCardGuess =
        WhiteCardGuess(playerId: playerId, guessedWord: guessedWord, isCorrect: isCorrect);

    if (isCorrect) {
      // Doğru tahmin: Beyaz kart turu tek başına kazanır.
      round.winner = RoundWinner.whiteCardSolo;
      _applyScoring(round);
      round.phase = RoundPhase.result;
      return round;
    }

    // Yanlış tahmin: Beyaz kart da yakalanmış bir casus sayılır (Siyah kartla aynı akış).
    return _afterSpyCaught(round, playerId);
  }

  // -----------------------------------------------------------------
  // 7) PUANLAMA (RESULT fazına geçerken bir kez uygulanır)
  // -----------------------------------------------------------------
  void _applyScoring(RoundState round) {
    switch (round.winner) {
      case RoundWinner.innocents:
        for (final a in round.assignments) {
          if (a.cardType == CardType.main) {
            getPlayer(a.playerId).score += scoreInnocentWin;
          }
        }
        break;
      case RoundWinner.spies:
        for (final a in round.assignments) {
          final isSpy = a.cardType == CardType.black || a.cardType == CardType.white;
          final wasCaughtEarlier = round.eliminatedPlayerIds.contains(a.playerId);
          if (isSpy && !wasCaughtEarlier) {
            getPlayer(a.playerId).score += scoreSpyWin;
          }
        }
        break;
      case RoundWinner.whiteCardSolo:
        final guesserId = round.whiteCardGuess!.playerId;
        getPlayer(guesserId).score += scoreWhiteSoloWin;
        break;
      case null:
        break;
    }
  }

  // -----------------------------------------------------------------
  // 8) TUR SONU
  // -----------------------------------------------------------------
  bool finishRound() {
    _assertPhase(RoundPhase.result);
    return true;
  }

  void endGame() {
    _state.status = GameStatus.finished;
  }

  // -----------------------------------------------------------------
  // 9) DİNAMİK OYUNCU YÖNETİMİ (Tur aralarında ekle/çıkar)
  // -----------------------------------------------------------------
  Player addPlayerMidGame(String name) {
    final newPlayer = createPlayer(name);

    _players[newPlayer.id] = newPlayer;
    if (!_state.players.contains(newPlayer.id)) {
      _state.players.add(newPlayer.id);
    }
    return newPlayer;
  }

  void removePlayerMidGame(String playerId) {
    if (_players.length <= 3) {
      throw StateError('Oyunu sürdürmek için en az 3 oyuncu kalmalıdır.');
    }
    _players.remove(playerId);
    _state.players.remove(playerId);
  }

  // -----------------------------------------------------------------
  // 10) KAYIT / GERİ YÜKLEME (anlık görüntü)
  // -----------------------------------------------------------------
  /// Oyunun tam durumunu JSON'a çevirir. Kelime havuzu KAYDEDİLMEZ; sadece
  /// kullanılmış çift kimlikleri ve turun kendi kelime çifti (tur içinde
  /// gömülü) saklanır. Geri yüklerken havuz seçili paketlerden yeniden kurulur.
  Map<String, dynamic> toJson() => {
        'settings': _state.settings.toJson(),
        'players': _players.values.map((p) => p.toJson()).toList(),
        'rounds': _state.rounds.map((r) => r.toJson()).toList(),
        'currentRoundIndex': _state.currentRoundIndex,
        'status': _state.status.name,
        'usedPairIds': _usedPairIds.toList(),
      };

  /// [toJson] çıktısından motoru yeniden kurar. Bozuk veya uyumsuz veride
  /// istisna fırlatır; çağıran bunu yakalayıp kaydı temizlemelidir.
  factory GameEngine.fromJson(Map<String, dynamic> json, List<WordPair> wordPool) {
    final players = (json['players'] as List<dynamic>)
        .map((e) => Player.fromJson(e as Map<String, dynamic>))
        .toList();
    if (players.length < 3) {
      throw const FormatException('Kayıtlı oyunda yeterli oyuncu yok.');
    }

    final settings = GameSettings.fromJson(json['settings'] as Map<String, dynamic>);
    final rounds = (json['rounds'] as List<dynamic>)
        .map((e) => RoundState.fromJson(e as Map<String, dynamic>))
        .toList();
    final index = (json['currentRoundIndex'] as num).toInt();
    if (index < -1 || index >= rounds.length) {
      throw const FormatException('Kayıtlı tur indeksi geçersiz.');
    }

    final engine = GameEngine(players, settings, wordPool);
    if (index >= 0 && rounds[index].phase != RoundPhase.result) {
      final ids = engine._players.keys.toSet();
      final missing = rounds[index].assignments.any((a) => !ids.contains(a.playerId));
      if (missing) {
        throw const FormatException('Kayıtlı turda bilinmeyen oyuncu var.');
      }
    }

    engine._state.rounds.addAll(rounds);
    engine._state.currentRoundIndex = index;
    engine._state.status = GameStatus.values.byName(json['status'] as String);
    engine._usedPairIds.addAll(
      (json['usedPairIds'] as List<dynamic>).map((e) => e as String),
    );
    return engine;
  }
}