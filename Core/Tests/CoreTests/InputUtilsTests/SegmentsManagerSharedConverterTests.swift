import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

@MainActor
@Test func sharedConverterKeepsCompositionsIndependentAcrossDeactivation() {
    let converter = KanaKanjiConverter.withDefaultDictionary()
    func makeManager() -> SegmentsManager {
        SegmentsManager(
            kanaKanjiConverter: converter,
            applicationDirectoryURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true),
            containerURL: nil,
            context: .init(useZenzai: false)
        )
    }
    let first = makeManager()
    var second: SegmentsManager? = makeManager()

    first.insertAtCursorPosition("ohayou", inputStyle: .roman2kana)
    second?.insertAtCursorPosition("arigat", inputStyle: .roman2kana)
    #expect(first.convertTarget == "おはよう")
    #expect(second?.convertTarget == "ありがt")

    first.deactivate(flushLearningData: false)
    second?.insertAtCursorPosition("ou", inputStyle: .roman2kana)
    #expect(second?.convertTarget == "ありがとう")

    second = nil
    first.activate()
    #expect(first.convertTarget == "おはよう")
    first.insertAtCursorPosition("nihongo", inputStyle: .roman2kana)
    first.deleteBackwardFromCursorPosition()
    first.insertAtCursorPosition("go", inputStyle: .roman2kana)
    #expect(first.convertTarget == "おはようにほんご")
    first.update(requestRichCandidates: false)
    if case .selecting(let candidates, _) = first.getCurrentCandidateWindow(inputState: .selecting) {
        #expect(!candidates.isEmpty)
    } else {
        Issue.record("Expected conversion candidates after reactivation")
    }
}

@MainActor
@Test func reactivationKeepsPendingRomanInput() {
    let manager = SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true),
        containerURL: nil,
        context: .init(useZenzai: false)
    )
    manager.insertAtCursorPosition("arigat", inputStyle: .roman2kana)
    let pendingText = manager.getCurrentMarkedText(inputState: .composing)
    manager.deactivate(flushLearningData: false)
    manager.activate()
    #expect(manager.getCurrentMarkedText(inputState: .composing) == pendingText)
    manager.insertAtCursorPosition("ou", inputStyle: .roman2kana)
    #expect(manager.convertTarget == "ありがとう")
}

@MainActor
@Test func reactivationKeepsSelectedCandidateAndCommitEndsComposition() throws {
    let manager = SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true),
        containerURL: nil,
        context: .init(useZenzai: false)
    )
    manager.insertAtCursorPosition("nihongo", inputStyle: .roman2kana)
    manager.update(requestRichCandidates: true)
    manager.requestSelectingRow(1)
    let selected = try #require(manager.selectedCandidate)
    let markedText = manager.getCurrentMarkedText(inputState: .selecting)
    manager.deactivate(flushLearningData: false)
    manager.activate()
    #expect(manager.selectedCandidate == selected)
    #expect(manager.getCurrentMarkedText(inputState: .selecting) == markedText)
    guard case .selecting = manager.getCurrentCandidateWindow(inputState: .selecting) else {
        Issue.record("Expected conversion candidates after reactivation")
        return
    }
    #expect(manager.commitMarkedText(inputState: .selecting) == markedText.map(\.content).joined())
    manager.deactivate(flushLearningData: false)
    manager.activate()
    #expect(manager.isEmpty)
}

@MainActor
@Test func committingSelectedPrefixLearnsThatCandidate() throws {
    let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("partial-candidate-commit-\(UUID())", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    let defaults = Config.userDefaults
    let previousSettings = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
    var settings = previousSettings
    settings[Config.Learning.key] = try JSONEncoder().encode(Config.Learning.Value.inputAndOutput)
    defaults.setVolatileDomain(settings, forName: UserDefaults.argumentDomain)
    defer { defaults.setVolatileDomain(previousSettings, forName: UserDefaults.argumentDomain) }

    let manager = SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: directory,
        containerURL: nil,
        context: .init(useZenzai: false)
    )
    manager.insertAtCursorPosition("とうきょうです", inputStyle: .direct)
    manager.editSegment(count: -2)
    guard case .selecting(let candidates, _) = manager.getCurrentCandidateWindow(inputState: .selecting) else {
        Issue.record("Expected candidates for the first segment")
        return
    }
    let index = try #require(candidates.firstIndex { $0.text == "東京" })
    manager.requestSelectingRow(index)

    #expect(manager.commitMarkedText(inputState: .selecting) == "東京です")
    #expect(manager.isEmpty)
    manager.deactivate()

    let learned = try Data(contentsOf: directory.appendingPathComponent("memory0.loudstxt3"))
    #expect(learned.range(of: Data("東京".utf8)) != nil)
}

@MainActor
@Test func committingSelectedPrefixUsesDisplayedRemainder() throws {
    func makeManagerSelectingFirstSegment() throws -> (SegmentsManager, Candidate) {
        let manager = SegmentsManager(
            kanaKanjiConverter: .withDefaultDictionary(),
            applicationDirectoryURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true),
            containerURL: nil,
            context: .init(useZenzai: false)
        )
        manager.insertAtCursorPosition("とうきょうにいく", inputStyle: .direct)
        manager.editSegment(count: -3)
        guard case .selecting(let candidates, _) = manager.getCurrentCandidateWindow(inputState: .selecting) else {
            throw CancellationError()
        }
        let index = try #require(candidates.firstIndex { $0.text == "東京" })
        manager.requestSelectingRow(index)
        return (manager, candidates[index])
    }

    // Enterで選んだ候補を確定しても、残りは候補選択中の表示のまま.previewingに引き継がれる
    let (enterManager, candidate) = try makeManagerSelectingFirstSegment()
    let remainder = try #require(enterManager.getCurrentMarkedText(inputState: .selecting).map(\.content).last)
    #expect(remainder != "にいく")
    enterManager.prefixCandidateCommited(candidate, leftSideContext: "")
    #expect(enterManager.getCurrentMarkedText(inputState: .previewing).map(\.content) == [remainder])

    let (manager, _) = try makeManagerSelectingFirstSegment()
    #expect(manager.commitMarkedText(inputState: .selecting) == "東京" + remainder)
    #expect(manager.isEmpty)
}

@MainActor
@Test func committingSelectedWholeCandidateCommitsOnlyThatCandidate() throws {
    let manager = SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true),
        containerURL: nil,
        context: .init(useZenzai: false)
    )
    manager.insertAtCursorPosition("とうきょう", inputStyle: .direct)
    manager.update(requestRichCandidates: true)
    guard case .selecting(let candidates, _) = manager.getCurrentCandidateWindow(inputState: .selecting) else {
        Issue.record("Expected candidates")
        return
    }
    let index = try #require(candidates.firstIndex { $0.text == "東京" })
    manager.requestSelectingRow(index)

    #expect(manager.commitMarkedText(inputState: .selecting) == "東京")
    #expect(manager.isEmpty)
}
