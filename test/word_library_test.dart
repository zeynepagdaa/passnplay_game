import 'package:flutter_test/flutter_test.dart';
import 'package:casus_oyunu/models/word_library.dart';

void main() {
  const sampleBuiltin = [
    ['Elma', 'Armut'],
    ['Güneş', 'Ay'],
    ['Deniz', 'Göl'],
  ];

  group('WordLibrary doğrulama ve çakışma kuralları', () {
    test('Geçerli çift eklenir; boş, aynı veya mevcut çakışan çiftler reddedilir', () {
      final lib = WordLibrary(builtinSource: sampleBuiltin);
      expect(lib.length, equals(3));

      expect(lib.addPair('Kahve', 'Çay'), isNull);
      expect(lib.length, equals(4));
      expect(lib.userPairCount, equals(1));

      // Boş veya aynı kelime
      expect(lib.addPair('', 'Masa'), isNotNull);
      expect(lib.addPair('Masa', 'MASA'), isNotNull);

      // Türkçe İ/I normalizasyonu ile aynı ana kelime engeli
      expect(lib.addPair('elma', 'Portakal'), isNotNull);
      expect(lib.addPair('KAHVE', 'Süt'), isNotNull);

      // Ters sıra çift engeli
      expect(lib.addPair('Armut', 'Elma'), isNotNull);
    });

    test('Dahili ve kullanıcı çiftlerini düzenleme (replacePair)', () {
      final lib = WordLibrary(builtinSource: sampleBuiltin);
      final elma = lib.pairs.firstWhere((p) => p.mainWord == 'Elma');

      expect(lib.replacePair(elma.id, 'Çilek', 'Kiraz'), isNull);
      expect(lib.removedBuiltinCount, equals(1));
      expect(lib.userPairCount, equals(1));
      expect(lib.pairs.any((p) => p.mainWord == 'Elma'), isFalse);
      expect(lib.pairs.any((p) => p.mainWord == 'Çilek'), isTrue);
    });
  });

  group('Delta serileştirme, tekrar temizleme ve sıfırlama', () {
    test('toJson / fromJson yalnızca silinen dahili ve eklenen kullanıcı çiftlerini korur', () {
      final lib = WordLibrary(builtinSource: sampleBuiltin);
      final gunes = lib.pairs.firstWhere((p) => p.mainWord == 'Güneş');

      lib.removePair(gunes.id);
      lib.addPair('Keman', 'Piyano');

      final restored = WordLibrary.fromJson(
        lib.toJson(),
        builtinSource: sampleBuiltin,
      );

      expect(restored.length, equals(3)); // 3 - 1 + 1
      expect(restored.removedBuiltinCount, equals(1));
      expect(restored.userPairCount, equals(1));
      expect(restored.pairs.any((p) => p.mainWord == 'Güneş'), isFalse);
      expect(restored.pairs.any((p) => p.mainWord == 'Keman'), isTrue);
    });

    test('Silinen dahili çift restorePair ve resetToDefault ile geri gelir', () {
      final lib = WordLibrary(builtinSource: sampleBuiltin);
      final deniz = lib.pairs.firstWhere((p) => p.mainWord == 'Deniz');

      final removed = lib.removePair(deniz.id);
      expect(removed, isNotNull);
      expect(lib.length, equals(2));

      lib.restorePair(removed!);
      expect(lib.length, equals(3));
      expect(lib.removedBuiltinCount, equals(0));

      lib.removePair(deniz.id);
      lib.addPair('Kalem', 'Silgi');
      lib.resetToDefault();

      expect(lib.length, equals(3));
      expect(lib.isModified, isFalse);
    });

    test('Tekrar eden ana kelime veya ters çiftler tespit edilip temizlenir', () {
      final lib = WordLibrary(builtinSource: [
        ['Çay', 'Kahve'],
        ['ÇAY', 'Ihlamur'], // Aynı ana kelime
        ['Kahve', 'Çay'], // Ters çift
      ]);

      final dupes = lib.findDuplicates();
      expect(dupes.length, equals(2));

      final removedCount = lib.removeDuplicates();
      expect(removedCount, equals(2));
      expect(lib.length, equals(1));
    });
  });
}