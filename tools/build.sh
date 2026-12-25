#!/bin/bash
# connectiq-tester コンテナの中で動かす。使い方: tools/build.sh <アプリ> [開発者キー(.der)]
# 型チェック（strict）→ 単体テスト → 実機用 .prg → ストア用 .iq → 操作の確認と撮影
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
# ベータ版は公開版と別の ID にする決まり
sed "s/\(<iq:application id=\"\)[0-9a-f]*/\1$(cat beta-id.txt)/" manifest.xml > manifest-beta.xml
grep -q "$(cat beta-id.txt)" manifest-beta.xml
monkeyc -f beta.jungle -e -o "bin/$app-beta.iq" -y "$key" -r -l 3 -w

export DISPLAY=:1
Xvfb "$DISPLAY" -screen 0 1280x1024x24 -fbdir /tmp >/dev/null 2>&1 &
sleep 1
simulator >/dev/null 2>&1 &
sleep 5

echo "== 単体テスト"
# monkeydo は成功しても終了コードが 1 になるので、出力で判定する
timeout 120 monkeydo bin/test.prg "$device" -t | tee /tmp/result.txt || true
grep -q '^PASSED' /tmp/result.txt

echo "== 操作の確認と撮影"
# 開始ボタンを押して記録し、もう一度押して一時停止メニューから保存する
(apt-get update && apt-get install -y --no-install-recommends xdotool) >/dev/null 2>&1
shot() { cp /tmp/Xvfb_screen0 "bin/$1.xwd"; }
click() { xdotool mousemove "$1" "$2" mousedown 1; sleep 0.2; xdotool mouseup 1; }
press_lap() { click 520 590; }
swipe() { xdotool mousemove "$1" "$2" mousedown 1; for i in 1 2 3 4 5 6; do xdotool mousemove_relative -- "$3" "$4"; sleep 0.03; done; xdotool mouseup 1; }
press_start() { click 520 332; }

timeout 70 monkeydo "bin/$app.prg" "$device" >/tmp/run.txt 2>&1 &
sleep 8
shot 1-ready
press_start
sleep 5
shot 2-recording
press_lap # スノーボードは滑走に切り替わる。運転記録では何も起きない
sleep 12
shot 3-lap
swipe 200 460 30 0 # 右スワイプでは切り替わらないこと
sleep 1
shot 4-swipe-right
press_lap
sleep 1
swipe 294 520 0 -30 # スノーボードは滑走の一覧が開く
sleep 2
shot 5-detail
press_lap # 一覧を閉じる
sleep 2
press_start
sleep 2
shot 6-paused
click 294 503 # 保存
sleep 1
shot 7-saved
cat /tmp/run.txt
if grep -qi 'error' /tmp/run.txt; then exit 1; fi
