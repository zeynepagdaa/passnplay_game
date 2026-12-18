import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:casus_oyunu/data/seed_installer.dart';

/// Geçerli bir SQLite başlığı + verilen user_version ile sahte dosya baytları.
List<int> fakeSqlite(int version, {int size = 4096, int fill = 0}) {
  final b = List<int>.filled(size, fill);
  const magic = [0x53, 0x51, 0x4c, 0x69, 0x74, 0x65, 0x20, 0x66, 0x6f, 0x72, 0x6d, 0x61, 0x74, 0x20, 0x33, 0x00];
  for (var i = 0; i < magic.length; i++) {
    b[i] = magic[i];
  }
  b[60] = (version >> 24) & 0xff;
  b[61] = (version >> 16) & 0xff;
  b[62] = (version >> 8) & 0xff;
  b[63] = version & 0xff;
  return b;
}

void main() {
  late Directory dir;

  Directory fresh() => Directory.systemTemp.createTempSync('seed_test_');

  SeedInstaller make(Directory d, List<int> Function() asset, {void Function()? onLoad}) {
    return SeedInstaller(
      directory: d,
      fileName: 'seed.db',
      loadAsset: () async {
        onLoad?.call();
        return asset();
      },
    );
  }

  group('readSqliteUserVersion', () {
    test('Geçerli başlıktan sürümü okur (büyük değerler dahil)', () {
      expect(readSqliteUserVersion(fakeSqlite(1)), equals(1));
      expect(readSqliteUserVersion(fakeSqlite(3)), equals(3));
      expect(readSqliteUserVersion(fakeSqlite(0x01020304)), equals(0x01020304));
    });

    test('Geçersiz girdiler null döner', () {
      expect(readSqliteUserVersion(<int>[]), isNull);
      expect(readSqliteUserVersion(List<int>.filled(63, 0)), isNull);
      expect(readSqliteUserVersion(List<int>.filled(200, 7)), isNull);
      final lfs = 'version https://git-lfs.github.com/spec/v1\noid sha256:abc\nsize 123\n'.codeUnits;
      expect(readSqliteUserVersion([...lfs, ...List<int>.filled(100, 0)]), isNull);
    });
  });

  group('SeedInstaller', () {
    test('İlk açılışta kurar', () async {
      dir = fresh();
      final bytes = fakeSqlite(1, fill: 9);
      final r = await make(dir, () => bytes).ensureInstalled(expectedVersion: 1);
      expect(r.action, equals(SeedInstallAction.installed));
      expect(r.version, equals(1));
      expect(r.file.readAsBytesSync(), equals(bytes));
      expect(File('${r.file.path}.tmp').existsSync(), isFalse);
      dir.deleteSync(recursive: true);
    });

    test('Sürüm aynıysa asset HİÇ yüklenmez (hızlı açılış)', () async {
      dir = fresh();
      var loads = 0;
      final inst = make(dir, () => fakeSqlite(2), onLoad: () => loads++);
      await inst.ensureInstalled(expectedVersion: 2);
      expect(loads, equals(1));
      final r = await inst.ensureInstalled(expectedVersion: 2);
      expect(r.action, equals(SeedInstallAction.upToDate));
      expect(loads, equals(1)); // ikinci çağrıda yüklenmedi
      dir.deleteSync(recursive: true);
    });

    test('Sürüm yükselince günceller ve içeriği değiştirir', () async {
      dir = fresh();
      await make(dir, () => fakeSqlite(1, fill: 1)).ensureInstalled(expectedVersion: 1);
      final v2 = fakeSqlite(2, fill: 2);
      final r = await make(dir, () => v2).ensureInstalled(expectedVersion: 2);
      expect(r.action, equals(SeedInstallAction.upgraded));
      expect(r.version, equals(2));
      expect(r.file.readAsBytesSync(), equals(v2));
      dir.deleteSync(recursive: true);
    });

    test('Bozuk kurulu dosya yeniden kurulur', () async {
      dir = fresh();
      final target = File('${dir.path}${Platform.pathSeparator}seed.db')..writeAsBytesSync(List<int>.filled(500, 0xAB));
      final good = fakeSqlite(1);
      final r = await make(dir, () => good).ensureInstalled(expectedVersion: 1);
      expect(r.action, equals(SeedInstallAction.reinstalled));
      expect(target.readAsBytesSync(), equals(good));
      dir.deleteSync(recursive: true);
    });

    test('Yarım kalmış .tmp dosyası temizlenir ve kurulum bozulmaz', () async {
      dir = fresh();
      File('${dir.path}${Platform.pathSeparator}seed.db.tmp').writeAsBytesSync([1, 2, 3]);
      final r = await make(dir, () => fakeSqlite(1)).ensureInstalled(expectedVersion: 1);
      expect(r.action, equals(SeedInstallAction.installed));
      expect(File('${r.file.path}.tmp').existsSync(), isFalse);
      dir.deleteSync(recursive: true);
    });

    test('Geçersiz asset FormatException fırlatır, kurulu dosyaya dokunmaz', () async {
      dir = fresh();
      final good = fakeSqlite(1, fill: 5);
      final inst = make(dir, () => good);
      await inst.ensureInstalled(expectedVersion: 1);
      final broken = make(dir, () => 'git-lfs pointer'.codeUnits);
      var threw = false;
      try {
        await broken.ensureInstalled(expectedVersion: 2);
      } on FormatException {
        threw = true;
      }
      expect(threw, isTrue);
      expect(File('${dir.path}${Platform.pathSeparator}seed.db').readAsBytesSync(), equals(good));
      dir.deleteSync(recursive: true);
    });

    test('Beklenen sürüm ile asset sürümü uyuşmazsa StateError, kurulu dosya korunur', () async {
      dir = fresh();
      final v1 = fakeSqlite(1, fill: 5);
      await make(dir, () => v1).ensureInstalled(expectedVersion: 1);
      var threw = false;
      try {
        await make(dir, () => fakeSqlite(2)).ensureInstalled(expectedVersion: 3);
      } on StateError {
        threw = true;
      }
      expect(threw, isTrue);
      expect(File('${dir.path}${Platform.pathSeparator}seed.db').readAsBytesSync(), equals(v1));
      dir.deleteSync(recursive: true);
    });

    test('expectedVersion yokken kurulu dosya daha yeniyse düşürülmez', () async {
      dir = fresh();
      await make(dir, () => fakeSqlite(5)).ensureInstalled();
      final r = await make(dir, () => fakeSqlite(2)).ensureInstalled();
      expect(r.action, equals(SeedInstallAction.upToDate));
      expect(r.version, equals(5));
      dir.deleteSync(recursive: true);
    });

    test('Klasör yoksa oluşturulur', () async {
      dir = fresh();
      final nested = Directory('${dir.path}${Platform.pathSeparator}a${Platform.pathSeparator}b');
      final r = await make(nested, () => fakeSqlite(1)).ensureInstalled(expectedVersion: 1);
      expect(r.file.existsSync(), isTrue);
      dir.deleteSync(recursive: true);
    });
  });
}
