import 'package:flutter_test/flutter_test.dart';
import 'package:focusguard/models.dart';

void main() {
  test('Block JSON round-trips', () {
    const b = Block(id: 'a:reels', pkg: 'a', feature: 'reels', label: 'A', mode: 'schedule', days: [1, 3], startMin: 1320, endMin: 360);
    final back = Block.fromJson(b.toJson());
    expect(back.toJson(), b.toJson());
  });

  test('whenText describes each mode', () {
    const b = Block(id: 'x', pkg: 'x', feature: 'app', label: 'X');
    expect(b.whenText, 'Always');
    expect(b.copyWith(mode: 'focus').whenText, 'During focus sessions');
    expect(b.copyWith(mode: 'schedule', days: [1, 2, 3, 4, 5]).whenText, 'Weekdays · 09:00–17:00');
    expect(b.copyWith(mode: 'schedule', days: [6, 7], startMin: 1320, endMin: 360).whenText, 'Weekends · 22:00–06:00');
  });

  test('AppState parses native state and finds blocks', () {
    final s = AppState.fromJson({
      'platform': 'android',
      'serviceOn': true,
      'onboarded': true,
      'blocks': [
        {'id': 'com.instagram.android:reels', 'pkg': 'com.instagram.android', 'feature': 'reels', 'label': 'Instagram', 'enabled': true, 'mode': 'always'},
        {'id': 'com.x:app', 'pkg': 'com.x', 'feature': 'app', 'label': 'X', 'enabled': false, 'mode': 'focus'},
      ],
      'focusMs': 60000,
      'lockMs': 0,
      'stats': {'com.instagram.android:reels': 3, 'com.x:app': 2},
      'installed': {'com.instagram.android': true},
    });
    expect(s.focusing, isTrue);
    expect(s.locked, isFalse);
    expect(s.blockedToday, 5);
    expect(s.activeCount, 1);
    expect(s.block('com.instagram.android', 'reels')?.enabled, isTrue);
    expect(s.block('com.instagram.android', 'dms'), isNull);
  });

  test('countdown formats', () {
    expect(countdown(const Duration(minutes: 4, seconds: 5)), '04:05');
    expect(countdown(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    expect(countdown(const Duration(days: 2, hours: 3)), '2d 3h');
  });
}
