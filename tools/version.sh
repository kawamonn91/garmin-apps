#!/bin/bash
# 全アプリ共通の版を出力する。manifest.xml の間で版がそろっていなければ失敗する
set -euo pipefail
cd "$(dirname "$0")/.."
versions="$(sed -n 's/.*<iq:application.* version="\([^"]*\)".*/\1/p' snowboard/manifest.xml drive/manifest.xml)"
if [ "$(wc -l <<< "$versions")" != 2 ] || [ "$(sort -u <<< "$versions" | wc -l)" != 1 ]; then
    echo "manifest.xml の version がそろっていません: ${versions//$'\n'/ }" >&2
    exit 1
fi
head -n 1 <<< "$versions"
