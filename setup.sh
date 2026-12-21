#!/usr/bin/env bash
# Rebuilds the Flutter project in ./app from the sources in ./src.
#   ./setup.sh          Android + iOS project files, analyze, tests
# Needs: Flutter, Android SDK, (for iOS) Xcode + the xcodeproj Ruby gem:
#   gem install --user-install xcodeproj
set -euo pipefail
cd "$(dirname "$0")"
command -v flutter >/dev/null || { echo "Install Flutter first: https://docs.flutter.dev/get-started/install"; exit 1; }

[ -d app ] || flutter create --org com.feedbreak --project-name feedbreak --platforms=android,ios app
[ -d app/ios ] || (cd app && flutter create --org com.feedbreak --project-name feedbreak --platforms=ios .)
rm -f app/test/widget_test.dart
cp -R src/. app/
python3 tools/patch_android_signing.py app/android/app/build.gradle.kts
rm -rf app/android/app/src/main/kotlin/com/feedbreak/feedbreak   # generated MainActivity; ours is in .../feedbreak/app

if [ "$(uname)" = Darwin ] && [ -d app/ios ]; then
  GEM_HOME="$(ruby -e 'print Gem.user_dir')" ruby -I"$(ruby -e 'print Gem.user_dir')" app/ios/add_ios_targets.rb app/ios
  /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName Feedbreak" app/ios/Runner/Info.plist
fi

cd app
flutter pub get
flutter analyze --no-fatal-infos
flutter test
echo
echo "Android: cd app && flutter run            (phone with USB debugging)"
echo "iOS:     cd app && flutter build ios --simulator   (device builds need an Apple team with Family Controls)"
