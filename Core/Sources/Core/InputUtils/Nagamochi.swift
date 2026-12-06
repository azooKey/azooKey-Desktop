import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary

struct Nagamochi {
    let weight: URL
    let library: URL

    static func bundled(resources: URL, frameworks: URL?) -> Self? {
        #if os(macOS) && arch(arm64)
        guard let frameworks else {
            return nil
        }
        let weight = resources.appendingPathComponent("nagamochi-stage2-Q5_K_M.gguf", isDirectory: false)
        let library = frameworks.appendingPathComponent("libazk-nagamochi.dylib", isDirectory: false)
        guard FileManager.default.isReadableFile(atPath: weight.path),
              FileManager.default.isReadableFile(atPath: library.path) else {
            return nil
        }
        return Self(weight: weight, library: library)
        #else
        return nil
        #endif
    }

    static func historyDirectory(memoryDirectory: URL) -> URL {
        memoryDirectory.deletingLastPathComponent().appendingPathComponent("goose-history", isDirectory: true)
    }

    func mode(
        historyDirectory: URL?,
        left: String? = nil,
        right: String? = nil,
        requestRichCandidates: Bool = false
    ) -> ConvertRequestOptions.ZenzaiMode {
        .nagamochi(
            weight: self.weight,
            backendLibrary: self.library,
            inferenceLimit: Config.ZenzaiInferenceLimit().value,
            requestRichCandidates: requestRichCandidates,
            context: .init(leftSideContext: left, rightSideContext: right, enableAlignmentSeparator: true),
            correctionHistoryDirectory: historyDirectory,
            searchCorrectionCheckpoints: Config.NagamochiCheckpointSearch().value,
            useUserDictionaryHistory: Config.NagamochiUserDictionary().value
        )
    }
}

/// Reassembles text committed in parts before deciding whether it taught a reading.
struct NagamochiCompositionHistory {
    struct Original {
        let reading: String
        let surface: String
        let terms: Set<ZenzaiCheckpointTerm>
    }

    struct Part {
        let reading: String?
        let surface: String
        let correctionReading: String?
        let terms: [ZenzaiCheckpointTerm]
    }

    struct Batch {
        var records: [KanaKanjiConverter.ZenzaiHistoryRecord] = []
        var correctionTerms: [Int: [ZenzaiCheckpointTerm]] = [:]
    }

    let original: Original?
    var hasExplicitSelection = false
    var parts: [Part?] = []

    static func canRecord(_ text: String) -> Bool {
        text.contains(where: { !$0.isNewline }) && !text.unicodeScalars.contains {
            (0xEE00...0xEE08).contains($0.value)
        }
    }

    func batch() -> Batch {
        let parts = self.parts.compactMap { $0 }
        let readings = parts.compactMap(\.reading)
        if parts.count > 1, parts.count == self.parts.count, readings.count == parts.count,
           readings.allSatisfy(Self.canRecord) {
            let reading = readings.joined()
            let surface = parts.map(\.surface).joined()
            let changedFromOriginal = self.hasExplicitSelection && self.original.map {
                $0.reading == reading && $0.surface != surface
            } == true
            if changedFromOriginal || parts.contains(where: { $0.correctionReading != nil }) {
                let originalTerms = self.original?.terms ?? []
                let terms = parts.flatMap(\.terms).filter { !originalTerms.contains($0) }
                return .init(records: [.correction(reading: reading, surface: surface)], correctionTerms: [0: terms])
            }
        }
        return parts.reduce(into: Batch()) { batch, part in
            if let reading = part.correctionReading {
                batch.correctionTerms[batch.records.count] = part.terms
                batch.records.append(.correction(reading: reading, surface: part.surface))
            } else {
                batch.records.append(.confirmation(surface: part.surface))
            }
        }
    }
}
