import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'seed_installer.dart';

class SeedDatabase {
  
  static const String assetPath = 'assets/db/seed.db';

  /// tools/pg_to_sqlite.py --user-version ile BİREBİR aynı olmalı.
  /// Seed verisini her güncelleyişinizde ikisini birlikte arttır !!!!
  static const int version = 1;

  
  static Future<File> ensureInstalled() async {
    final dir = await getApplicationSupportDirectory();

    if (kDebugMode) {
      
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
