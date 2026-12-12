import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary

/// Zenzの訂正モデルと探索状態を、通常変換から離れた直列キューで保持します。
actor ZenzTypoCorrectionWorker {
    static let shared = ZenzTypoCorrectionWorker()

    private var loaded: (weightURL: URL, search: ZenzTypoCorrectionSession)?
    private var compositionID: UUID?

    func prepare(
        weightURL: URL,
        compositionID: UUID,
        composingText: ComposingText,
        inputStyle: InputStyle,
        leftSideContext: String
    ) -> String? {
        guard !Task.isCancelled else {
            return nil
        }
        if self.loaded?.weightURL != weightURL {
            guard DebugTypoCorrectionWeights.canReadWeights(at: weightURL),
                  let search = try? ZenzTypoCorrectionSession(weightURL: weightURL) else {
                return nil
            }
            self.loaded = (weightURL, search)
        }
        guard let search = self.loaded?.search else {
            return nil
        }
        if self.compositionID != compositionID {
            search.reset()
            self.compositionID = compositionID
        }
        return search.requestCandidates(
            composingText: composingText, inputStyle: inputStyle, leftSideContext: leftSideContext
        ).first?.convertedText.toHiragana()
    }
}
