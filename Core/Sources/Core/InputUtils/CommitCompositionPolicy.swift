import Foundation

/// 入力先アプリから `commitComposition` が呼ばれたとき、未確定文字列を確定してよいかを決める。
///
/// macOS の「メモ」では、長いメモで入力していると、キー操作なしに `commitComposition` が呼ばれることがある。
/// このとき入力先は一時的に空（`length()` が 0、`selectedRange()` が `NSNotFound`）になっていて、
/// `insertText` で確定しても反映されない。「メモ」の中では元の未確定文字列が未確定のまま残るため、
/// 次の `setMarkedText`（または素通りした Enter）がそれを置き換え、確定したはずの文字が消える。
///
/// この状態のときは確定せず、未確定文字列をそのまま続ける。
/// 次の `setMarkedText` が「メモ」に残った未確定文字列を丸ごと置き換えるので、入力は正しくつながる。
public enum CommitCompositionPolicy {
    /// 入力先が空のまま `commitComposition` が呼ばれることを確認したアプリ
    static let bundleIdentifiersKeepingCompositionWhileDetached: Set<String> = ["com.apple.Notes"]

    /// `commitComposition` が呼ばれても確定せず、未確定文字列を続けるべきか
    /// - Parameters:
    ///   - bundleIdentifier: 入力先アプリのバンドル ID
    ///   - clientLength: 入力先の文字数（`IMKTextInput.length()`）
    ///   - selectedLocation: 入力先の選択範囲の位置（`IMKTextInput.selectedRange().location`）
    public static func shouldKeepComposition(bundleIdentifier: String?, clientLength: Int, selectedLocation: Int) -> Bool {
        guard let bundleIdentifier,
              bundleIdentifiersKeepingCompositionWhileDetached.contains(bundleIdentifier) else {
            return false
        }
        return clientLength == 0 && selectedLocation == NSNotFound
    }
}
