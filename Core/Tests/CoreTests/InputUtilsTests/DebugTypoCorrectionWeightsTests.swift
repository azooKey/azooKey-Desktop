@testable import Core
import Foundation
import Testing

@Test func testTypoCorrectionRejectsMissingAndTruncatedWeights() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let url = DebugTypoCorrectionWeights.weightURL(azooKeyApplicationSupportDirectoryURL: directory)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    #expect(DebugTypoCorrectionWeights.state(weightURL: url) == .notDownloaded)
    try Data([0]).write(to: url)
    #expect(!DebugTypoCorrectionWeights.canReadWeights(at: url))
    #expect(DebugTypoCorrectionWeights.state(weightURL: url) == .failed)
}
