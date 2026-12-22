import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import '../data/word_repo.dart';
import '../models/player.dart';
import '../models/word_pair.dart';
import '../models/word_library.dart';
import '../models/word_report.dart';
import '../models/game_state.dart';
import '../models/saved_groups.dart';
import '../models/game_stats.dart';
import '../engine/game_engine.dart';
import '../engine/spy_distribution.dart';
import '../engine/game_snapshot.dart';
import '../engine/builtin_word_pairs.dart';

/// Eski sürümlerdeki özel paketler (tek kütüphaneye taşınıp silinir).
const String _legacyCustomPacksPrefsKey = 'custom_word_packs_v1';
const String _wordLibraryPrefsKey = 'word_library_v1';
const String _legacyLibraryMigratedSetting = 'legacy_library_migrated_v1';
const String _wordReportsPrefsKey = 'word_reports_v1';
const String _activeGamePrefsKey = 'active_game_v1';
const int _maxStoredReports = 200;

const String _savedGroupsPrefsKey = 'saved_player_groups_v1';
const String _gameStatsPrefsKey = 'game_stats_v1';
const int roundsPerBlock = 10;

class GameProvider extends ChangeNotifier with WidgetsBindingObserver {
  final List<Player> _players = [];
  late WordLibrary _library;
  WordRepository? _wordRepo;
  final List<WordReport> _reports = [];
  GameSnapshot? _pendingSnapshot;
  late final Future<void> _initFuture;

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

