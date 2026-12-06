@testable import Core
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

@Suite struct NagamochiCompositionHistoryTests {
    private let name = ZenzaiCheckpointTerm(reading: "イワセ", surface: "岩瀬")
    private let verb = ZenzaiCheckpointTerm(reading: "ムカウ", surface: "向かう")

    @Test func partialCorrectionRetainsTheCorrectedDictionaryTerm() {
        let original = NagamochiCompositionHistory.Original(reading: "いわせにむかう", surface: "岩世に向かう", terms: [self.verb])
        let history = NagamochiCompositionHistory(original: original, hasExplicitSelection: true, parts: [
            .init(reading: "いわせに", surface: "岩瀬に", correctionReading: nil, terms: [self.name]),
            .init(reading: "むかう", surface: "向かう", correctionReading: nil, terms: [self.verb])
        ])
        let batch = history.batch()
        guard case .correction(let reading, let surface)? = batch.records.first else {
            Issue.record("Expected a correction for the whole composition")
            return
        }
        #expect(batch.records.count == 1)
        #expect(reading == "いわせにむかう")
        #expect(surface == "岩瀬に向かう")
        #expect(batch.correctionTerms == [0: [self.name]])
    }

    @Test func partialSelectionWithoutAChangeIsAnOrdinaryConfirmation() {
        let original = NagamochiCompositionHistory.Original(reading: "いわせにむかう", surface: "岩瀬に向かう", terms: [self.name, self.verb])
        let history = NagamochiCompositionHistory(original: original, hasExplicitSelection: true, parts: [
            .init(reading: "いわせに", surface: "岩瀬に", correctionReading: nil, terms: [self.name]),
            .init(reading: "むかう", surface: "向かう", correctionReading: nil, terms: [self.verb])
        ])
        let batch = history.batch()
        #expect(batch.records.count == 2)
        #expect(batch.correctionTerms.isEmpty)
        for record in batch.records {
            if case .correction = record { Issue.record("Expected only confirmations") }
        }
    }

    @Test func unrecordablePartDoesNotJoinTwoSpans() {
        let history = NagamochiCompositionHistory(original: nil, hasExplicitSelection: true, parts: [
            .init(reading: "むかう", surface: "向かう", correctionReading: nil, terms: [self.verb]),
            nil,
            .init(reading: "いわせ", surface: "岩瀬", correctionReading: "イワセ", terms: [self.name])
        ])
        let batch = history.batch()
        #expect(batch.records.count == 2)
        #expect(batch.correctionTerms == [1: [self.name]])
    }
}
