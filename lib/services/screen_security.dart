import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android'de ekran görüntüsü ve son uygulamalar önizlemesini yalnızca
/// hassas ekranlar (kart dağıtımı) açıkken engelleyen MethodChannel sarmalayıcısı.
class ScreenSecurity {
  ScreenSecurity._();

  static const MethodChannel _channel =
      MethodChannel('com.casusoyunu/screen_security');

  static int _activeLocks = 0;

  @visibleForTesting
  static void resetForTest() {
    _activeLocks = 0;
  }

  static Future<void> enable() async {
    _activeLocks++;
    if (_activeLocks == 1) {
      await _setNativeSecure(true);
    }
  }

  static Future<void> disable() async {
    if (_activeLocks == 0) return;
    _activeLocks--;
    if (_activeLocks == 0) {
      await _setNativeSecure(false);
    }
  }

  static Future<void> _setNativeSecure(bool enabled) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('setSecure', {'enabled': enabled});
    } on MissingPluginException {
      // Birim/widget testleri veya kanalın kayıtlı olmadığı ortamlarda yoksay.
    } on PlatformException catch (e) {
      debugPrint('ScreenSecurity error: ${e.message}');
    }
  }
}