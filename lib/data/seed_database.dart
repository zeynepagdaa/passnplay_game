// seed_database.dart — Flutter yapıştırıcısı (asset + uygulama klasörü).
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'seed_installer.dart';

class SeedDatabase {
  /// pubspec.yaml -> flutter: assets: listesinde bulunmalı.
  static const String assetPath = 'assets/db/seed.db';

  /// tools/pg_to_sqlite.py --user-version ile BİREBİR aynı olmalı.
  /// Seed verisini her güncelleyişinizde ikisini birlikte artırın.
  static const int version = 1;

  /// Seed dosyasını kurar (gerekirse günceller) ve dosyayı döndürür.
  /// Dosyayı SALT OKUNUR açın (sqlite3.open(path, mode: OpenMode.readOnly)).
  static Future<File> ensureInstalled() async {
    final dir = await getApplicationSupportDirectory();

    if (kDebugMode) {
      // Geliştirirken sürüm unutulmasını yakala: asset ile sabit uyuşmalı.
      final data = await rootBundle.load(assetPath);
      final assetVersion = readSqliteUserVersion(
        data.buffer.asUint8List(data.offsetInBytes, 64),
      );
      assert(
        assetVersion == version,
        'seed.db user_version ($assetVersion) != SeedDatabase.version ($version)',
      );
    }

    final installer = SeedInstaller(
      directory: dir,
      fileName: 'casus_seed.db',
      loadAsset: () async {
        final data = await rootBundle.load(assetPath);
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      },
    );
    final result = await installer.ensureInstalled(expectedVersion: version);
    return result.file;
  }
}
