// voting_flow.dart
// -----------------------------------------------------------------------
// Oylama ekranının durum mantığı (saf Dart, Flutter'a bağımlı değil).
//
// Akış:  1) Kim oy veriyor?  ->  2) Kimi eliyor?  ->  3) ONAYLA
//
// Neden ayrı bir sınıf? Oy geri alınamaz (son oyla birlikte tur sonuçlanır),
// bu yüzden "yanlışlıkla dokunma" en büyük kullanılabilirlik riskidir. Seçim
// ve onay adımlarının kuralları burada birim testle doğrulanır; ekran sadece
// bu sınıfı çizer.

/// Bir seçimin neden reddedildiği (ekran buna göre mesaj yazar).
enum VoteSelectionError {
  notActive, // elenmiş ya da oylamada olmayan oyuncu
  alreadyVoted, // seçmen zaten oy kullandı
  noVoter, // önce seçmen seçilmemiş
  self, // kendine oy
  notAllowed, // yeniden oylamada aday olmayan oyuncu
}

class VoteSubmission {
  final String voterId;
  final String targetId;
  const VoteSubmission(this.voterId, this.targetId);
}

class VotingFlow {
  String? _voterId;
  String? _pendingTargetId;

  String? get voterId => _voterId;
  String? get pendingTargetId => _pendingTargetId;

  /// 1. adım (seçmen seçimi) mi?
  bool get isPickingVoter => _voterId == null;

  /// Onay bekleyen bir hedef var mı?
  bool get hasPendingTarget => _pendingTargetId != null;

  /// Seçmeni seçer. Başarılıysa null, değilse neden döner.
  VoteSelectionError? selectVoter(
    String id, {
    required Set<String> activeIds,
    required Set<String> votedIds,
  }) {
    if (!activeIds.contains(id)) return VoteSelectionError.notActive;
    if (votedIds.contains(id)) return VoteSelectionError.alreadyVoted;
    _voterId = id;
    _pendingTargetId = null;
    return null;
  }

  /// Hedefi "onay bekliyor" olarak işaretler (oy HENÜZ verilmez).
  /// Başka bir hedefe dokunmak seçimi değiştirir.
  VoteSelectionError? selectTarget(
    String id, {
    required Set<String> allowedTargetIds,
  }) {
    final voter = _voterId;
    if (voter == null) return VoteSelectionError.noVoter;
    if (id == voter) return VoteSelectionError.self;
    if (!allowedTargetIds.contains(id)) return VoteSelectionError.notAllowed;
    _pendingTargetId = id;
    return null;
  }

  /// Onay adımı: oyu teslim edilecek haliyle döndürür ve akışı sıfırlar.
  /// Seçmen ya da hedef eksikse null döner (hiçbir şey değişmez).
  VoteSubmission? confirm() {
    final voter = _voterId;
    final target = _pendingTargetId;
    if (voter == null || target == null) return null;
    reset();
    return VoteSubmission(voter, target);
  }

  /// Sadece bekleyen hedefi temizler ("VAZGEÇ").
  void cancelTarget() => _pendingTargetId = null;

  void reset() {
    _voterId = null;
    _pendingTargetId = null;
  }

  /// Geri tuşu: önce bekleyen hedefi, sonra seçmeni temizler.
  /// true: geri tuşu burada tüketildi, false: üst katman işlesin (çıkış).
  bool back() {
    if (_pendingTargetId != null) {
      _pendingTargetId = null;
      return true;
    }
    if (_voterId != null) {
      _voterId = null;
      return true;
    }
    return false;
  }

  /// Oyun durumu dışarıdan değişirse (eşit oy sonrası yeniden oylama, oyuncu
  /// çıkarma vb.) geçersiz kalan seçimleri temizler. Ekran her çizimde çağırır.
  void sanitize({
    required Set<String> activeIds,
    required Set<String> votedIds,
    required Set<String> allowedTargetIds,
  }) {
    final voter = _voterId;
    if (voter != null && (!activeIds.contains(voter) || votedIds.contains(voter))) {
      reset();
      return;
    }
    final target = _pendingTargetId;
    if (target != null && (!allowedTargetIds.contains(target) || target == voter)) {
      _pendingTargetId = null;
    }
  }
}
