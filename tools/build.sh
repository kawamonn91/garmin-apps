#!/bin/bash
# connectiq-tester コンテナの中で動かす。使い方: tools/build.sh <アプリ> [開発者キー(.der)]
# 型チェック（strict）→ 単体テスト → 実機用 .prg → ストア用 .iq → 画面の撮影
set -euo pipefail
app=$1
device=vivoactive5
key=${2:-}
cd "$(dirname "$0")/../$app"
mkdir -p bin

if [ -z "$key" ]; then
    openssl genrsa -out /tmp/key.pem 4096 2>/dev/null
    openssl pkcs8 -topk8 -inform PEM -outform DER -in /tmp/key.pem -out /tmp/key.der -nocrypt
    key=/tmp/key.der
fi

echo "== ビルド"
monkeyc -f monkey.jungle -d "$device" -o bin/test.prg -y "$key" -t -l 3 -w
monkeyc -f monkey.jungle -d "$device" -o "bin/$app.prg" -y "$key" -r -l 3 -w
monkeyc -f monkey.jungle -e -o "bin/$app.iq" -y "$key" -r -l 3 -w

export DISPLAY=:1
Xvfb "$DISPLAY" -screen 0 1280x1024x24 -fbdir /tmp >/dev/null 2>&1 &
sleep 1
simulator >/dev/null 2>&1 &
sleep 5

echo "== 単体テスト"
# monkeydo は成功しても終了コードが 1 になるので、出力で判定する
timeout 120 monkeydo bin/test.prg "$device" -t | tee /tmp/result.txt || true
grep -q '^PASSED' /tmp/result.txt

echo "== 画面の撮影"
timeout 12 monkeydo "bin/$app.prg" "$device" >/tmp/run.txt 2>&1 &
sleep 9
cp /tmp/Xvfb_screen0 bin/screen.xwd
cat /tmp/run.txt
if grep -qi 'error' /tmp/run.txt; then exit 1; fi
