import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/player.dart';
import '../models/word_pack.dart';
import '../models/game_state.dart';
import '../models/saved_groups.dart';
import '../models/game_stats.dart';
import '../engine/game_engine.dart';
import '../engine/spy_distribution.dart';
import '../engine/word_selection.dart';
import '../engine/builtin_word_pack.dart';

const String _customPacksPrefsKey = 'custom_word_packs_v1';
const String _savedGroupsPrefsKey = 'saved_player_groups_v1';
const String _gameStatsPrefsKey = 'game_stats_v1';
const int roundsPerBlock = 10;

class GameProvider extends ChangeNotifier {
  final List<Player> _players = [];
  final List<WordPack> _customPacks = [];
  late final WordPack _builtinPack;
  final Set<String> _selectedPackIds = {};

  GameEngine? _engine;
  GameSettings? _settings;
  SharedPreferences? _prefs;

  final List<SavedGroup> _savedGroups = [];
  GameStats _stats = GameStats();
  bool _currentGameStatsRecorded = false;

  List<SavedGroup> get savedGroups => List.unmodifiable(_savedGroups);
  GameStats get stats => _stats;

  bool get isTenRoundCheckpoint {
    final round = currentRound;
    if (round == null) return false;
    return round.roundNumber % roundsPerBlock == 0;
  }

  /// Oyunda oynanan toplam tur sayısı
  int get playedRoundsCount => _engine?.getState().rounds.length ?? 0;

  // --- 1) Casus Modu Seçimi (Default: Siyah Kart) ---
  SpyMode _selectedSpyMode = SpyMode.blackOnly;
  SpyMode get selectedSpyMode => _selectedSpyMode;

  void setSpyMode(SpyMode mode) {
    _selectedSpyMode = mode;
    notifyListeners();
  }

  // --- 1b) Casus Sayısı (1 .. oyuncu sayısının %30'u) ---
  int _selectedSpyCount = minSpyCount;

  /// Mevcut oyuncu sayısı için seçilebilecek en yüksek casus sayısı (en az 1).
  int get maxSelectableSpyCount =>
      _players.length < minPlayers ? minSpyCount : getMaxSpyCount(_players.length);

  /// Oyuncu sayısı değişse bile her zaman geçerli aralıkta kalan casus sayısı.
  int get selectedSpyCount =>
      _selectedSpyCount.clamp(minSpyCount, maxSelectableSpyCount);

  void setSpyCount(int count) {
    _selectedSpyCount = count.clamp(minSpyCount, maxSelectableSpyCount);
    notifyListeners();
  }

  // --- 2) Tartışma Aşaması Ek Tur Durumu ---
  bool _isDiscussionRoundComplete = false;
  bool get isDiscussionRoundComplete => _isDiscussionRoundComplete;

  GameProvider() {
    _builtinPack = buildBuiltinWordPack();
    _selectedPackIds.add(_builtinPack.id);
    _loadCustomPacksFromDisk();
    _loadSavedGroupsFromDisk();
    _loadStatsFromDisk();
  }

  // ---------------------------------------------------------------
  // Oyuncu Yönetimi (Kurulum ekranı)
  // ---------------------------------------------------------------
  List<Player> get players => List.unmodifiable(_players);

  String? addPlayer(String name) {
    try {
      final player = createPlayer(name);
      _players.add(player);
      notifyListeners();
      return null;
    } on ArgumentError catch (e) {
      return e.message.toString();
    }
  }

  void removePlayer(String playerId) {
    _players.removeWhere((p) => p.id == playerId);
    notifyListeners();
  }

  void clearPlayers() {
    _players.clear();
    notifyListeners();
  }

  // ---------------------------------------------------------------
  // Kayıtlı Grup Yönetimi
  // ---------------------------------------------------------------
  void loadSavedGroup(SavedGroup group) {
    _players.clear();
    for (final name in group.playerNames) {
      _players.add(createPlayer(name));
    }
    notifyListeners();
  }

