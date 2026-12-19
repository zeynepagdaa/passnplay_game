// test/voting_flow_test.dart
import 'package:flutter_test/flutter_test.dart';

import 'package:casus_oyunu/logic/voting_flow.dart';

void main() {
  const active = {'a', 'b', 'c', 'd'};
  const none = <String>{};

  VotingFlow flowWithVoter([String voter = 'a']) {
    final f = VotingFlow();
    expect(f.selectVoter(voter, activeIds: active, votedIds: none), isNull);
    return f;
  }

  group('Seçmen seçimi', () {
    test('Başlangıçta seçmen seçim adımındadır', () {
      final f = VotingFlow();
      expect(f.isPickingVoter, isTrue);
      expect(f.hasPendingTarget, isFalse);
    });

    test('Geçerli seçmen seçilir ve hedef adımına geçilir', () {
      final f = flowWithVoter('b');
      expect(f.voterId, equals('b'));
      expect(f.isPickingVoter, isFalse);
    });

    test('Oy kullanmış seçmen reddedilir', () {
      final f = VotingFlow();
      expect(f.selectVoter('a', activeIds: active, votedIds: {'a'}),
          equals(VoteSelectionError.alreadyVoted));
      expect(f.isPickingVoter, isTrue);
    });

    test('Oylamada olmayan (elenmiş) oyuncu reddedilir', () {
      final f = VotingFlow();
      expect(f.selectVoter('z', activeIds: active, votedIds: none),
          equals(VoteSelectionError.notActive));
    });

    test('Seçmen değiştirilince bekleyen hedef temizlenir', () {
      final f = flowWithVoter('a');
      f.selectTarget('b', allowedTargetIds: active);
      f.selectVoter('c', activeIds: active, votedIds: none);
      expect(f.voterId, equals('c'));
      expect(f.hasPendingTarget, isFalse);
    });
  });

  group('Hedef seçimi ve onay', () {
    test('Hedefe dokunmak oyu VERMEZ, sadece onay bekler', () {
      final f = flowWithVoter();
      expect(f.selectTarget('b', allowedTargetIds: active), isNull);
      expect(f.hasPendingTarget, isTrue);
      expect(f.pendingTargetId, equals('b'));
      expect(f.voterId, equals('a')); // hâlâ aynı seçmen
    });

    test('Başka hedefe dokunmak seçimi değiştirir', () {
      final f = flowWithVoter();
      f.selectTarget('b', allowedTargetIds: active);
      f.selectTarget('c', allowedTargetIds: active);
      expect(f.pendingTargetId, equals('c'));
    });

    test('Seçmen yokken hedef seçilemez', () {
      expect(VotingFlow().selectTarget('b', allowedTargetIds: active),
          equals(VoteSelectionError.noVoter));
    });

    test('Kendine oy verilemez ve mevcut seçim bozulmaz', () {
      final f = flowWithVoter('a');
      f.selectTarget('b', allowedTargetIds: active);
      expect(f.selectTarget('a', allowedTargetIds: active),
          equals(VoteSelectionError.self));
      expect(f.pendingTargetId, equals('b'));
    });

    test('Yeniden oylamada aday olmayana oy verilemez', () {
      final f = flowWithVoter('a');
      expect(f.selectTarget('d', allowedTargetIds: {'b', 'c'}),
          equals(VoteSelectionError.notAllowed));
      expect(f.hasPendingTarget, isFalse);
    });

    test('confirm: oyu teslim eder ve akışı sıfırlar', () {
      final f = flowWithVoter('a');
      f.selectTarget('b', allowedTargetIds: active);
      final s = f.confirm();
      expect(s, isNotNull);
      expect(s!.voterId, equals('a'));
      expect(s.targetId, equals('b'));
      expect(f.isPickingVoter, isTrue);
      expect(f.hasPendingTarget, isFalse);
    });

    test('confirm: hedef seçilmeden null döner ve durumu bozmaz', () {
      final f = flowWithVoter('a');
      expect(f.confirm(), isNull);
      expect(f.voterId, equals('a'));
    });

    test('confirm iki kez çağrılırsa ikinci çağrı null (çift oy yok)', () {
      final f = flowWithVoter('a');
      f.selectTarget('b', allowedTargetIds: active);
      expect(f.confirm(), isNotNull);
      expect(f.confirm(), isNull);
    });

    test('cancelTarget sadece hedefi temizler, seçmen kalır', () {
      final f = flowWithVoter('a');
      f.selectTarget('b', allowedTargetIds: active);
      f.cancelTarget();
      expect(f.hasPendingTarget, isFalse);
      expect(f.voterId, equals('a'));
    });
  });

  group('Geri tuşu', () {
    test('Sıra: bekleyen hedef -> seçmen -> üst katman', () {
      final f = flowWithVoter('a');
      f.selectTarget('b', allowedTargetIds: active);

      expect(f.back(), isTrue); // hedef temizlendi
      expect(f.hasPendingTarget, isFalse);
      expect(f.voterId, equals('a'));

      expect(f.back(), isTrue); // seçmen temizlendi
      expect(f.isPickingVoter, isTrue);

      expect(f.back(), isFalse); // artık üst katman (çıkış) işlesin
    });
  });

  group('sanitize (dışarıdan değişen durum)', () {
    test('Seçmen oy kullanmış sayılırsa akış sıfırlanır', () {
      final f = flowWithVoter('a');
      f.selectTarget('b', allowedTargetIds: active);
      f.sanitize(activeIds: active, votedIds: {'a'}, allowedTargetIds: active);
      expect(f.isPickingVoter, isTrue);
      expect(f.hasPendingTarget, isFalse);
    });

    test('Seçmen elenirse akış sıfırlanır', () {
      final f = flowWithVoter('a');
      f.sanitize(activeIds: {'b', 'c'}, votedIds: none, allowedTargetIds: {'b', 'c'});
      expect(f.isPickingVoter, isTrue);
    });

    test('Yeniden oylama başlayınca aday olmayan bekleyen hedef temizlenir, seçmen kalır', () {
      final f = flowWithVoter('a');
      f.selectTarget('d', allowedTargetIds: active);
      f.sanitize(activeIds: active, votedIds: none, allowedTargetIds: {'b', 'c'});
      expect(f.hasPendingTarget, isFalse);
      expect(f.voterId, equals('a'));
    });

    test('Geçerli durumda hiçbir şeyi değiştirmez', () {
      final f = flowWithVoter('a');
      f.selectTarget('b', allowedTargetIds: active);
      f.sanitize(activeIds: active, votedIds: none, allowedTargetIds: active);
      expect(f.voterId, equals('a'));
      expect(f.pendingTargetId, equals('b'));
    });
  });
}
