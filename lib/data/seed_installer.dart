// seed_installer.dart
// -----------------------------------------------------------------------
// Uygulamayla gelen hazır SQLite dosyasını (assets/db/seed.db) telefonun
// dosya sistemine kurar ve sürüm yükseldiğinde güvenle günceller.
//
// Neden kopyalama? SQLite dosyası Flutter asset paketinin içinden doğrudan
// açılamaz; önce gerçek bir dosya olarak diske yazılmalıdır.
//
// Sürüm: SQLite dosya başlığında (ofset 60, 4 bayt, big-endian) "user_version"
// saklanır. tools/pg_to_sqlite.py --user-version N ile yazdığınız N burada
// okunur; ayrı bir sürüm dosyası gerekmez.
//
// KURAL: Bu dosya SALT OKUNUR referans verisi içindir ve salt okunur
// açılmalıdır. Kullanıcı verisi (istatistik, kayıtlı oyun, gruplar) ayrı
// bir veritabanında durur; böylece sürüm yükseltmesi kullanıcı verisini
// ASLA silmez.
//
// Saf Dart (dart:io): Flutter'a bağımlı değildir, birim testle doğrulanır.

import 'dart:io';

enum SeedInstallAction { installed, upgraded, reinstalled, upToDate }

class SeedInstallResult {
  final File file;
  final SeedInstallAction action;
  final int version;
  const SeedInstallResult(this.file, this.action, this.version);
}

const List<int> _sqliteMagic = [
  0x53, 0x51, 0x4c, 0x69, 0x74, 0x65, 0x20, 0x66, // "SQLite f"
  0x6f, 0x72, 0x6d, 0x61, 0x74, 0x20, 0x33, 0x00, // "ormat 3\0"
];

/// SQLite dosya başlığından user_version'ı okur. Geçerli bir SQLite
/// başlığı değilse null döner.
int? readSqliteUserVersion(List<int> bytes) {
  if (bytes.length < 64) return null;
  for (var i = 0; i < _sqliteMagic.length; i++) {
    if (bytes[i] != _sqliteMagic[i]) return null;
  }
  return (bytes[60] << 24) | (bytes[61] << 16) | (bytes[62] << 8) | bytes[63];
}

class SeedInstaller {
  final Directory directory;
  final String fileName;

  /// Asset baytlarını yükler (Flutter'da rootBundle.load).
  final Future<List<int>> Function() loadAsset;

  const SeedInstaller({
    required this.directory,
    required this.fileName,
    required this.loadAsset,
  });

  File get _target => File('${directory.path}${Platform.pathSeparator}$fileName');
  File get _temp => File('${_target.path}.tmp');

  /// Kurulu sürümü döndürür; dosya yok ya da bozuksa null.
  int? installedVersion() {
    final f = _target;
    if (!f.existsSync()) return null;
    RandomAccessFile? raf;
    try {
      raf = f.openSync();
      return readSqliteUserVersion(raf.readSync(64));
    } on FileSystemException {
      return null;
    } finally {
      raf?.closeSync();
    }
  }

  /// Dosya yoksa/bozuksa/eskiyse asset'ten kurar.
  ///
  /// [expectedVersion] verilirse ve kurulu sürüm aynıysa asset HİÇ yüklenmez
  /// (her açılışta megabaytlarca veriyi okumamak için). Sürüm yükseltince
  /// bu değeri de, --user-version ile aynı şekilde, yükseltmeyi unutmayın.
  Future<SeedInstallResult> ensureInstalled({int? expectedVersion}) async {
    await directory.create(recursive: true);
    if (_temp.existsSync()) _temp.deleteSync(); // yarım kalmış kopya

    final current = installedVersion();
    if (current != null && expectedVersion != null && current >= expectedVersion) {
      return SeedInstallResult(_target, SeedInstallAction.upToDate, current);
    }

    final bytes = await loadAsset();
    final assetVersion = readSqliteUserVersion(bytes);
    if (assetVersion == null) {
      throw const FormatException(
        'Seed asset geçerli bir SQLite dosyası değil (Git LFS işaretçisi ya da bozuk dosya olabilir).',
      );
    }
    if (expectedVersion != null && assetVersion != expectedVersion) {
      throw StateError(
        'Seed sürüm uyuşmazlığı: asset=$assetVersion, beklenen=$expectedVersion. '
        'Kodda beklenen sürümü ya da --user-version değerini eşitleyin.',
      );
    }

    final existed = _target.existsSync();
    if (current != null && current >= assetVersion) {
      return SeedInstallResult(_target, SeedInstallAction.upToDate, current);
    }

    // Atomik kurulum: önce geçici dosyaya yaz, sonra yeniden adlandır.
    await _temp.writeAsBytes(bytes, flush: true);
    if (existed) _target.deleteSync();
    await _temp.rename(_target.path);

    final action = current == null
        ? (existed ? SeedInstallAction.reinstalled : SeedInstallAction.installed)
        : SeedInstallAction.upgraded;
    return SeedInstallResult(_target, action, assetVersion);
  }
}
