#!/usr/bin/env bash
# Ortak Akıl APK derleme betiği (Gradle gerektirmez).
# Gerekli: Java 17+, internet (dl.google.com'dan Android SDK araçları iner).
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$(pwd)
SDK=${ANDROID_HOME:-$ROOT/.sdk}
BT=34.0.0
PLAT=android-34

if [ ! -x "$SDK/build-tools/$BT/aapt2" ] || [ ! -f "$SDK/platforms/$PLAT/android.jar" ]; then
  SM="$SDK/cmdline-tools/latest/bin/sdkmanager"
  if [ ! -x "$SM" ]; then
    mkdir -p "$SDK/cmdline-tools"
    curl -fL -o /tmp/clt.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
    unzip -q -o /tmp/clt.zip -d "$SDK/cmdline-tools" && rm -rf "$SDK/cmdline-tools/latest" && mv "$SDK/cmdline-tools/cmdline-tools" "$SDK/cmdline-tools/latest"
  fi
  yes | "$SM" --sdk_root="$SDK" --licenses >/dev/null || true
  "$SM" --sdk_root="$SDK" "build-tools;$BT" "platforms;$PLAT"
fi

B="$SDK/build-tools/$BT"; AJ="$SDK/platforms/$PLAT/android.jar"
SRC=app/src/main; OUT=build
rm -rf "$OUT" && mkdir -p "$OUT"/{res,classes,dex}

"$B/aapt2" compile --dir "$SRC/res" -o "$OUT/res.zip"
"$B/aapt2" link -o "$OUT/base.apk" -I "$AJ" --manifest "$SRC/AndroidManifest.xml" \
  -A "$SRC/assets" "$OUT/res.zip" --min-sdk-version 24 --target-sdk-version 34 --version-code 1 --version-name 1.0

javac -encoding UTF-8 --release 11 -cp "$AJ" -d "$OUT/classes" $(find "$SRC/java" -name '*.java')
"$B/d8" --min-api 24 --lib "$AJ" --output "$OUT/dex" $(find "$OUT/classes" -name '*.class')
(cd "$OUT/dex" && zip -q -j "../base.apk" classes.dex)

"$B/zipalign" -f -p 4 "$OUT/base.apk" "$OUT/aligned.apk"
if [ -n "${KEYSTORE_B64:-}" ] && [ ! -f ortakakil.keystore ]; then echo "$KEYSTORE_B64" | base64 -d > ortakakil.keystore; fi
[ -f ortakakil.keystore ] || keytool -genkeypair -keystore ortakakil.keystore -alias ortakakil \
  -keyalg RSA -keysize 2048 -validity 10000 -storepass ortakakil -keypass ortakakil \
  -dname "CN=Ortak Akil, O=Ortak Akil, C=TR"
"$B/apksigner" sign --ks ortakakil.keystore --ks-pass pass:ortakakil --key-pass pass:ortakakil \
  --out "$ROOT/OrtakAkil.apk" "$OUT/aligned.apk"
"$B/apksigner" verify --verbose "$ROOT/OrtakAkil.apk" | head -5
echo "Hazır: $ROOT/OrtakAkil.apk"
