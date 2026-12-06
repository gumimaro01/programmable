# PROGRAMMABLE（プログラマブル）

iPhone / Android 向けのプログラム構築型セミオートバトルRPG。Flutter 製。

## いま入っているもの：バトルループのプロトタイプ

- ブロックを上から順に実行し、最後まで行くと先頭に戻る
- 1ブロックの処理時間 = 0.5秒 × ブロックの重さ ÷ CPU速度（重撃は重さ2）
- 敵を倒すと即座に次の階層へ（10階層ごとに中ボス、100階層ごとに大ボス）
- 1階層30秒以内に倒せないとタイムオーバーでラン終了
- UIはテキストと簡単な図形のみ（Figma「07 バトル」「08 リザルト」準拠）

<img src="docs/battle_screen.png" width="300">

## コード構成

| ファイル | 内容 |
| --- | --- |
| `lib/battle/blocks.dart` | コードブロック定義（威力・重さ・コストGB） |
| `lib/battle/hardware.dart` | CPU / RAM / SSD の初期構成 |
| `lib/battle/program.dart` | プログラムファイルとSSD・RAM上限チェック |
| `lib/battle/balance.dart` | 制限時間、敵HPカーブ、ボス階層 |
| `lib/battle/battle_engine.dart` | バトル本体（Flutter非依存・テスト可能） |
| `lib/ui/` | 画面（ファイル選択・バトル・リザルト） |

## 仕様書に無いため仮置きしている値

`PLACEHOLDER` コメントで印を付けています。

- 敵HP：60 × 1.12^(階層-1)、中ボス×3、大ボス×8
- 制限時間30秒は階層ごとにリセット
- クロックアップのコスト1GB、増幅・クロックアップ・ループの重さ1
- ループは直前のブロックを、そのブロックの処理時間で再実行
- ブロックの効果は処理時間が終わった時点で発動。倒した時の余剰ダメージは次の階層に持ち越さない

## 動かし方

```sh
flutter pub get
flutter test
flutter run
```

## GitHub Pages で公開（iPhoneのSafariで確認用）

`main` にプッシュ（PRをマージ）すると `.github/workflows/deploy-pages.yml` がテスト→Webビルド→Pagesへの公開を自動で行います。Actionsタブから手動実行もできます。

最初に一度だけ、リポジトリの Settings → Pages → 「Build and deployment」の Source を **GitHub Actions** にしてください。公開URLは `https://gumimaro01.github.io/programmable/` です。

※ 非公開リポジトリでPagesを使うには GitHub Pro 以上のプランが必要です。
