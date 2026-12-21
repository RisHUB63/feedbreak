import 'dart:async';

import 'package:flutter/material.dart';

import 'models.dart';
import 'native.dart';
import 'ui/home.dart';
import 'ui/locked_view.dart';
import 'ui/onboarding.dart';

void main() => runApp(const FocusGuardApp());

const seed = Color(0xFF0D9488); // teal

ThemeData _theme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: b);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16),
    ),
  );
}

class FocusGuardApp extends StatelessWidget {
  const FocusGuardApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'FocusGuard',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: const Root(),
      );
}

/// Loads state from the native side and picks the screen. Ticks once a second
/// only while a focus session or lock is counting down (no idle work).
class Root extends StatefulWidget {
  const Root({super.key});

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> with WidgetsBindingObserver {
  AppState? _s;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    } else if (state == AppLifecycleState.paused) {
      _tick?.cancel();
      _tick = null;
    }
  }

  Future<void> _refresh() async {
    final s = await Native.state();
    if (!mounted) return;
    setState(() => _s = s);
    final needTick = s.focusing || s.locked;
    if (needTick && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
    } else if (!needTick) {
      _tick?.cancel();
      _tick = null;
    }
  }

  Future<void> _finishOnboarding() async {
    await Native.setOnboarded();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final Widget child;
    if (s == null) {
      child = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else if (s.locked) {
      child = LockedView(state: s);
    } else if (!s.onboarded) {
      child = Onboarding(state: s, onDone: _finishOnboarding, onRefresh: _refresh);
    } else {
      child = Home(state: s, refresh: _refresh);
    }
    return AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: child);
  }
}
