import 'package:flutter/material.dart';

/// One thing to block: a whole app (feature "app") or a section of it.
/// Day numbers follow Dart: Monday = 1 ... Sunday = 7.
class Block {
  final String id;
  final String pkg;
  final String feature; // app | reels | explore | dms | shorts | feed
  final String label; // app name, shown on the block screen
  final bool enabled;
  final String mode; // always | schedule | focus
  final List<int> days;
  final int startMin;
  final int endMin;

  const Block({
    required this.id,
    required this.pkg,
    required this.feature,
    required this.label,
    this.enabled = true,
    this.mode = 'always',
    this.days = const [1, 2, 3, 4, 5],
    this.startMin = 9 * 60,
    this.endMin = 17 * 60,
  });

  static String idFor(String pkg, String feature) => '$pkg:$feature';

  Block copyWith({
    bool? enabled,
    String? mode,
    List<int>? days,
    int? startMin,
    int? endMin,
  }) =>
      Block(
        id: id,
        pkg: pkg,
        feature: feature,
        label: label,
        enabled: enabled ?? this.enabled,
        mode: mode ?? this.mode,
        days: days ?? this.days,
        startMin: startMin ?? this.startMin,
        endMin: endMin ?? this.endMin,
      );

  String get whenText {
    switch (mode) {
      case 'focus':
        return 'During focus sessions';
      case 'schedule':
        return '${daysText(days)} · ${hhmm(startMin)}–${hhmm(endMin)}';
      default:
        return 'Always';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'pkg': pkg,
        'feature': feature,
        'label': label,
        'enabled': enabled,
        'mode': mode,
        'days': days,
        'startMin': startMin,
        'endMin': endMin,
      };

  factory Block.fromJson(Map<String, dynamic> j) => Block(
        id: j['id'] as String,
        pkg: j['pkg'] as String,
        feature: j['feature'] as String? ?? 'app',
        label: j['label'] as String? ?? '',
        enabled: j['enabled'] as bool? ?? true,
        mode: j['mode'] as String? ?? 'always',
        days: (j['days'] as List? ?? const [1, 2, 3, 4, 5, 6, 7])
            .map((e) => (e as num).toInt())
            .toList(),
        startMin: (j['startMin'] as num?)?.toInt() ?? 540,
        endMin: (j['endMin'] as num?)?.toInt() ?? 1020,
      );
}

String hhmm(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

String daysText(List<int> days) {
  final d = List<int>.from(days)..sort();
  if (d.length == 7) return 'Every day';
  if (d.join() == '12345') return 'Weekdays';
  if (d.join() == '67') return 'Weekends';
  const n = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return d.map((e) => n[e - 1]).join(', ');
}

String countdown(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours > 0) return '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  return '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
}

class Feature {
  final String key;
  final String title;
  final String hint;
  final IconData icon;
  const Feature(this.key, this.title, this.hint, this.icon);
}

class TargetApp {
  final String pkg;
  final String name;
  final IconData icon;
  final Color color;
  final List<Feature> features;
  const TargetApp(this.pkg, this.name, this.icon, this.color, this.features);
}

const appFeature =
    Feature('app', 'Whole app', "Can't be opened", Icons.block_rounded);

/// Apps with section-level blocking (Android). Order = order on screen.
const catalog = [
  TargetApp('com.instagram.android', 'Instagram', Icons.camera_alt_outlined,
      Color(0xFFE1306C), [
    Feature('reels', 'Reels', 'Reels tab and reels opened from the feed',
        Icons.movie_filter_outlined),
    Feature('explore', 'Explore', 'Search & explore grid', Icons.explore_outlined),
    Feature('dms', 'Messages', 'Inbox and chats', Icons.chat_bubble_outline),
    appFeature,
  ]),
  TargetApp('com.google.android.youtube', 'YouTube',
      Icons.play_circle_outline, Color(0xFFFF0033), [
    Feature('shorts', 'Shorts', 'Shorts tab and Shorts from the feed',
        Icons.slow_motion_video),
    appFeature,
  ]),
  TargetApp('com.facebook.katana', 'Facebook', Icons.facebook,
      Color(0xFF1877F2), [
    Feature('feed', 'Feed', 'The Home news feed', Icons.dynamic_feed),
    Feature('reels', 'Reels & videos', 'Reels tab and full-screen videos', Icons.movie_filter_outlined),
    appFeature,
  ]),
];

class AppState {
  final String platform;
  final bool serviceOn;
  final bool onboarded;
  final List<Block> blocks;
  final Duration focus;
  final Duration lock;
  final Map<String, int> stats;
  final Map<String, bool> installed;

  const AppState({
    required this.platform,
    required this.serviceOn,
    required this.onboarded,
    required this.blocks,
    required this.focus,
    required this.lock,
    required this.stats,
    required this.installed,
  });

  bool get isIOS => platform == 'ios';
  bool get focusing => focus > Duration.zero;
  bool get locked => lock > Duration.zero;
  int get blockedToday => stats.values.fold(0, (a, b) => a + b);
  int get activeCount => blocks.where((b) => b.enabled).length;

  Block? block(String pkg, String feature) {
    final id = Block.idFor(pkg, feature);
    for (final b in blocks) {
      if (b.id == id) return b;
    }
    return null;
  }

  factory AppState.fromJson(Map<String, dynamic> j) => AppState(
        platform: j['platform'] as String? ?? 'android',
        serviceOn: j['serviceOn'] as bool? ?? false,
        onboarded: j['onboarded'] as bool? ?? false,
        blocks: (j['blocks'] as List? ?? const [])
            .map((e) => Block.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        focus: Duration(milliseconds: (j['focusMs'] as num?)?.toInt() ?? 0),
        lock: Duration(milliseconds: (j['lockMs'] as num?)?.toInt() ?? 0),
        stats: Map<String, dynamic>.from(j['stats'] as Map? ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        installed: Map<String, dynamic>.from(j['installed'] as Map? ?? const {})
            .map((k, v) => MapEntry(k, v as bool)),
      );
}
