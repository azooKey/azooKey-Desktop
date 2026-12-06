@testable import Core
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

@Test func liveCandidateSelectionKeepsMatchingPrefix() {
    let composingText = makeComposingText("てをあらいます")
    let live = makeCandidate("手を洗います", count: 7)
    let prefix = makeCandidate("手を", count: 2)

    #expect(SegmentsManager.prioritizingLiveCandidate(live, in: [prefix, live], for: composingText) == nil)
}

@Test func liveCandidateSelectionMovesDisplayedCandidateAheadOfDifferentSpelling() throws {
    let composingText = makeComposingText("には")
    let live = makeCandidate("二波", count: 2)
    let alternative = makeCandidate("には", count: 2)
    let partial = makeCandidate("に", count: 1)

    for first in [alternative, partial] {
        let candidates = try #require(SegmentsManager.prioritizingLiveCandidate(
            live, in: [first, live], for: composingText
        ))
        #expect(candidates == [live, first])
    }
}

@Test func liveCandidateSelectionRestoresMissingCandidateForTheWholeInput() throws {
    var composingText = ComposingText()
    composingText.insertAtCursorPosition("niha", inputStyle: .mapped(id: .defaultRomanToKana))
    let live = makeCandidate("二波", count: 2)
    composingText.insertAtCursorPosition([.init(piece: .compositionSeparator, inputStyle: .mapped(id: .defaultRomanToKana))])
    let alternative = makeCandidate("には", count: 2)
    let candidates = try #require(SegmentsManager.prioritizingLiveCandidate(
        live, in: [alternative], for: composingText
    ))

    #expect(candidates.map(\.text) == ["二波", "には"])
    composingText.prefixComplete(composingCount: candidates[0].composingCount)
    #expect(composingText.isEmpty)
    #expect(composingText.input.isEmpty)
}

private func makeComposingText(_ reading: String) -> ComposingText {
    var composingText = ComposingText()
    composingText.insertAtCursorPosition(reading, inputStyle: .direct)
    return composingText
}

private func makeCandidate(_ text: String, count: Int) -> Candidate {
    Candidate(text: text, value: 0, composingCount: .surfaceCount(count), lastMid: 0, data: [])
}
