#!/usr/bin/env python3
"""Makes the generated app/android/app/build.gradle.kts sign release builds with
android-signing/key.properties (kept out of git). Safe to run more than once.
If key.properties is missing, release builds fall back to the debug key."""
import re, sys
p = sys.argv[1] if len(sys.argv) > 1 else "app/android/app/build.gradle.kts"
s = open(p).read()
# The app id is com.feedbreak.app (flutter create makes com.feedbreak.feedbreak).
s = s.replace("com.feedbreak.feedbreak", "com.feedbreak.app")
if "keystoreProperties" in s:
    open(p, "w").write(s); print("signing already patched"); sys.exit(0)

header = '''import java.util.Properties

val keystoreProperties = Properties()
// Lives outside the generated app/ folder: <repo>/android-signing/key.properties
val keystorePropertiesFile = rootProject.file("../../android-signing/key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

'''
signing = '''    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = rootProject.file("../../android-signing/" + (keystoreProperties["storeFile"] as String))
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {'''
s = header + s
s = s.replace("    buildTypes {", signing, 1)
s = re.sub(r'signingConfig = signingConfigs.getByName\("debug"\)',
           'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', s)
open(p, "w").write(s)
print("patched", p)