  String? saveCurrentGroup(String groupName) {
    final trimmed = groupName.trim();
    if (trimmed.isEmpty) return 'Grup adı boş olamaz.';
    if (_players.length < minPlayers) {
      return 'Grup kaydetmek için en az $minPlayers oyuncu gerekir.';
    }

    final group = SavedGroup(
      id: 'group_${DateTime.now().millisecondsSinceEpoch}',
      name: trimmed,
      playerNames: _players.map((p) => p.name).toList(),
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    _savedGroups.insert(0, group);
    _persistSavedGroups();
    notifyListeners();
    return null;
  }

  void deleteSavedGroup(String groupId) {
    _savedGroups.removeWhere((g) => g.id == groupId);
    _persistSavedGroups();
    notifyListeners();
  }

  Future<void> _loadSavedGroupsFromDisk() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_savedGroupsPrefsKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _savedGroups
        ..clear()
        ..addAll(decoded.map((e) => SavedGroup.fromJson(e as Map<String, dynamic>)));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persistSavedGroups() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setString(
      _savedGroupsPrefsKey,
      jsonEncode(_savedGroups.map((g) => g.toJson()).toList()),
    );
  }

  // ---------------------------------------------------------------
  // İstatistik Yönetimi
  // ---------------------------------------------------------------
  void recordRoundStats() {
    final round = currentRound;
    if (round == null || round.winner == null) return;

    _stats.totalRoundsPlayed++;
    switch (round.winner!) {
      case RoundWinner.innocents:
        _stats.innocentWins++;
        break;
      case RoundWinner.spies:
        _stats.spyWins++;
        break;
      case RoundWinner.whiteCardSolo:
        _stats.whiteSoloWins++;
        break;
    }

    for (final p in _players) {
      final key = normalizeTr(p.name);
      final stat = _stats.playerStats.putIfAbsent(
        key,
        () => PlayerStat(name: p.name.trim()),
      );
      stat.roundsPlayed++;
    }
    _persistStats();
  }

  void recordFinalGameStats() {
    if (_currentGameStatsRecorded || _players.isEmpty) return;
    _currentGameStatsRecorded = true;

    _stats.totalGamesPlayed++;
    final sorted = playersByScoreDesc();
    final topScore = sorted.first.score;

    for (final p in _players) {
      final key = normalizeTr(p.name);
      final stat = _stats.playerStats.putIfAbsent(
        key,
        () => PlayerStat(name: p.name.trim()),
      );
      stat.gamesPlayed++;
      stat.totalScore += p.score;
      if (topScore > 0 && p.score == topScore) {
        stat.gameWins++;
      }
    }
    _persistStats();
    notifyListeners();
  }

  Future<void> resetStats() async {
    _stats = GameStats();
    await _persistStats();
    notifyListeners();
  }

