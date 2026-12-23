#!/usr/bin/env bash
# Android App Bundle для Google Play из официального шаблона Godot 4.5.x — без Android Studio и gradle.
# Нужны: Java 17+, шаблоны экспорта Godot, bundletool.jar и aapt2 (лежит внутри apktool.jar).
#   GODOT_BIN=… BUNDLETOOL=…/bundletool.jar AAPT2=…/aapt2 KEYSTORE=…/upload.jks KEYSTORE_PASSWORD_FILE=…/pass.txt \
#   tools/android/build-aab.sh out/shape-farm.aab
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; GODOT_DIR="$HERE/../../godot"
mkdir -p "$(dirname "$1")"; OUT="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
ALIAS="${KEY_ALIAS:-upload}"; TARGET_SDK="${TARGET_SDK:-36}"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
# На Android рисуем через OpenGL: игра двумерная, а телефонов без Vulkan ещё много. На iOS остаётся Metal.
cp "$GODOT_DIR/project.godot" "$T/project.godot"
trap 'cp "$T/project.godot" "$GODOT_DIR/project.godot"; rm -rf "$T"' EXIT
sed 's/^renderer\/rendering_method="mobile"$/&\nrenderer\/rendering_method.mobile="gl_compatibility"/' "$T/project.godot" > "$GODOT_DIR/project.godot"
"$GODOT_BIN" --headless --path "$GODOT_DIR" --import >/dev/null 2>&1 || true
"$GODOT_BIN" --headless --path "$GODOT_DIR" --export-release "Android" "$T/raw.apk" >"$T/export.log" 2>&1 || { tail -40 "$T/export.log"; exit 1; }
test -s "$T/raw.apk"
mkdir "$T/m"; (cd "$T/m" && unzip -q ../raw.apk AndroidManifest.xml)
python3 "$HERE/axml_target.py" "$T/m/AndroidManifest.xml" "$T/AndroidManifest.xml" "$TARGET_SDK"
(cd "$T" && zip -q raw.apk AndroidManifest.xml)
# Godot кладёт цветную тему иконки в icon.xml, а themed_icon.xml теряет — без него aapt2 не собирает ресурсы
I=res/mipmap-anydpi-v26; (cd "$T" && unzip -q raw.apk "$I/icon.xml" && cp "$I/icon.xml" "$I/themed_icon.xml" && zip -q raw.apk "$I/themed_icon.xml")
cp "$T/raw.apk" "${OUT%.aab}-unsigned.apk"
"$AAPT2" convert --output-format proto -o "$T/proto.apk" "$T/raw.apk"
mkdir -p "$T/base/manifest" "$T/base/dex" "$T/base/root" "$T/p"; (cd "$T/p" && unzip -q ../proto.apk)
mv "$T/p/AndroidManifest.xml" "$T/base/manifest/"; mv "$T/p"/classes*.dex "$T/base/dex/"
mv "$T/p/res" "$T/p/lib" "$T/p/assets" "$T/p/resources.pb" "$T/base/"
rm -rf "$T/p/META-INF"/*.{SF,RSA,MF} 2>/dev/null || true
cp -R "$T/p/." "$T/base/root/"
(cd "$T/base" && zip -qr -D ../base.zip .)
rm -f "$OUT"; java -jar "$BUNDLETOOL" build-bundle --modules="$T/base.zip" --output="$OUT"
java -jar "$BUNDLETOOL" validate --bundle="$OUT" >/dev/null
jarsigner -sigalg SHA256withRSA -digestalg SHA-256 -keystore "$KEYSTORE" -storepass:file "$KEYSTORE_PASSWORD_FILE" "$OUT" "$ALIAS" >/dev/null
echo "Готово: $OUT"
