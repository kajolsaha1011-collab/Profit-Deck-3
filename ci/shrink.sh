#!/usr/bin/env bash
# APK ছোট করার স্ক্রিপ্ট। অ্যাপের ডিজাইন/চেহারা একই থাকে, শুধু অপ্রয়োজনীয় ভার কমে।
#   ১) স্প্লাশ ছবি (সবচেয়ে বড় অংশ) PNG থেকে WebP (দেখতে একই, সাইজ প্রায় ১/২০ ভাগ)
#   ২) রিলিজ বিল্ডে কোড ও রিসোর্স শ্রিঙ্ক (R8 + shrinkResources)
#   ৩) অপ্রয়োজনীয় ভাষার লাইব্রেরি-স্ট্রিং বাদ (শুধু en, bn রাখা হয়)
# মিনিফাই বন্ধ রাখতে চাইলে: SKIP_MINIFY=1 bash ci/shrink.sh
set -euo pipefail
RES="android/app/src/main/res"
GRADLE="android/app/build.gradle"
PRO="android/app/proguard-rules.pro"
test -d "$RES" || { echo "res ফোল্ডার পাওয়া যায়নি, আগে capacitor-assets চালান"; exit 1; }

# ---------- ১) স্প্লাশ: PNG -> WebP ----------
if ! command -v cwebp >/dev/null 2>&1; then
  sudo apt-get update -qq && sudo apt-get install -y -qq webp
fi
before=$(du -sk "$RES" | cut -f1)
count=0
while IFS= read -r f; do
  cwebp -quiet -q 95 -m 6 "$f" -o "${f%.png}.webp" && rm -f "$f"
  count=$((count+1))
done < <(find "$RES" -type f -name 'splash*.png')
after=$(du -sk "$RES" | cut -f1)
echo "স্প্লাশ ছবি রূপান্তর: ${count}টি, res সাইজ ${before}KB -> ${after}KB"

# ---------- ২ ও ৩) গ্রেডল সেটিং ----------
if [ "${SKIP_MINIFY:-0}" = "1" ]; then echo "মিনিফাই বাদ (SKIP_MINIFY=1)"; exit 0; fi
test -f "$GRADLE" || { echo "build.gradle পাওয়া যায়নি"; exit 1; }

if ! grep -q "shrinkResources true" "$GRADLE"; then
  sed -i 's/^\([[:space:]]*\)minifyEnabled false/\1minifyEnabled true\n\1shrinkResources true/' "$GRADLE"
fi
if ! grep -q "resConfigs" "$GRADLE"; then
  sed -i 's/^\([[:space:]]*\)versionName /\1resConfigs "en", "bn"\n\1versionName /' "$GRADLE"
fi
grep -q "minifyEnabled true" "$GRADLE" || { echo "minify সেট হয়নি"; exit 1; }
grep -q "shrinkResources true" "$GRADLE" || { echo "shrinkResources সেট হয়নি"; exit 1; }

# Capacitor প্লাগিন ও WebView ব্রিজ যেন R8 ভেঙে না ফেলে
if ! grep -q "profit-deck keep rules" "$PRO" 2>/dev/null; then
cat >> "$PRO" <<'PRO_EOF'

# --- profit-deck keep rules ---
-keep class com.getcapacitor.** { *; }
-keep class com.capacitorjs.plugins.** { *; }
-keep class com.abhi.profitdeck.** { *; }
-keep @com.getcapacitor.annotation.CapacitorPlugin public class * {
    @com.getcapacitor.annotation.PermissionCallback <methods>;
    @com.getcapacitor.annotation.ActivityCallback <methods>;
    @com.getcapacitor.PluginMethod public <methods>;
}
-keepattributes *Annotation*,JavascriptInterface,Signature,InnerClasses,EnclosingMethod
-keepclassmembers class * { @android.webkit.JavascriptInterface <methods>; }
-dontwarn com.getcapacitor.**
PRO_EOF
fi
echo "শ্রিঙ্ক সেটিং প্রস্তুত"