  int get maxSelectableSpyCount =>
      _players.length < minPlayers ? minSpyCount : getMaxSpyCount(_players.length);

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
    WidgetsBinding.instance.addObserver(this);
    _library = WordLibrary(builtinSource: builtinWordPairsSource);
    _initFuture = _initFromDisk();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wordRepo?.close();
    _wordRepo = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _saveActiveGame();
    }
  }

  Future<void> get ready => _initFuture;
  Future<void> flushSaves() => _saveChain;

  Future<void> _saveChain = Future<void>.value();

  void _enqueueWrite(Future<void> Function(SharedPreferences prefs) job) {
    _saveChain = _saveChain.then((_) async {
      try {
        _prefs ??= await SharedPreferences.getInstance();
        await job(_prefs!);
      } catch (_) {}
    });
  }

  Future<void> _initFromDisk() async {
    await _loadLibraryFromDisk();
    await _loadReportsFromDisk();
    await _loadSavedGroupsFromDisk();
    await _loadStatsFromDisk();
    await _loadActiveGameFromDisk();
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
    _commit();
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
  // Kelime Kütüphanesi (seed.db + user.db birleşik; hata durumunda Prefs yedeği)
  // ---------------------------------------------------------------
  WordLibrary get library => _library;
  List<WordPair> get libraryPairs => _library.pairs;
  int get libraryPairCount => _library.length;

  void _refreshLibraryFromRepo() {
    final repo = _wordRepo;
    if (repo == null) return;
    final pairs = repo.loadMergedPairs();
    final userCount = repo.countUserPairs();
    final removedCount = repo.countRemovedBuiltinPairs();
    final builtinTotal = (pairs.length - userCount) + removedCount;
    _library = WordLibrary.fromSnapshot(
      pairs: pairs,
      builtinTotal: builtinTotal,
      removedBuiltinCount: removedCount,
      userPairCount: userCount,
    );
  }

  String? addLibraryPair(
    String mainWord,
    String spyWord, {
    String tag = defaultWordTag,
  }) {
    final effectiveTag = normalizeTag(tag);
    final repo = _wordRepo;
    if (repo != null) {
      final error = _library.validate(mainWord, spyWord, tag: effectiveTag);
      if (error != null) return error;

      final pair = createWordPair(mainWord, spyWord, tag: effectiveTag);
      try {
        repo.addUserPair(pair);
      } on SqliteException {
        return 'Bu etikette aynı ana kelime zaten var.';
      } on ArgumentError catch (e) {
        return e.message.toString();
      }
      _refreshLibraryFromRepo();
      notifyListeners();
      return null;
    }

    final error = _library.addPair(mainWord, spyWord, tag: effectiveTag);
    if (error == null) {
      _persistLibrary();
      notifyListeners();
    }
    return error;
  }

  String? replaceLibraryPair(
    String pairId,
    String mainWord,
    String spyWord, {
    String? tag,
  }) {
    final existing = _library.findById(pairId);
    if (existing == null) return 'Çift bulunamadı.';
    final effectiveTag = normalizeTag(tag ?? existing.tag);

    final repo = _wordRepo;
    if (repo != null) {
      final error = _library.validate(
        mainWord,
        spyWord,
        tag: effectiveTag,
        ignoreId: pairId,
      );
      if (error != null) return error;

      final updated = existing.copyWith(
        mainWord: mainWord.trim(),
        spyWord: spyWord.trim(),
        tag: effectiveTag,
      );
      try {
        if (existing.isBuiltin) {
          repo.editSeedPair(updated);
        } else {
          repo.updateUserPair(updated);
        }
      } on SqliteException {
        return 'Bu etikette aynı ana kelime zaten var.';
      } on ArgumentError catch (e) {
        return e.message.toString();
      }
      _engine?.removeFromPool(pairId);
      _refreshLibraryFromRepo();
      notifyListeners();
      return null;
    }

    final error = _library.replacePair(
      pairId,
      mainWord,
      spyWord,
      tag: effectiveTag,
    );
    if (error == null) {
      _engine?.removeFromPool(pairId);
      _persistLibrary();
      notifyListeners();
    }
    return error;
  }

  WordPair? removeLibraryPair(String pairId) {
    final repo = _wordRepo;
    if (repo != null) {
      final existing = _library.findById(pairId);
      if (existing == null) return null;
      if (existing.isBuiltin) {
        repo.hideSeedPair(pairId);
      } else {
        repo.deleteUserPair(pairId);
      }
      _engine?.removeFromPool(pairId);
      _refreshLibraryFromRepo();
      notifyListeners();
      return existing;
    }

    final removed = _library.removePair(pairId);
    if (removed != null) {
      _engine?.removeFromPool(pairId);
      _persistLibrary();
      notifyListeners();
    }
    return removed;
  }

  void restoreLibraryPair(WordPair pair) {
    final repo = _wordRepo;
    if (repo != null) {
      if (_library.findById(pair.id) != null) return;
      if (_library.findConflict(
            pair.mainWord,
            pair.spyWord,
            tag: pair.tag,
            ignoreId: pair.id,
          ) !=
          null) {
        return;
      }
      try {
        if (pair.isBuiltin) {
          repo.restoreSeedPair(pair);
        } else {
          repo.addUserPair(pair);
        }
      } on SqliteException {
        return;
      } on ArgumentError {
        return;
      }
      _refreshLibraryFromRepo();
      notifyListeners();
      return;
    }

    _library.restorePair(pair);
    _persistLibrary();
    notifyListeners();
  }

  List<DuplicateEntry> findLibraryDuplicates() => _library.findDuplicates();

  int removeLibraryDuplicates() {
    final dups = _library.findDuplicates();
    if (dups.isEmpty) return 0;

    final repo = _wordRepo;
    if (repo != null) {
      for (final d in dups) {
        if (d.remove.isBuiltin) {
          repo.hideSeedPair(d.remove.id);
        } else {
          repo.deleteUserPair(d.remove.id);
        }
        _engine?.removeFromPool(d.remove.id);
      }
      _refreshLibraryFromRepo();
      notifyListeners();
      return dups.length;
    }

    for (final d in dups) {
      _engine?.removeFromPool(d.remove.id);
    }
    final count = _library.removeDuplicates();
    if (count > 0) {
      _persistLibrary();
      notifyListeners();
    }
    return count;
  }

  void resetLibrary() {
    final repo = _wordRepo;
    if (repo != null) {
      repo.resetLibrary();
      _refreshLibraryFromRepo();
      notifyListeners();
      return;
    }
    _library.resetToDefault();
    _persistLibrary();
    notifyListeners();
  }


  void restoreHiddenBuiltinPairs() {
    final repo = _wordRepo;
    if (repo != null) {
      try {
        repo.restoreHiddenSeedPairs();
      } on SqliteException catch (e, st) {
        debugPrint('Gizlenen standart çiftler geri yüklenemedi: $e\n$st');
        return;
      }
      _refreshLibraryFromRepo();
      for (final r in List<WordReport>.from(_reports)) {
        if (!r.removedFromLibrary) continue;
        final isSeedReport = r.isBuiltin == true ||
            (r.isBuiltin == null &&
                (r.pairId != null
                    ? (repo.seedPairExistsById(r.pairId!) ||
                        repo.hasSeedPair(r.mainWord, r.spyWord))
                    : repo.hasSeedPair(r.mainWord, r.spyWord)));
        if (isSeedReport) {
          _markReportRestored(r, notify: false);
        }
      }
      notifyListeners();
      return;
    }

    _library.restoreHiddenBuiltins();
    _persistLibrary();
    for (final r in List<WordReport>.from(_reports)) {
      if (!r.removedFromLibrary) continue;
      final isBuiltinReport = r.isBuiltin == true ||
          (r.isBuiltin == null &&
              _library.pairs.any((p) => p.isBuiltin && p.key == r.pairKey));
      if (isBuiltinReport) {
        _markReportRestored(r, notify: false);
      }
    }
    notifyListeners();
  }

  /// Şikayet edilip paketten çıkarılan bir çifti ID ve etiketiyle geri yükler.
  /// Başarılıysa `null`, çakışma veya hata varsa kısa bir mesaj döner.
  String? restoreReportedWord(WordReport report) {
    final repo = _wordRepo;
    if (repo != null) {
      final pairId = report.pairId;
      final matchesSeedById =
          pairId != null && repo.seedPairExistsById(pairId);
      final isSeedReport = report.isBuiltin == true ||
          matchesSeedById ||
          (report.isBuiltin == null &&
              repo.hasSeedPair(report.mainWord, report.spyWord));

      if (isSeedReport) {
        try {
          if (matchesSeedById) {
            if (_library.findById(pairId) == null) {
              final conflict = _library.findConflict(
                report.mainWord,
                report.spyWord,
                tag: report.tag,
                ignoreId: pairId,
              );
              if (conflict != null) {
                return conflict.isBuiltin
                    ? 'Bu kelime veya çift standart pakette zaten var.'
                    : 'Bu etikette zaten var: "${conflict.mainWord} → ${conflict.spyWord}".';
              }
              repo.restoreSeedPair(
                WordPair(
                  id: pairId,
                  mainWord: report.mainWord,
                  spyWord: report.spyWord,
                  tag: normalizeTag(report.tag),
                  isBuiltin: true,
                ),
              );
            }
          } else {
            // Eski (v1 sıra numaralı) veya pairId içermeyen standart şikayet
            final hiddenSeedId = repo.findHiddenSeedPairId(
              report.mainWord,
              report.spyWord,
            );
            if (hiddenSeedId != null) {
              repo.restoreHiddenSeedPair(hiddenSeedId);
            } else if (!repo.hasSeedPair(report.mainWord, report.spyWord)) {
              return 'Bu standart çift güncel pakette bulunamadı.';
            }
          }
        } on SqliteException {
          return 'Kelime geri yüklenemedi.';
        } on ArgumentError catch (e) {
          return e.message.toString();
        }
        _refreshLibraryFromRepo();
        _markReportRestored(report);
        return null;
      }

      // Kullanıcının eklediği özel çift (ID ve etiket birebir korunur)
      final alreadyExists = pairId != null
          ? _library.findById(pairId) != null
          : _library.pairs.any(
              (p) =>
                  normalizeTr(p.mainWord) == normalizeTr(report.mainWord) &&
                  normalizeTr(p.spyWord) == normalizeTr(report.spyWord),
            );
      if (!alreadyExists) {
        final err = _library.validate(
          report.mainWord,
          report.spyWord,
          tag: report.tag,
          ignoreId: pairId,
        );
        if (err != null) return err;
        try {
          repo.addUserPair(
            createWordPair(
              report.mainWord,
              report.spyWord,
              id: pairId,
              tag: report.tag,
            ),
          );
        } on SqliteException {
          return 'Kelime geri yüklenemedi.';
        } on ArgumentError catch (e) {
          return e.message.toString();
        }
      }
      _refreshLibraryFromRepo();
      _markReportRestored(report);
      return null;
    }

    // SharedPreferences yedek modu
    final restoredBuiltin = _library.restoreHiddenBuiltinByKey(report.pairKey);
    if (!restoredBuiltin && report.isBuiltin != true) {
      final alreadyExists = report.pairId != null
          ? _library.findById(report.pairId!) != null
          : _library.pairs.any(
              (p) =>
                  normalizeTr(p.mainWord) == normalizeTr(report.mainWord) &&
                  normalizeTr(p.spyWord) == normalizeTr(report.spyWord),
            );
      if (!alreadyExists) {
        final err = _library.validate(
          report.mainWord,
          report.spyWord,
          tag: report.tag,
          ignoreId: report.pairId,
        );
        if (err != null) return err;
        _library.restorePair(
          createWordPair(
            report.mainWord,
            report.spyWord,
            id: report.pairId,
            tag: report.tag,
          ),
        );
      }
    }
    _persistLibrary();
    _markReportRestored(report);
    return null;
  }

  void _markReportRestored(WordReport target, {bool notify = true}) {
    var changed = false;
    for (var i = 0; i < _reports.length; i++) {
      final r = _reports[i];
      if (!r.removedFromLibrary) continue;
      final matches = target.pairId != null
          ? r.pairId == target.pairId
          : r.pairKey == target.pairKey;
      if (matches) {
        _reports[i] = r.copyWith(removedFromLibrary: false);
        changed = true;
      }
    }
    if (changed) {
      _persistReports();
    }
    if (notify) {
      notifyListeners();
    }
  }

  Future<void> _loadLibraryFromDisk() async {
    try {
      final repo = await WordRepository.open();
      _wordRepo = repo;
      await _migrateLegacyLibraryToRepo(repo);
      _refreshLibraryFromRepo();
      notifyListeners();
      return;
    } catch (e, st) {
      debugPrint(
        'WordRepository açılamadı, SharedPreferences yedeğine geçiliyor: $e\n$st',
      );
    }
    await _loadLibraryFromPrefs();
  }

  Future<void> _migrateLegacyLibraryToRepo(WordRepository repo) async {
    if (repo.getSetting(_legacyLibraryMigratedSetting) == '1') return;

    _prefs ??= await SharedPreferences.getInstance();
    final rawLibrary = _prefs!.getString(_wordLibraryPrefsKey);
    final rawLegacyPacks = _prefs!.getString(_legacyCustomPacksPrefsKey);

    try {
      if (rawLibrary != null) {
        final decoded = jsonDecode(rawLibrary) as Map<String, dynamic>;
        final removedRaw = decoded['removed'];
        if (removedRaw is List) {
          final removedKeys = removedRaw.whereType<String>().toSet();
          if (removedKeys.isNotEmpty) {
            for (final seedPair in repo.loadMergedPairs()) {
              if (seedPair.isBuiltin && removedKeys.contains(seedPair.key)) {
                repo.hideSeedPair(seedPair.id);
              }
            }
          }
        }

        final addedRaw = decoded['added'];
        if (addedRaw is List) {
          final currentPairs = repo.loadMergedPairs();
          final tempLib = WordLibrary.fromSnapshot(
            pairs: currentPairs,
            builtinTotal: currentPairs.length,
            removedBuiltinCount: repo.countRemovedBuiltinPairs(),
            userPairCount: repo.countUserPairs(),
          );
          for (final item in addedRaw) {
            try {
              final parsed = WordPair.fromJson(item as Map<String, dynamic>);
              if (tempLib.validate(
                    parsed.mainWord,
                    parsed.spyWord,
                    tag: parsed.tag,
                  ) !=
                  null) {
                continue;
              }
              final created = createWordPair(
                parsed.mainWord,
                parsed.spyWord,
                id: parsed.id,
                tag: parsed.tag,
              );
              repo.addUserPair(created);
              tempLib.addPair(
                created.mainWord,
                created.spyWord,
                tag: created.tag,
              );
            } catch (_) {
              continue;
            }
          }
        }
      } else if (rawLegacyPacks != null) {
        final currentPairs = repo.loadMergedPairs();
        final tempLib = WordLibrary.fromSnapshot(
          pairs: currentPairs,
          builtinTotal: currentPairs.length,
          removedBuiltinCount: repo.countRemovedBuiltinPairs(),
          userPairCount: repo.countUserPairs(),
        );
        for (final pack in jsonDecode(rawLegacyPacks) as List<dynamic>) {
          for (final p
              in (pack as Map<String, dynamic>)['pairs'] as List<dynamic>) {
            try {
              final pm = p as Map<String, dynamic>;
              final main = pm['mainWord'] as String;
              final spy = pm['spyWord'] as String;
              if (tempLib.validate(main, spy, tag: defaultWordTag) != null) {
                continue;
              }
              final created = createWordPair(main, spy, tag: defaultWordTag);
              repo.addUserPair(created);
              tempLib.addPair(main, spy, tag: defaultWordTag);
            } catch (_) {
              continue;
            }
          }
        }
      }
      repo.setSetting(_legacyLibraryMigratedSetting, '1');
    } catch (e, st) {
      debugPrint('Eski kelime kütüphanesi taşıma hatası: $e\n$st');
    }
  }

  Future<void> _loadLibraryFromPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_wordLibraryPrefsKey);
    if (raw != null) {
      try {
        _library = WordLibrary.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
          builtinSource: builtinWordPairsSource,
        );
        notifyListeners();
      } catch (_) {}
      return;
    }
    await _migrateLegacyPacks();
  }

  Future<void> _migrateLegacyPacks() async {
    final raw = _prefs!.getString(_legacyCustomPacksPrefsKey);
    if (raw == null) return;
    try {
      final rows = <List<String>>[];
      for (final pack in jsonDecode(raw) as List<dynamic>) {
        for (final p in (pack as Map<String, dynamic>)['pairs'] as List<dynamic>) {
          final pm = p as Map<String, dynamic>;
          rows.add([pm['mainWord'] as String, pm['spyWord'] as String]);
        }
      }
      _library.importPairs(rows);
      await _persistLibrary();
      await _prefs!.remove(_legacyCustomPacksPrefsKey);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persistLibrary() {
    final payload = jsonEncode(_library.toJson());
    _enqueueWrite((p) => p.setString(_wordLibraryPrefsKey, payload));
    return _saveChain;
  }

  // ---------------------------------------------------------------
  // Kelime Şikayetleri
  // ---------------------------------------------------------------
  List<WordReport> get wordReports => List.unmodifiable(_reports);

  WordReport reportWord({
    required WordPair pair,
    required String reason,
    String note = '',
    bool removeFromLibrary = false,
  }) {
    final report = WordReport(
      pairKey: pair.key,
      pairId: pair.id,
      mainWord: pair.mainWord,
      spyWord: pair.spyWord,
      tag: normalizeTag(pair.tag),
      isBuiltin: pair.isBuiltin,
      reason: reason,
      note: note.trim(),
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      removedFromLibrary: removeFromLibrary,
    );
    _reports.insert(0, report);
    if (_reports.length > _maxStoredReports) {
      _reports.removeRange(_maxStoredReports, _reports.length);
    }
    _persistReports();
    if (removeFromLibrary) {
      removeLibraryPair(pair.id);
    } else {
      notifyListeners();
    }
    return report;
  }

  Future<void> _loadReportsFromDisk() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_wordReportsPrefsKey);
    if (raw == null) return;
    try {
      _reports
        ..clear()
        ..addAll((jsonDecode(raw) as List<dynamic>)
            .map((e) => WordReport.fromJson(e as Map<String, dynamic>)));
    } catch (_) {}
  }

  Future<void> _persistReports() {
    final payload = jsonEncode(_reports.map((r) => r.toJson()).toList());
    _enqueueWrite((p) => p.setString(_wordReportsPrefsKey, payload));
    return _saveChain;
  }

  // ---------------------------------------------------------------
  // Aktif Oyun Kaydı (anlık görüntü)
  // ---------------------------------------------------------------
  void _saveActiveGame() {
    String? payload;
    try {
      final e = _engine;
      if (e != null && e.getState().status != GameStatus.finished) {
        payload = GameSnapshot(
          savedAtMs: DateTime.now().millisecondsSinceEpoch,
          engine: e.toJson(),
          spyMode: _selectedSpyMode.name,
          isDiscussionRoundComplete: _isDiscussionRoundComplete,
          statsRecorded: _currentGameStatsRecorded,
        ).encode();
      }
    } catch (_) {
      return;
    }
    _enqueueWrite((p) async {
      if (payload == null) {
        await p.remove(_activeGamePrefsKey);
      } else {
        await p.setString(_activeGamePrefsKey, payload);
      }
    });
  }

  void _commit() {
    notifyListeners();
    _saveActiveGame();
  }

  Future<void> _loadActiveGameFromDisk() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_activeGamePrefsKey);
    if (raw == null) return;
    final snap = GameSnapshot.tryDecode(raw);
    if (snap == null) {
      _enqueueWrite((p) => p.remove(_activeGamePrefsKey));
      return;
    }
    _pendingSnapshot = snap;
    notifyListeners();
  }

  bool get hasSavedGame => _pendingSnapshot != null;
  int get savedGameRound => _pendingSnapshot?.roundNumber ?? 0;
  List<String> get savedGamePlayerNames => _pendingSnapshot?.playerNames ?? const [];

  Future<bool> resumeSavedGame() async {
    await _initFuture;
    final snap = _pendingSnapshot;
    if (snap == null) return false;
    try {
      final engine = GameEngine.fromJson(snap.engine, _library.pairs);
      _engine = engine;
      _players
        ..clear()
        ..addAll(engine.players);
      _settings = engine.getState().settings;
      _selectedSpyMode = SpyMode.values.byName(snap.spyMode);
      _isDiscussionRoundComplete = snap.isDiscussionRoundComplete;
      _currentGameStatsRecorded = snap.statsRecorded;
      _pendingSnapshot = null;
      notifyListeners();
      return true;
    } catch (_) {
      await discardSavedGame();
      return false;
    }
  }

  Future<void> discardSavedGame() async {
    _pendingSnapshot = null;
    _enqueueWrite((p) => p.remove(_activeGamePrefsKey));
    await _saveChain;
    notifyListeners();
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
    if (_library.length == 0) {
      return 'Kelime kütüphanesi boş. Kütüphaneye en az bir çift ekleyin.';
    }
    _settings = GameSettings(
      playerCount: _players.length,
      spyMode: _selectedSpyMode,
      spyCount: selectedSpyCount,
    );
    _engine = GameEngine(_players, _settings!, _library.pairs);
    _isDiscussionRoundComplete = false;
    _currentGameStatsRecorded = false;
    _pendingSnapshot = null;
    _commit();
    return null;
  }

  RoundState startNewRound() {
    _isDiscussionRoundComplete = false;
    final round = _engine!.startNewRound(spyMode: _selectedSpyMode);
    _commit();
    return round;
  }

  String? continueNextRound() {
    if (_engine == null) return 'Aktif oyun bulunamadı.';
    try {
      _isDiscussionRoundComplete = false;
      _engine!.startNewRound(spyMode: _selectedSpyMode);
      _commit();
      return null;
    } catch (_) {
      return 'Kütüphanedeki tüm kelimeler tüketildi. Yeni kelime çifti ekleyip devam edebilirsiniz.';
    }
  }

  void confirmCardViewed(String playerId) {
    _engine!.confirmCardViewed(playerId);
    _commit();
  }

  void advanceDiscussionTurn() {
    final round = currentRound;
    if (round == null || _engine == null) return;

    if (round.currentTurnIndex >= round.activeOrder.length - 1) {
      _isDiscussionRoundComplete = true;
      _commit();
    } else {
      _engine!.advanceDiscussionTurn();
      _commit();
    }
  }

  void restartDiscussionTurn() {
    final round = currentRound;
    if (round == null) return;
    round.currentTurnIndex = 0;
    _isDiscussionRoundComplete = false;
    _commit();
  }

  void proceedToVoting() {
    if (_engine == null) return;
    _isDiscussionRoundComplete = false;
    _engine!.proceedToVoting();
    _commit();
  }

  void rerollCurrentRoundWords() {
    if (_engine == null) return;
    _engine!.rerollCurrentRoundWords(spyMode: _selectedSpyMode);
    _commit();
  }

  void submitVote(String voterId, String votedPlayerId) {
    engine?.submitVote(voterId, votedPlayerId);
    _commit();
  }

  void resolveVotingResult() {
    engine?.resolveVotingResult();
    _commit();
  }

  void resolveReveal() {
    _engine!.resolveReveal();
    _commit();
  }

  void submitWhiteCardGuess(String playerId, String guessedWord) {
    _engine!.submitWhiteCardGuess(playerId, guessedWord);
    _commit();
  }

  void finishRound() {
    _engine!.finishRound();
    _isDiscussionRoundComplete = false;
    _commit();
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
    _commit();
  }

  void addPlayerMidGame(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _engine == null) return;

    final player = _engine!.addPlayerMidGame(trimmed);
    _players.add(player);
    _commit();
  }

  void removePlayerMidGame(String playerId) {
    try {
      _engine?.removePlayerMidGame(playerId);
      _players.removeWhere((p) => p.id == playerId);
      _commit();
    } catch (e) {
      rethrow;
    }
  }
}