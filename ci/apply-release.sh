#!/usr/bin/env bash
# রিলিজ (অপ্টিমাইজড, নন-ডিবাগ) APK বানানোর জন্য signing বসায়।
# একই ci/debug.keystore দিয়ে সাইন হয়, তাই প্রতিটি নতুন APK আগেরটির ওপর আপডেট হিসেবেই বসবে (ডেটা মুছবে না)।
set -euo pipefail
GRADLE="android/app/build.gradle"
test -f "$GRADLE" || { echo "build.gradle পাওয়া যায়নি"; exit 1; }
if grep -q "signingConfigs.release" "$GRADLE"; then echo "আগেই বসানো আছে"; exit 0; fi

# ১) release buildType-এ signingConfig
sed -i 's#^\([[:space:]]*\)release {#&\n\1    signingConfig signingConfigs.release#' "$GRADLE"
# ২) signingConfigs ব্লক
sed -i '0,/^android {/s#^android {#android {\n    signingConfigs {\n        release {\n            storeFile file(System.getProperty("user.home") + "/.android/debug.keystore")\n            storePassword "android"\n            keyAlias "androiddebugkey"\n            keyPassword "android"\n        }\n    }#' "$GRADLE"

grep -q "signingConfig signingConfigs.release" "$GRADLE" || { echo "signingConfig বসানো যায়নি"; exit 1; }
grep -q "keyAlias \"androiddebugkey\"" "$GRADLE" || { echo "signingConfigs বসানো যায়নি"; exit 1; }
echo "release signing প্রস্তুত"
