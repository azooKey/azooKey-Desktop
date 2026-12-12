# Nagamochi 対応ビルド

Apple Silicon の Mac で、Zenz と Nagamochi を設定から切り替えられます。通常のビルドに必要なモデルは従来どおり Zenz です。この試用版では、Nagamochi と訂正履歴の検索、ユーザ辞書の参照を初期状態で有効にします。

1. [AZKKC の手順](https://github.com/azooKey/AzooKeyKanaKanjiConverter/blob/641ef7bb6250801c8e408ab96f2b389346de968b/Docs/NagamochiBackend.md)で `libazk-nagamochi.dylib` をビルドします。
2. その出力先に、第2版の Stage 2 GGUF を `nagamochi-stage2-Q5_K_M.gguf` として置きます。ビルドには GGUF、`libazk-nagamochi.dylib`、`LLAMA-LICENSE` が必要です。
3. Xcode のビルド設定 `NAGAMOCHI_ASSETS_DIR` にそのディレクトリを渡します。この任意のビルドでは、コピー元を参照できるようスクリプトのサンドボックスを解除します。

```sh
xcodebuild -project azooKeyMac.xcodeproj -scheme azooKeyMac \
  -configuration Release -destination 'generic/platform=macOS' \
  NAGAMOCHI_ASSETS_DIR=/absolute/path/to/nagamochi-assets \
  ENABLE_USER_SCRIPT_SANDBOXING=NO clean build
```

パッケージを作る場合は `NAGAMOCHI_ASSETS_DIR=/absolute/path/to/nagamochi-assets bash pkgbuild.sh` で同じファイルをアーカイブに同梱できます。

設定の詳細タブで「変換モデル」から Nagamochi を選びます。「Nagamochiで過去の訂正を検索」を切ると Last から変換します。「Nagamochiでユーザ辞書を参照」は、変換時に該当する辞書項目を一時的に状態に追加する設定です。どちらも履歴学習の設定に従います。

通常確定と訂正確定は、AZKKC が App Group の `Library/Application Support/azooKey/goose-history` に保存します。同じ GGUF なら Desktop 試用版の保存状態を引き継ぎます。
