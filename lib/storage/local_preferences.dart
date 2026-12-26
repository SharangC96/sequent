import 'package:flutter/services.dart';

/// Tiny key-value persistence abstraction for local app preferences.
///
/// Backed by Android `SharedPreferences` via a native MethodChannel so no
/// third-party plugin dependency is needed.
abstract class LocalPreferences {
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);
}

class PlatformLocalPreferences implements LocalPreferences {
  static const MethodChannel _channel = MethodChannel('com.sequent/prefs');

  @override
  Future<String?> getString(String key) async {
    try {
      return await _channel.invokeMethod<String>('getString', {'key': key});
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> setString(String key, String value) async {
    try {
      await _channel.invokeMethod<void>('setString', {
        'key': key,
        'value': value,
      });
    } on MissingPluginException {
      // Ignore in environments without a native prefs handler (e.g. tests).
    } on PlatformException {
      // Best-effort persistence.
    }
  }
}

/// Simple in-memory implementation for unit and widget tests.
class MemoryLocalPreferences implements LocalPreferences {
  final Map<String, String> _values = {};

  @override
  Future<String?> getString(String key) async => _values[key];

  @override
  Future<void> setString(String key, String value) async {
    _values[key] = value;
  }
}
