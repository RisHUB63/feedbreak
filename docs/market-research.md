# FocusGuard — market research (Dec 2026)

## Who we compete with

| App | What it does well | Gap we can fill |
|---|---|---|
| NoScroll (1.2M installs, 4.6★) | Blocks Reels/Shorts feeds, keeps the app | No DMs/Explore control, no hard lock |
| ScrollGuard (200K+) | Per-app choice of what to block, strict mode | Many options, cluttered setup |
| StopScroll / Shortstop | Feed blocking, "mindful pause" | Ads or paywalled limits |
| AppBlock | Schedules, strict mode, Reels/Shorts sections | No Facebook Reels; heavy, general-purpose UI |
| Dam It! | "Stop the swipe" instead of closing the app | Android only, limits behind Pro |
| one sec / ScreenZen | Pause before an app opens | Blocks the whole app, not sections |
| Opal / Forest | Polished focus sessions | Whole-app only; Opal ~$100/yr |
| iOS: StillTabs, Dull, SocialLite | Reels-free Instagram via a filtered *browser* | Not the real app; no app lock |

Sources: applass.com, dam-it.io, fluidfriction.app, stilltabs.com comparisons (Nov–Dec 2026).

## What users clearly want
1. **Keep the app, lose the trap.** Block Reels/Shorts/Explore but keep DMs, stories, followed posts — or the reverse (block DMs during work).
2. **Hard to cheat.** Strict mode/lock is the most praised feature; easy "turn it off" defeats the purpose.
3. **Simple setup.** Users praise apps that work after 2–3 taps; per-app toggles beat rule builders.
4. **Privacy.** "Reads nothing, sends nothing" is a selling point because the Accessibility permission is scary.
5. **No ads / no paywall on the core.**

## FocusGuard positioning
*One screen, one toggle per distraction.* Instagram (App · Reels · Explore · DMs), YouTube (App · Shorts), Facebook (App · Feed · Reels), plus any other app. Each block runs **Always**, on a **Schedule**, or only during a **Focus session**. A **Lock** freezes everything for a chosen time, including Settings pages that could disable FocusGuard. On-device only, no account.

## Platform reality
- **Android:** an Accessibility Service can see which screen of another app is open, so section blocking (Reels, Shorts, DMs) is possible. We filter events to the chosen apps only, to keep battery use near zero.
- **iOS:** Apple's Screen Time API (FamilyControls / ManagedSettings) can shield **whole apps** and web domains, but cannot see inside other apps. Reels/Shorts/DMs blocking inside the real apps is not possible on iOS; competitors work around it with their own filtered browser. FocusGuard on iOS: whole-app blocking, focus sessions and lock.
