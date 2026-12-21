import 'package:flutter/material.dart';

import '../models.dart';
import '../native.dart';
import 'disclosure.dart';

/// Two steps: what it does, then the one permission it needs.
class Onboarding extends StatefulWidget {
  final AppState state;
  final Future<void> Function() onDone;
  final Future<void> Function() onRefresh;
  const Onboarding({super.key, required this.state, required this.onDone, required this.onRefresh});

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  int _step = 0;

  @override
  void didUpdateWidget(Onboarding old) {
    super.didUpdateWidget(old);
    // Came back from Settings with the service switched on: we're done.
    if (_step == 1 && widget.state.serviceOn && !old.state.serviceOn) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: _step == 0
              ? _intro(context)
              : widget.state.isIOS
                  ? _permission(context)
                  : AccessibilityDisclosure(
                      onAgree: () async {
                        if (widget.state.serviceOn) {
                          await widget.onDone();
                        } else {
                          await Native.openAccessibilitySettings();
                        }
                      },
                      onDecline: widget.onDone,
                    ),
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Spacer(),
        Icon(Icons.shield_moon_outlined, size: 56, color: c.primary),
        const SizedBox(height: 20),
        Text('Block the scroll.\nKeep the app.', style: t.headlineLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 28),
        _Point(Icons.movie_filter_outlined, widget.state.isIOS ? 'Distracting apps' : 'Reels & Shorts',
            widget.state.isIOS ? 'Block Instagram, YouTube or any app' : 'Block just the endless feeds, keep the rest'),
        if (!widget.state.isIOS)
          const _Point(Icons.chat_bubble_outline, 'DMs, Explore, Feed', 'Turn off the parts that pull you in'),
        _Point(Icons.center_focus_strong, 'Focus sessions & schedules', 'Block only when it matters'),
        _Point(Icons.lock_outline, 'Lock', "Can't be undone in a weak moment"),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
            onPressed: () => setState(() => _step = 1),
            child: const Text('Get started'),
          ),
        ),
      ],
    );
  }

  Widget _permission(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    final ios = widget.state.isIOS;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Spacer(),
        Icon(Icons.verified_user_outlined, size: 56, color: c.primary),
        const SizedBox(height: 20),
        Text('One permission', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Text(
          ios
              ? 'FocusGuard uses Apple Screen Time to shield the apps you choose.'
              : 'FocusGuard uses the Accessibility permission to see which app and screen '
                  'is open (for example the Reels tab), so it can take you out of it.',
          style: t.bodyLarge,
        ),
        const SizedBox(height: 20),
        const _Point(Icons.visibility_off_outlined, 'Reads no messages or passwords',
            'It only checks which screen is open'),
        const _Point(Icons.phonelink_lock_outlined, 'Nothing leaves your phone', 'No account, no servers, no ads'),
        if (!ios)
          const _Point(Icons.touch_app_outlined, 'In Settings',
              'Tap Downloaded apps (or Installed apps) → FocusGuard → turn it on'),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
            onPressed: () async {
              if (!ios && widget.state.serviceOn) {
                await widget.onDone();
              } else if (ios) {
                await Native.requestScreenTime();
                await widget.onDone();
              } else {
                await Native.openAccessibilitySettings();
              }
            },
            child: Text(ios ? 'Allow Screen Time' : widget.state.serviceOn ? 'All set · Continue' : 'Open Settings'),
          ),
        ),
        Center(
          child: TextButton(onPressed: widget.onDone, child: const Text('Later')),
        ),
      ],
    );
  }
}

class _Point extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _Point(this.icon, this.title, this.subtitle);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              ]),
            ),
          ],
        ),
      );
}
