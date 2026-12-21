# Feedbreak

Block the scroll, keep the app. Turn off Instagram Reels / Explore / DMs, YouTube Shorts, Facebook Feed / Reels, or any whole app — always, on a schedule, or only during focus sessions — and lock it so you can't undo it in a weak moment.

Market research and positioning: [docs/market-research.md](docs/market-research.md).

## Features

| | Android | iOS |
|---|---|---|
| Block a whole app | ✅ | ✅ (Apple's app picker) |
| Instagram Reels (tab + reels opened from feed, Explore, profile, DMs) | ✅ | ❌ Apple doesn't allow it |
| Instagram Explore, Messages | ✅ | ❌ |
| YouTube Shorts (tab, Home shelf, links; never the mini player) | ✅ | ❌ |
| Facebook Feed, Reels & full-screen videos | ✅ | ❌ |
| When: Always · Schedule (days + times, overnight) · Focus sessions | ✅ | ✅ |
| Lock (can't open Feedbreak or weaken blocks until the timer ends) | ✅ also guards Feedbreak's App info, Accessibility toggle and launcher Uninstall | ✅ also turns on "deny app removal" |
| "Distractions blocked today" counter | ✅ | — |

How a section is blocked on Android: Feedbreak taps the app's own Home tab (Reels tab, Explore, DMs, Shorts tab) or presses Back (a reel opened from the feed, a Short from the Home shelf), so you stay in the app. If that does not work within a second, it sends you to the home screen with a calm block page.

## Screenshots

| Home | Focus session | Schedule | Permission | Lock | Blocked | iPhone |
|---|---|---|---|---|---|---|
| <img src="docs/store/phone-1-home.png" width="130"> | <img src="docs/store/phone-2-focus-session.png" width="130"> | <img src="docs/store/phone-3-schedule.png" width="130"> | <img src="docs/store/phone-4-permission.png" width="130"> | <img src="docs/store/phone-5-lock.png" width="130"> | <img src="docs/store/phone-6-blocked.png" width="130"> | <img src="docs/screenshots/5-ios-home.png" width="130"> |

Android screenshots are real captures from a phone, already cropped to Google Play's size (1080x2160). Store assets (icon, feature graphic) are also in `docs/store/`; `python3 tools/make_icons.py` regenerates them and the app icons.

## Publish to Google Play

See [docs/play-store/PUBLISHING.md](docs/play-store/PUBLISHING.md): signed bundle, store assets, listing text, privacy policy, Accessibility declaration answers and a checklist.

## Run it

```bash
./setup.sh                       # creates ./app from ./src, analyzes, runs unit tests
cd app && flutter run            # Android phone with USB debugging
cd app && flutter build ios --simulator
```

All code lives in `src/` (`lib/` Flutter UI, `android/` Kotlin engine, `ios/` Swift Screen Time layer); `app/` is generated.

- **Android:** after install, open Feedbreak → *Open Settings* → Downloaded apps → Feedbreak → On. Sideloaded on Android 13+? App info → ⋮ → *Allow restricted settings* first.
- **iOS device builds** need a paid Apple developer team, the *Family Controls* capability (Apple must approve it for App Store distribution), and App Group `group.com.feedbreak.app` on both the app and the `FocusMonitor` extension.

## Tested on a real phone (vivo/iQOO, Android 14, Instagram 459, YouTube 21.49, Facebook 591)

| Case | Result |
|---|---|
| Instagram feed scrolling with reels inside the feed | ✅ never blocked |
| Instagram Reels tab (×3) | ✅ back to feed, stays in Instagram |
| Reel opened from the feed (×5) / from Explore | ✅ closed with Back, stays in Instagram |
| Instagram Explore tab, Messages tab | ✅ back to feed |
| Repeated attempts 1.3 s apart | ✅ stays in the app each time; rapid double-tap → leaves the app |
| YouTube Shorts tab (×3), Short from the Home shelf (×3) | ✅ back to Home, no mini player |
| Regular YouTube video + its mini player | ✅ never blocked |
| Facebook feed scrolling past inline reels | ✅ never blocked |
| Facebook Reels tab (×3) / reel opened from the feed (×2) | ✅ back to Home / closed with Back, stays in Facebook |
| Facebook Feed (open app, Home tab ×2), Feed + Reels together | ✅ moved to Notifications; Friends tab still allowed |
| Whole app (Instagram, Facebook, Chrome) | ✅ block page shown |
| Focus-only block: off without a session, on during, off after it ends | ✅ |
| Schedule block: inside the window / window starting later | ✅ blocked / allowed |
| Lock: app shows only the countdown | ✅ |
| Lock: Feedbreak App info, its Accessibility toggle, launcher long-press | ✅ all blocked |
| Unit tests (models, formatting, state parsing) | ✅ 4/4 |
| iOS: build with extension, onboarding, Screen Time permission sheet, home | ✅ in the iOS 27 simulator |

**Battery / size (release build):** 0.53 s CPU during 20 s of heavy Instagram feed scrolling (≈2% of what Instagram itself used), 0 ms while idle, ~8 MB RAM. Feedbreak only receives events from apps that have a block, collapses event floods to ≤2 checks/second (new screens are checked at once), and never polls. APK: 17 MB (arm64 split); Play delivers per-device bundles.

## Known limits

- Section detection depends on Instagram/YouTube/Facebook screen ids and English labels; app updates can break it. `Detectors.kt` notes how to re-map with the debug dump (`adb shell am broadcast -a com.feedbreak.DUMP`, debug builds only).
- Not yet verified: DM *conversations* opened from notifications (I did not open private chats), the YouTube Shorts mini player (couldn't reproduce; handled by leaving the app), non-English app languages (fall back to Back / leaving the app), reboot.
- The lock can still be bypassed by booting into safe mode or via a computer (adb). It survives app restarts and clock changes.
- iOS can only block whole apps (Apple limitation); the iOS flow past the passcode-protected Screen Time sheet needs a real iPhone.
