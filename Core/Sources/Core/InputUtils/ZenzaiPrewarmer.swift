import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary

/// Zenzai のモデル読み込みと GPU (Metal) の初回初期化を、最初の入力より前に済ませる。
///
/// Metal のシェーダー/パイプラインのコンパイル結果はユーザーキャッシュに保存されるが、
/// Mac の起動直後などキャッシュが無い状態では初回の変換が数秒かかる。
/// この処理は最初の `requestCandidates` の中でメインスレッド上で行われるため、
/// 起動直後の入力が引っかかる原因になる。
///
/// モデル(native)と推論コンテキストは同一モデルであれば Converter 間で共有されるため、
/// 使い捨ての Converter でバックグラウンドから一度変換を走らせておけば、
/// 実際の Converter は初回からロード済みのモデルを使える。
public enum ZenzaiPrewarmer {
    /// バックグラウンドで1回だけウォームアップする。完了したら `completion` を呼ぶ。
    public static func prewarm(
        resourcesDirectoryURL: URL? = nil,
        completion: (@Sendable (TimeInterval) -> Void)? = nil
    ) {
        Task.detached(priority: .utility) {
            let start = Date()
            Self.run(resourcesDirectoryURL: resourcesDirectoryURL)
            completion?(Date().timeIntervalSince(start))
        }
    }

    /// 同期版。テストや計測のために公開している。呼び出し元のスレッドを塞ぐ。
    public static func run(resourcesDirectoryURL: URL? = nil) {
        let resources = resourcesDirectoryURL
            ?? Bundle.main.resourceURL
            ?? Bundle.main.bundleURL.appendingPathComponent("Contents/Resources", isDirectory: true)
        let weight = resources.appendingPathComponent("ggml-model-Q5_K_M.gguf", isDirectory: false)
        guard FileManager.default.fileExists(atPath: weight.path) else {
            return
        }
        let scratch = FileManager.default.temporaryDirectory
            .appendingPathComponent("azooKey-zenzai-prewarm-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }

        let converter = KanaKanjiConverter.withDefaultDictionary()
        var composingText = ComposingText()
        composingText.insertAtCursorPosition("こんにちは", inputStyle: .direct)
        let options = ConvertRequestOptions(
            requireJapanesePrediction: .disabled,
            requireEnglishPrediction: .disabled,
            keyboardLanguage: .ja_JP,
            learningType: .nothing,
            memoryDirectoryURL: scratch,
            sharedContainerURL: scratch,
            textReplacer: TextReplacer.withDefaultEmojiDictionary(),
            specialCandidateProviders: nil,
            zenzaiMode: .on(
                weight: weight,
                inferenceLimit: 1,
                personalizationMode: nil,
                versionDependentMode: .v3(.init(leftSideContext: ""))
            ),
            metadata: .init(versionString: "azooKey on macOS (prewarm)")
        )
        _ = converter.requestCandidates(composingText, options: options)
    }
}
