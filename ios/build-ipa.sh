#!/bin/bash
# Crea l'app iPhone (GoldenAxe.ipa, non firmata) con dentro la versione web gia' compilata.
# Uso (su macOS):  bash ios/build-ipa.sh <cartella-sito>
# L'IPA va poi installato con Sideloadly / AltStore / SideStore, che lo firmano col tuo Apple ID.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SITO="$(cd "$1" && pwd)"
OUT="$HERE/build"
APP="$OUT/Payload/GoldenAxe.app"

rm -rf "$OUT"
mkdir -p "$APP/www"

echo "== 1/4  Copio il gioco"
for f in index.html openbor.js openbor.wasm game.pak icon-192.png icon-512.png; do
  cp "$SITO/$f" "$APP/www/"
done

# dentro l'app iPhone la pagina si comporta come nell'APK Android
# (niente suggerimento "Aggiungi alla schermata Home", niente cache doppia del .pak)
python3 - "$APP/www/index.html" <<'EOF'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
old = "var inApp = location.hostname === 'appassets.androidplatform.net';"
new = "var inApp = location.hostname === 'appassets.androidplatform.net' || location.protocol === 'app:';"
if old not in s:
    sys.exit("ERRORE: in index.html non trovo la riga 'var inApp = ...' da adattare per iPhone")
open(p, 'w', encoding='utf-8').write(s.replace(old, new, 1))
print("index.html adattato per l'app iPhone")
EOF

echo "== 2/4  Compilo l'app (Swift)"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
xcrun -sdk iphoneos swiftc -parse-as-library -O \
  -target arm64-apple-ios15.0 -sdk "$SDK" \
  "$HERE/GoldenAxe.swift" -o "$APP/GoldenAxe"

echo "== 3/4  Icone e Info.plist"
sips -z 120 120 "$SITO/icon-192.png" --out "$APP/AppIcon60x60@2x.png" >/dev/null
sips -z 180 180 "$SITO/icon-512.png" --out "$APP/AppIcon60x60@3x.png" >/dev/null
cp "$HERE/Info.plist" "$APP/Info.plist"
BUILD="$(date +%Y%m%d%H%M)"
plutil -replace CFBundleVersion -string "$BUILD" "$APP/Info.plist"
plutil -replace DTSDKName -string "iphoneos$(xcrun --sdk iphoneos --show-sdk-version)" "$APP/Info.plist" 2>/dev/null \
  || plutil -insert DTSDKName -string "iphoneos$(xcrun --sdk iphoneos --show-sdk-version)" "$APP/Info.plist"
plutil -lint "$APP/Info.plist"

echo "== 4/4  Creo l'IPA"
( cd "$OUT" && zip -qry GoldenAxe.ipa Payload )
ls -la "$OUT/GoldenAxe.ipa"
echo "IPA pronto: ios/build/GoldenAxe.ipa"
