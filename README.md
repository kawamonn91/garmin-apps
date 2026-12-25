# garmin-apps

Garmin vívoactive 5 用の Connect IQ アプリ集（Monkey C）。

| アプリ | 内容 |
|---|---|
| `snowboard` | スノーボードの記録。速度・最高速度・滑走本数・滑降高度・心拍。滑走とリフトの境目で自動ラップ |
| `drive` | 車の運転の記録。速度・距離・平均速度・急ブレーキ／急加速の回数（約 0.3 G 以上） |

軌跡・心拍・速度は普通のアクティビティと同じように保存され、Garmin Connect に同期されます。

## 使い方

- **開始・一時停止**: 右上のボタン（誤操作を防ぐため、画面のタップでは止まりません）
- **保存・破棄**: 一時停止で出るメニューから選ぶ
- 「GPS 測位中」の表示が消えてから始めると、軌跡が正確になります
- 運転中は時計を操作・注視しないでください。開始と停止は停車中に行ってください

## 時計に入れる

1. [Releases](../../releases) から `.prg` をダウンロードする
2. 時計を USB で PC につなぎ、時計の `GARMIN/APPS` フォルダに `.prg` をコピーする
3. 取り外すと、アプリの一覧に出る

## 制限

- vívoactive 5 には気圧高度計がないため、本数と滑降高度は GPS の高度から求めた目安です（15 m 未満の上下は数えません）
- 急ブレーキ・急加速は、GPS の速度（1 秒ごと）から求めた目安です
- 本数や急ブレーキの回数は FIT ファイルに入りますが、Garmin Connect に表示されるのは Connect IQ Store 経由で入れた場合だけです

## 開発

- `common/` … 両アプリ共通（記録・画面・操作）。各アプリは `Tracker` を継承し、`createTracker()` を定義する
- ビルドとテスト（SDK 入りのコンテナを使う。イメージは `.github/workflows/ci.yml` の `IMAGE`）:
  `docker run --rm -v "$PWD:/work" -w /work --entrypoint bash <IMAGE> tools/build.sh snowboard`
- リリース: 両方の `manifest.xml` の `version` を上げてマージし、同じ版のタグ（`v0.1.0`）を push する
- 署名鍵は GitHub Secrets の `DEVELOPER_KEY_BASE64` に置く。リポジトリには入れない
