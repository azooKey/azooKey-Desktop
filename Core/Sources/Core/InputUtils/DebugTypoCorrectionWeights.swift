import Crypto
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

public enum DebugTypoCorrectionState: Sendable, Equatable {
    case downloaded
    case failed
    case notDownloaded
}

public enum DebugTypoCorrectionWeightsError: LocalizedError, Sendable {
    case invalidHTTPStatus(Int)
    case invalidWeights

    public var errorDescription: String? {
        switch self {
        case .invalidHTTPStatus(let status):
            return "訂正モデルのダウンロードに失敗しました (HTTP \(status))"
        case .invalidWeights:
            return "訂正モデルの整合性を確認できませんでした"
        }
    }
}

public enum DebugTypoCorrectionWeights {
    private static let revision = "d2c22f9a21ebbcf8e1ea9bda6a7a44f3d97035d3"
    private static let fileName = "ggml-model-Q8_0.gguf"
    private static let fileSize = 58_415_808
    private static let sha256 = "47267b1158ef284d6b1229afd96c66ac6e1c520c41f73219792c49c9381df64b"
    private static let downloadURL = URL(string: "https://huggingface.co/Miwa-Keita/zenz-v3.5-xsmall-gguf/resolve/\(revision)/\(fileName)")!

    public static func weightURL(azooKeyApplicationSupportDirectoryURL: URL) -> URL {
        azooKeyApplicationSupportDirectoryURL
            .appendingPathComponent("downloaded", isDirectory: true)
            .appendingPathComponent("zenz-v3.5-xsmall-typo-\(revision)", isDirectory: true)
            .appendingPathComponent(fileName)
    }

    static func canReadWeights(at url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]) else {
            return false
        }
        return values.isRegularFile == true && values.fileSize == Self.fileSize
            && FileManager.default.isReadableFile(atPath: url.path)
    }

    public static func state(weightURL: URL) -> DebugTypoCorrectionState {
        guard FileManager.default.fileExists(atPath: weightURL.path) else {
            return .notDownloaded
        }
        return (try? Self.validate(weightURL)) == true ? .downloaded : .failed
    }

    public static func downloadWeights(to weightURL: URL) async throws {
        let (download, response) = try await URLSession.shared.download(from: Self.downloadURL)
        defer { try? FileManager.default.removeItem(at: download) }
        if let response = response as? HTTPURLResponse, !(200 ... 299).contains(response.statusCode) {
            throw DebugTypoCorrectionWeightsError.invalidHTTPStatus(response.statusCode)
        }
        guard try Self.validate(download) else {
            throw DebugTypoCorrectionWeightsError.invalidWeights
        }

        let directory = weightURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let staging = directory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: staging) }
        try FileManager.default.copyItem(at: download, to: staging)
        try Task.checkCancellation()
        guard rename(staging.path, weightURL.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    private static func validate(_ url: URL) throws -> Bool {
        guard Self.canReadWeights(at: url) else {
            return false
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var digest = SHA256()
        while let data = try handle.read(upToCount: 1_048_576), !data.isEmpty {
            digest.update(data: data)
        }
        return digest.finalize().map { String(format: "%02x", $0) }.joined() == Self.sha256
    }
}
