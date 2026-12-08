@testable import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

@MainActor
@Test func selectingAnotherCandidateKeepsConvertedRemainder() throws {
    let manager = makeManager()
    manager.insertAtCursorPosition("とうきょうにいく", inputStyle: .direct)
    let live = manager.getCurrentMarkedText(inputState: .composing).map(\.content).joined()
    #expect(live.hasPrefix("東京"))
    let remainder = String(live.dropFirst("東京".count))
    #expect(remainder != "にいく")

    manager.enterCandidateSelection(from: .composing, inputStyle: .direct)
    let candidates = try currentCandidates(of: manager)
    // 先頭の文節の候補を変えても、後ろはライブ変換の表示のまま
    let indices = candidates.indices.filter { reading(of: candidates[$0]) == "トウキョウ" }
    #expect(indices.count >= 2)
    for index in indices {
        manager.requestSelectingRow(index)
        let markedText = manager.getCurrentMarkedText(inputState: .selecting)
        #expect(markedText.map(\.content) == [candidates[index].text, remainder])
        #expect(markedText.map(\.focus) == [.focused, .unfocused])
    }
    let lastIndex = try #require(indices.last)
    #expect(manager.commitMarkedText(inputState: .selecting) == candidates[lastIndex].text + remainder)
    #expect(manager.isEmpty)
}

@MainActor
@Test func remainderAfterUnalignedSegmentIsConvertedAgain() throws {
    let manager = makeManager()
    manager.insertAtCursorPosition("とうきょうにいく", inputStyle: .direct)
    manager.enterCandidateSelection(from: .composing, inputStyle: .direct)
    let candidates = try currentCandidates(of: manager)
    // ライブ変換の単語の区切りに合わない文節では、後ろを変換し直す
    let index = try #require(candidates.firstIndex { reading(of: $0) == "トウ" })
    manager.requestSelectingRow(index)
    let markedText = manager.getCurrentMarkedText(inputState: .selecting).map(\.content)
    #expect(markedText.first == candidates[index].text)
    let remainder = try #require(markedText.last)
    #expect(remainder != "きょうにいく")
    #expect(manager.commitMarkedText(inputState: .selecting) == markedText.joined())
}

@MainActor
@Test func enteringSelectionAgainKeepsCarriedOverRemainder() throws {
    let manager = makeManager()
    manager.insertAtCursorPosition("とうきょうにいく", inputStyle: .direct)
    manager.enterCandidateSelection(from: .composing, inputStyle: .direct)
    let candidates = try currentCandidates(of: manager)
    let index = try #require(candidates.firstIndex { reading(of: $0) == "トウキョウ" })
    manager.requestSelectingRow(index)
    let remainder = try #require(manager.getCurrentMarkedText(inputState: .selecting).map(\.content).last)

    manager.prefixCandidateCommited(candidates[index], leftSideContext: "")
    #expect(manager.getCurrentMarkedText(inputState: .previewing).map(\.content) == [remainder])
    // .previewingから候補選択に入っても、表示は変わらない
    manager.enterCandidateSelection(from: .previewing, inputStyle: .direct)
    #expect(manager.getCurrentMarkedText(inputState: .selecting).map(\.content).joined() == remainder)
    #expect(manager.commitMarkedText(inputState: .selecting) == remainder)
}

@Test func remainderCandidateUsesWordsAfterAlignedBoundary() throws {
    let whole = makeCandidate([("東京", "トウキョウ"), ("に", "ニ"), ("行く", "イク")])
    let remainder = try #require(SegmentsManager.remainderCandidate(
        of: whole, wholeReading: "とうきょうにいく", remainderReading: "にいく", composingCount: .surfaceCount(3)
    ))
    #expect(remainder.text == "に行く")
    #expect(remainder.data.map(\.word) == ["に", "行く"])
}

@Test func remainderCandidateRejectsUnalignedBoundary() {
    let whole = makeCandidate([("東京", "トウキョウ"), ("に", "ニ"), ("行く", "イク")])
    #expect(SegmentsManager.remainderCandidate(
        of: whole, wholeReading: "とうきょうにいく", remainderReading: "きょうにいく", composingCount: .surfaceCount(6)
    ) == nil)
    var replaced = whole
    replaced.text = "東京に行く!"
    #expect(SegmentsManager.remainderCandidate(
        of: replaced, wholeReading: "とうきょうにいく", remainderReading: "にいく", composingCount: .surfaceCount(3)
    ) == nil)
}

private func makeManager() -> SegmentsManager {
    SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true),
        containerURL: nil,
        context: .init(useZenzai: false)
    )
}

@MainActor
private func currentCandidates(of manager: SegmentsManager) throws -> [Candidate] {
    guard case .selecting(let candidates, _) = manager.getCurrentCandidateWindow(inputState: .selecting) else {
        throw CancellationError()
    }
    return candidates
}

private func reading(of candidate: Candidate) -> String {
    candidate.data.map(\.ruby).joined()
}

private func makeCandidate(_ words: [(word: String, ruby: String)]) -> Candidate {
    let data = words.map { DicdataElement(word: $0.word, ruby: $0.ruby, cid: 0, mid: 0, value: 0) }
    return Candidate(text: words.map(\.word).joined(), value: 0, composingCount: .surfaceCount(8), lastMid: 0, data: data)
}
