import 'package:flutter/material.dart';

import '../native.dart';

/// Google Play "prominent disclosure and consent" for the Accessibility API.
///
/// Rules this screen follows (Play Console Help, "Use of the AccessibilityService
/// API"): shown inside the app in normal use (not buried in settings), says what
/// is accessed and how it is used, is separate from other disclosures, needs an
/// affirmative tap, and has a "No thanks" path that can be reopened later.
class AccessibilityDisclosure extends StatelessWidget {
  final VoidCallback onAgree;
  final VoidCallback onDecline;
  const AccessibilityDisclosure({super.key, required this.onAgree, required this.onDecline});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView(
            children: [
              const SizedBox(height: 24),
              Icon(Icons.accessibility_new_rounded, size: 52, color: c.primary),
              const SizedBox(height: 20),
              Text('Accessibility permission', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              Text(
                'FocusGuard uses Android’s Accessibility service to block the apps and '
                'sections you choose, such as Instagram Reels or YouTube Shorts.',
                style: t.bodyLarge,
              ),
              const SizedBox(height: 20),
              Text('What it accesses', style: t.titleMedium),
              const SizedBox(height: 6),
              Text(
                'Only which app is open and which screen or tab of it is showing (for '
                'example, the “Reels” tab), for the apps you add to FocusGuard.',
                style: t.bodyMedium,
              ),
              const SizedBox(height: 16),
              Text('What it does with it', style: t.titleMedium),
              const SizedBox(height: 6),
              Text(
                'When a blocked app or section opens, FocusGuard takes you back to the '
                'app’s Home tab, or closes the app, and shows a “blocked” screen. '
                'It can also press buttons in that app to do so.',
                style: t.bodyMedium,
              ),
              const SizedBox(height: 16),
              Text('What it never does', style: t.titleMedium),
              const SizedBox(height: 6),
              Text(
                'FocusGuard does not read, record, store or send your messages, '
                'passwords, posts or any other content. Nothing leaves your phone; '
                'there is no account and no server.',
                style: t.bodyMedium,
              ),
              const SizedBox(height: 16),
              Text(
                'After you agree, Android will ask you to switch FocusGuard on in '
                'Accessibility settings. You can switch it off there at any time.',
                style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
            onPressed: onAgree,
            child: const Text('Agree and continue'),
          ),
        ),
        const SizedBox(height: 4),
        Center(child: TextButton(onPressed: onDecline, child: const Text('No thanks'))),
      ],
    );
  }
}

/// Opens the disclosure as its own screen. Agreeing sends the user to Settings.
Future<void> showAccessibilityDisclosure(BuildContext context) {
  return Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (ctx) => Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: AccessibilityDisclosure(
            onAgree: () async {
              Navigator.of(ctx).pop();
              await Native.openAccessibilitySettings();
            },
            onDecline: () => Navigator.of(ctx).pop(),
          ),
        ),
      ),
    ),
  ));
}
