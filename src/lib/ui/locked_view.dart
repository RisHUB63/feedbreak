import 'package:flutter/material.dart';

import '../models.dart';

/// While locked the app only shows this, so nothing can be changed on impulse.
class LockedView extends StatelessWidget {
  final AppState state;
  const LockedView({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    final active = state.blocks.where((b) => b.enabled).toList();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Spacer(),
              CircleAvatar(
                radius: 44,
                backgroundColor: c.primaryContainer,
                child: Icon(Icons.lock_rounded, size: 40, color: c.onPrimaryContainer),
              ),
              const SizedBox(height: 20),
              Text('Locked', style: t.headlineMedium),
              const SizedBox(height: 8),
              Text(countdown(state.lock),
                  style: t.displayMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              const SizedBox(height: 12),
              Text(
                "FocusGuard can't be changed until the timer ends.\nYour blocks keep working.",
                textAlign: TextAlign.center,
                style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant),
              ),
              if (state.focusing) ...[
                const SizedBox(height: 16),
                Chip(
                  avatar: const Icon(Icons.center_focus_strong, size: 18),
                  label: Text('Focus session · ${countdown(state.focus)} left'),
                ),
              ],
              const Spacer(),
              if (active.isNotEmpty)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final b in active.take(8))
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(b.feature == 'app' ? b.label : '${b.label} ${_name(b.feature)}'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _name(String f) => const {
        'reels': 'Reels',
        'shorts': 'Shorts',
        'explore': 'Explore',
        'dms': 'Messages',
        'feed': 'Feed',
      }[f] ??
      f;
}
