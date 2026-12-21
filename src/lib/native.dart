import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

class InstalledApp {
  final String label;
  final String pkg;
  const InstalledApp(this.label, this.pkg);
}

/// Bridge to the platform side: Kotlin (MainActivity) or Swift (AppDelegate).
/// All state lives natively so the blocker works while the UI is closed.
class Native {
  static const _ch = MethodChannel('focusguard/native');

  static Future<AppState> state() async {
    final s = await _ch.invokeMethod<String>('getState') ?? '{}';
    return AppState.fromJson(jsonDecode(s) as Map<String, dynamic>);
  }

  /// Throws [PlatformException] (code LOCKED) when the lock forbids it.
  static Future<void> saveBlocks(List<Block> blocks) => _ch.invokeMethod(
      'saveBlocks', jsonEncode(blocks.map((b) => b.toJson()).toList()));

  static Future<void> startFocus(Duration d) =>
      _ch.invokeMethod('startFocus', d.inMilliseconds);
  static Future<void> endFocus() => _ch.invokeMethod('endFocus');
  static Future<void> startLock(Duration d) =>
      _ch.invokeMethod('startLock', d.inMilliseconds);
  static Future<void> setOnboarded() => _ch.invokeMethod('setOnboarded');

  // Android
  static Future<void> openAccessibilitySettings() =>
      _ch.invokeMethod('openAccessibilitySettings');
  static Future<void> openAppInfo() => _ch.invokeMethod('openAppInfo');
  static Future<List<InstalledApp>> installedApps() async {
    final l = await _ch.invokeListMethod<Map>('getInstalledApps') ?? [];
    return l
        .map((m) => InstalledApp(m['label'] as String, m['package'] as String))
        .toList();
  }

  // iOS (Screen Time)
  static Future<bool> requestScreenTime() async =>
      await _ch.invokeMethod<bool>('requestAuthorization') ?? false;

  /// Shows Apple's app picker; returns how many apps/categories are chosen.
  static Future<int> pickApps() async =>
      await _ch.invokeMethod<int>('pickApps') ?? 0;
}
