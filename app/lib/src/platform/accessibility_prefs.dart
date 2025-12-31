import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Reads iOS "Reduce Transparency", which Flutter stable does not expose
/// yet (flutter/flutter#196170). A tiny channel in AppDelegate.swift answers.
/// Any failure falls back to `true`, which selects the opaque bar.
class AccessibilityPrefs {
  static const _channel = MethodChannel('remindam/accessibility');

  static Future<bool> reduceTransparency() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;
    try {
      return await _channel.invokeMethod<bool>('reduceTransparency') ?? true;
    } on Exception {
      return true;
    }
  }
}
