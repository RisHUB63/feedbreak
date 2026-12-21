# Publishing Feedbreak on Google Play

Everything the repo can prepare is done; the steps marked 👤 must be done by you in the Play Console (accounts, payment, identity and policy forms can't be automated).

## 0. Name and package (decided)

- **App name: Feedbreak.** Checked on 21 Dec 2026: no Google Play or iPhone App Store app has this title, and the GitHub repo name was free. (It is not a trademark clearance; do a search in your country's trademark register before you invest in branding.) Earlier names were dropped: "FocusGuard" (8+ Play apps use it) and "Feedlull" (not clear what it means). "Feedbreak" = take a break from your feed.
- **Package name (`applicationId`): `com.feedbreak.app`**, free on Play when checked. It is **permanent once the first bundle is uploaded**; iOS uses the same bundle id.
- **Don't imply affiliation** with Instagram, YouTube, Facebook or Meta: no logos, no "works with" wording, and keep the disclaimer in the listing below.

## 1. Files in this repo

| Need | File |
|---|---|
| Signed app bundle (1.0.0, code 1, targets Android 16/API 36) | `release/feedbreak-1.0.0+1.aab` (git-ignored; rebuild: `cd app && flutter build appbundle --release`) |
| Upload key + passwords | `android-signing/` (git-ignored). **Back it up outside this machine.** With Play App Signing a lost upload key can be reset via Play support, but don't rely on it. |
| App icon 512×512 | `docs/store/icon-512.png` |
| Feature graphic 1024×500 | `docs/store/feature-graphic.png` |
| Phone screenshots (1080×2160) | **to retake** (the old ones showed the previous name): capture 1080×2376 screenshots into `docs/screenshots/1-onboarding.png`, `2-home.png`, `3-lock.png`, `4-block-screen.png`, then run `python3 tools/make_store_screenshots.py` |
| Privacy policy page | `docs/privacy.html` (needs a public URL, see step 3) |

## 2. Google Play developer account 👤
1. Create it at play.google.com/console (one-time registration fee, identity verification).
2. **Personal accounts created after 13 Nov 2023 must run a closed test with at least 12 testers for 14 days in a row before they can apply for production** (reported by Google-policy summaries dated 2026; confirm the current number in your Console's *Release → Production* page). Organization accounts are exempt. Plan for this: it is the longest step.

## 3. Privacy policy URL 👤
Play requires a public URL. The page is `docs/privacy.html`. Easiest host: GitHub Pages for this repo (Settings → Pages → Deploy from branch `main`, folder `/docs`) giving `https://rishub63.github.io/feedbreak/privacy.html`.

## 4. Create the app 👤
*All apps → Create app*: name, English, **App**, **Free**, accept declarations. Category **Productivity**.

### Store listing (copy/paste; adjust the name)
- **Short description (≤80):** `Block Reels, Shorts, DMs or whole apps on a schedule. Private, no ads.`
- **Full description (≤4000):**

> Stay in the apps you need and lose the endless scroll.
>
> Feedbreak blocks just the part that pulls you in:
> • Instagram: Reels, Explore, Messages
> • YouTube: Shorts
> • Facebook: Feed, Reels and videos
> • Any other app, completely
>
> Block always, on a schedule (days and times, overnight too), or only during a focus session.
>
> LOCK: start a lock for 30 minutes up to 7 days and Feedbreak can't be opened or weakened until it ends. It also keeps its own settings, accessibility page and uninstall menu out of reach while locked, so you can't undo your decision in a weak moment. You start the lock yourself and it always ends.
>
> PRIVATE BY DESIGN: no account, no ads, no tracking, and the app has no Internet permission, so nothing can leave your phone.
>
> ACCESSIBILITY PERMISSION: Feedbreak uses Android's Accessibility service only to see which app and which screen (for example the Reels tab) is open for the apps you added, so it can take you out of it. It never reads, stores or sends your messages, passwords or other content. The app explains this and asks for your agreement before you turn it on.
>
> Not affiliated with, endorsed by or sponsored by Instagram, Facebook, Meta or YouTube/Google. Names are used only to describe which apps can be blocked.
>
> Tip: section blocking depends on how those apps are laid out and can need an update if they redesign.

- **Graphics:** the files above. **Tags/contact:** an email you check; website = the GitHub repo.

## 5. Policy forms 👤 (Policy and programs → App content)

**Privacy policy:** the URL from step 3.
**Ads:** No. **Target audience:** 18+ (avoid "designed for children"). **News app:** No. **Government app:** No. **Financial features:** None. **Health:** None.

### Data safety
- Does the app collect or share user data? **No** (nothing is collected; nothing leaves the device; no Internet permission).
- Data encrypted in transit / deletion request: not applicable (no data collected).

### Permissions declaration: AccessibilityService 👤 (most important; reviewed by hand)
Feedbreak is **not** an accessibility tool: leave `isAccessibilityTool` unset (it is) and do not claim it. In the declaration:
1. *Why do you need the Accessibility API?* → **App functionality** only.
2. *Do you collect or share personal or sensitive data using it?* → **No**. (If the form pushes you to list data the service can see, don't claim collection: nothing is stored or transmitted. Be factual in the free-text box below.)
3. *Describe the core feature:* "Feedbreak blocks distracting apps and sections of apps that the user chooses (for example the Reels tab in Instagram). The Accessibility service is used only to detect which app and which screen/tab is open, to tap that app's Home tab, press Back or go to the home screen, and to show a 'blocked' screen. No content is read, stored or sent; the app has no Internet permission."
4. **Video** (required, YouTube unlisted link). Show, in one take, with captions:
   1. Opening Feedbreak on the device (fresh install).
   2. The in-app **Accessibility permission** screen (every line visible; scroll slowly) and tapping **Agree and continue** → Android Settings → turning Feedbreak on.
   3. The **No thanks** path: install fresh, tap *No thanks*, then reopen the disclosure from the red **Protection is off → Turn on** card on the home screen.
   4. The core feature: add Instagram Reels, open Instagram → Reels tab → get taken back to Home; open a whole-app block and see the block screen.
   Record with `adb shell screenrecord /sdcard/demo.mp4` (180 s limit per file) on a clean install.

### Review risks to expect
- **Lock feature.** A lock that blocks the Accessibility/App-info/uninstall pages can look like "preventing uninstall". It is user-started, clearly warned, and time-limited; describe it plainly in the listing (done above) and in the declaration video. If a reviewer objects, the safest fallback is shipping with the settings-page guard removed (`guardFeedbreak` in `BlockerService.kt`) and keeping only the in-app lock.
- **Section blocking can break** when Instagram/YouTube/Facebook update (it uses their screen ids and English labels). Keep the app updated and say so in the listing (done).

## 6. Test, then release 👤
1. *Testing → Closed testing → Create track*: upload `release/feedbreak-1.0.0+1.aab`, add testers (Google Groups or email list), roll out. Testers install via the opt-in link.
2. After the testing period, *Production → Create release* with the same (or a newer, higher versionCode) bundle, release notes, then **Send for review**. Review commonly takes a few days; the Accessibility declaration can take longer.
3. Later updates: bump `version:` in `src/pubspec.yaml` (e.g. `1.0.1+2`; the number after `+` must increase), `./setup.sh`, `flutter build appbundle --release`, upload.

## 7. Before you submit: still to do on a real phone
- Retake screenshots including the new **Accessibility permission** disclosure screen, and record the video above.
- Install the release build from the Play internal test track on one phone and re-run the Instagram/YouTube/Facebook checks (the README table).