  Future<void> _loadStatsFromDisk() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_gameStatsPrefsKey);
    if (raw == null) return;
    try {
      _stats = _migrateStatKeys(
        GameStats.fromJson(jsonDecode(raw) as Map<String, dynamic>),
      );
      notifyListeners();
    } catch (_) {}
  }

  /// Eski sürümler anahtarı toLowerCase() ile üretiyordu (Türkçe İ/I yanlış).
  /// Yüklerken anahtarları normalizeTr ile yeniden üretir; çakışanları birleştirir.
  GameStats _migrateStatKeys(GameStats old) {
    final merged = <String, PlayerStat>{};
    for (final stat in old.playerStats.values) {
      final key = normalizeTr(stat.name);
      final existing = merged[key];
      if (existing == null) {
        merged[key] = stat;
      } else {
        existing.gamesPlayed += stat.gamesPlayed;
        existing.gameWins += stat.gameWins;
        existing.roundsPlayed += stat.roundsPlayed;
        existing.totalScore += stat.totalScore;
      }
    }
    old.playerStats = merged;
    return old;
  }

  Future<void> _persistStats() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setString(_gameStatsPrefsKey, jsonEncode(_stats.toJson()));
  }

  // ---------------------------------------------------------------
  // Kelime Paketi Yönetimi
  // ---------------------------------------------------------------
  WordPack get builtinPack => _builtinPack;
  List<WordPack> get customPacks => List.unmodifiable(_customPacks);
  List<WordPack> get allPacks => [_builtinPack, ..._customPacks];
  Set<String> get selectedPackIds => Set.unmodifiable(_selectedPackIds);

  void togglePackSelected(String packId, bool selected) {
    if (selected) {
      _selectedPackIds.add(packId);
    } else {
      _selectedPackIds.remove(packId);
    }
    notifyListeners();
  }

  String? createCustomPack(String name) {
    try {
      final pack = createUserWordPack(name);
      _customPacks.add(pack);
      _selectedPackIds.add(pack.id);
      _persistCustomPacks();
      notifyListeners();
      return null;
    } on ArgumentError catch (e) {
      return e.message.toString();
    }
  }

  String? addWordPairToPack(String packId, String mainWord, String spyWord) {
    final packIndex = _customPacks.indexWhere((p) => p.id == packId);
    if (packIndex == -1) return 'Paket bulunamadı (dahili kütüphane düzenlenemez).';
    try {
      final pair = createWordPair(mainWord, spyWord, packId);
      _customPacks[packIndex].pairs.add(pair);
      _persistCustomPacks();
      notifyListeners();
      return null;
    } on ArgumentError catch (e) {
      return e.message.toString();
    }
  }

  void removeWordPairFromPack(String packId, String pairId) {
    final pack = _customPacks.firstWhere((p) => p.id == packId, orElse: () => _builtinPack);
    if (!pack.isEditable) return;
    pack.pairs.removeWhere((p) => p.id == pairId);
    _persistCustomPacks();
    notifyListeners();
  }

  void deleteCustomPack(String packId) {
    _customPacks.removeWhere((p) => p.id == packId);
    _selectedPackIds.remove(packId);
    _persistCustomPacks();
    notifyListeners();
  }

  Future<void> _loadCustomPacksFromDisk() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_customPacksPrefsKey);
    if (raw == null) return;
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      _customPacks.clear();
      for (final item in decoded) {
        final map = item as Map<String, dynamic>;
        final pairs = (map['pairs'] as List<dynamic>).map((p) {
          final pm = p as Map<String, dynamic>;
          return WordPair(
            id: pm['id'] as String,
            mainWord: pm['mainWord'] as String,
            spyWord: pm['spyWord'] as String,
            packId: pm['packId'] as String,
          );
        }).toList();
        _customPacks.add(WordPack(
          id: map['id'] as String,
          name: map['name'] as String,
          isCustom: true,
          isEditable: true,
          createdAt: map['createdAt'] as int,
          updatedAt: map['updatedAt'] as int,
          pairs: pairs,
        ));
        _selectedPackIds.add(map['id'] as String);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persistCustomPacks() async {
    _prefs ??= await SharedPreferences.getInstance();
    final encoded = jsonEncode(_customPacks
        .map((pack) => {
              'id': pack.id,
              'name': pack.name,
              'createdAt': pack.createdAt,
              'updatedAt': pack.updatedAt,
              'pairs': pack.pairs
                  .map((p) => {
                        'id': p.id,
                        'mainWord': p.mainWord,
                        'spyWord': p.spyWord,
                        'packId': p.packId,
                      })
                  .toList(),
            })
        .toList());
    await _prefs!.setString(_customPacksPrefsKey, encoded);
  }

  // ---------------------------------------------------------------
  // Oyun Motoru (GameEngine) Köprüsü
  // ---------------------------------------------------------------
  GameEngine? get engine => _engine;
  RoundState? get currentRound {
    final e = _engine;
    if (e == null) return null;
    try {
      return e.getCurrentRound();
    } catch (_) {
      return null;
    }
  }

  int maxSpyCountForCurrentPlayers() {
    if (_players.length < minPlayers) return 0;
    return getMaxSpyCount(_players.length);
  }

  String? startGame() {
    if (_players.length < minPlayers) {
      return 'Oyun en az $minPlayers oyuncu gerektirir.';
    }
    if (_selectedPackIds.isEmpty) {
      return 'En az bir kelime paketi seçmelisiniz.';
    }
    _settings = GameSettings(
      playerCount: _players.length,
      selectedPackIds: _selectedPackIds.toList(),
      spyMode: _selectedSpyMode,
      spyCount: selectedSpyCount,
    );
    _engine = GameEngine(_players, _settings!, _buildPool());
    _isDiscussionRoundComplete = false;
    _currentGameStatsRecorded = false;
    notifyListeners();
    return null;
  }

  List<WordPair> _buildPool() {
    return buildUnifiedWordPool(allPacks, _selectedPackIds.toList());
  }

  RoundState startNewRound() {
    _isDiscussionRoundComplete = false;
    final round = _engine!.startNewRound(spyMode: _selectedSpyMode);
    notifyListeners();
    return round;
  }

  /// 10. turdan sonra devam ederken skorları ve kullanılmış kelimeleri sıfırlamadan yeni tur başlatır.
  String? continueNextRound() {
    if (_engine == null) return 'Aktif oyun bulunamadı.';
    try {
      _isDiscussionRoundComplete = false;
      _engine!.startNewRound(spyMode: _selectedSpyMode);
      notifyListeners();
      return null;
    } catch (_) {
      return 'Seçili paketlerdeki tüm kelimeler tüketildi. Yeni kelime paketi ekleyip devam edebilirsiniz.';
    }
  }

  void confirmCardViewed(String playerId) {
    _engine!.confirmCardViewed(playerId);
    notifyListeners();
  }

  /// Sıralı konuşma modunda sırayı ilerletir; son konuşmacı bitince butonları açar.
  void advanceDiscussionTurn() {
    final round = currentRound;
    if (round == null || _engine == null) return;

    if (round.currentTurnIndex >= round.activeOrder.length - 1) {
      _isDiscussionRoundComplete = true;
      notifyListeners();
    } else {
      _engine!.advanceDiscussionTurn();
      notifyListeners();
    }
  }

  /// 1 Tur Daha Konuş: konuşma sırasını başa sarar.
  void restartDiscussionTurn() {
    final round = currentRound;
    if (round == null) return;
    round.currentTurnIndex = 0;
    _isDiscussionRoundComplete = false;
    notifyListeners();
  }

  /// Oylamaya Geç: tartışmayı bitirip VOTING fazına geçirir.
  void proceedToVoting() {
    if (_engine == null) return;
    _isDiscussionRoundComplete = false;
    _engine!.proceedToVoting();
    notifyListeners();
  }

  /// Kart dağıtımı sırasında kelimeleri/rolleri yeniden dağıtır.
  void rerollCurrentRoundWords() {
    if (_engine == null) return;
    _engine!.rerollCurrentRoundWords(spyMode: _selectedSpyMode);
    notifyListeners();
  }

  void submitVote(String voterId, String votedPlayerId) {
    engine?.submitVote(voterId, votedPlayerId);
    notifyListeners();
  }

  void resolveVotingResult() {
    engine?.resolveVotingResult();
    notifyListeners();
  }

  void resolveReveal() {
    _engine!.resolveReveal();
    notifyListeners();
  }

  void submitWhiteCardGuess(String playerId, String guessedWord) {
    _engine!.submitWhiteCardGuess(playerId, guessedWord);
    notifyListeners();
  }

  void finishRound() {
    _engine!.finishRound();
    _isDiscussionRoundComplete = false;
    notifyListeners();
  }

  List<Player> playersByScoreDesc() {
    final sorted = List<Player>.from(_players);
    sorted.sort((a, b) => b.score - a.score);
    return sorted;
  }

  void resetGame() {
    _engine = null;
    _settings = null;
    _isDiscussionRoundComplete = false;
    _currentGameStatsRecorded = false;
    for (final p in _players) {
      p.score = 0;
    }
    notifyListeners();
  }

  void addPlayerMidGame(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _engine == null) return;

    final player = _engine!.addPlayerMidGame(trimmed);
    _players.add(player);
    notifyListeners();
  }

  void removePlayerMidGame(String playerId) {
    try {
      _engine?.removePlayerMidGame(playerId);
      _players.removeWhere((p) => p.id == playerId);
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }
}