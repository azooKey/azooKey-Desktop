import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

/// Mac 起動直後(ページキャッシュが空、プロセス初回)の初回変換の遅さを再現・計測するテスト。
/// 通常のテスト実行ではスキップされる。`scripts/cold-start-repro.sh` から実行する。
///
/// 環境変数:
/// - `AZOOKEY_COLD_START=1`: 有効化
/// - `AZOOKEY_COLD_START_ZENZAI=0|1`: Zenzai の on/off (既定 1)
/// - `AZOOKEY_COLD_START_BUDGET_MS`: 初回変換の許容時間。超えたら失敗 (未指定なら計測のみ)
private let coldStartEnabled = ProcessInfo.processInfo.environment["AZOOKEY_COLD_START"] == "1"

@MainActor
@Test(.enabled(if: coldStartEnabled))
func firstConversionLatencyAfterColdStart() throws {
    let env = ProcessInfo.processInfo.environment
    let useZenzai = env["AZOOKEY_COLD_START_ZENZAI"] != "0"
    // #filePath: .../Core/Tests/CoreTests/InputUtilsTests/ThisFile.swift
    let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let resources = repoRoot.appendingPathComponent("azooKeyMac/Resources/gguf", isDirectory: true)
    if useZenzai {
        try #require(FileManager.default.fileExists(atPath: resources.appendingPathComponent("ggml-model-Q5_K_M.gguf").path))
    }

    func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }
    func ms(_ start: UInt64) -> Double { Double(now() - start) / 1_000_000 }

    // AZOOKEY_COLD_START_PREWARM=1: アプリ起動時のウォームアップを、入力前にバックグラウンドで済ませた状態を再現する。
    var prewarmMs: Double?
    if useZenzai, env["AZOOKEY_COLD_START_PREWARM"] == "1" {
        let s = now()
        let done = DispatchSemaphore(value: 0)
        ZenzaiPrewarmer.prewarm(resourcesDirectoryURL: resources) { _ in done.signal() }
        done.wait()
        prewarmMs = ms(s)
    }

    let t0 = now()
    let converter = KanaKanjiConverter.withDefaultDictionary()
    let tConverter = ms(t0)
    let manager = SegmentsManager(
        kanaKanjiConverter: converter,
        applicationDirectoryURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true),
        containerURL: nil,
        context: .init(useZenzai: useZenzai, resourcesDirectoryURL: resources)
    )
    manager.activate()

    // 実運用と同じく、1文字ずつ入力して毎回 update する。
    var perKey: [Double] = []
    for ch in "konnnichiha" {
        let t = now()
        manager.insertAtCursorPosition(String(ch), inputStyle: .roman2kana)
        manager.update(requestRichCandidates: false)
        perKey.append(ms(t))
    }
    let report = """
    [cold-start] prewarm=\(prewarmMs.map { String(format: "%.1f", $0) + "ms" } ?? "none")
    [cold-start] zenzai=\(useZenzai) converterInit=\(String(format: "%.1f", tConverter))ms
    [cold-start] perKey(ms)=\(perKey.map { String(format: "%.1f", $0) }.joined(separator: ", "))
    [cold-start] first=\(String(format: "%.1f", perKey[0]))ms steadyMedian=\(String(format: "%.1f", perKey.dropFirst(3).sorted()[perKey.dropFirst(3).count / 2]))ms
    """
    print(report)

    if let budget = env["AZOOKEY_COLD_START_BUDGET_MS"].flatMap(Double.init) {
        #expect(perKey[0] < budget, "初回変換が \(perKey[0])ms かかった (許容 \(budget)ms)")
    }
}
