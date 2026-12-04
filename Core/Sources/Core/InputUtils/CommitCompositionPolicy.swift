import Foundation

/// 入力先アプリから `commitComposition` が呼ばれたとき、未確定文字列を確定してよいかを決める。
///
/// 入力先が「未確定文字列はまだある（`markedRange()` が空でない）のに、文字数が 0 で選択範囲もない」という
/// 食い違った状態のまま `commitComposition` を呼んでくることがある（macOS の「メモ」で、長いメモに入力しているときに確認）。
/// この状態のあいだは `insertText` で確定しても反映されない。入力先の中では元の未確定文字列が未確定のまま残るため、
/// 次の `setMarkedText`（または素通りした Enter）がそれを置き換え、確定したはずの文字が消える。
///
/// この状態のときは確定せず、未確定文字列をそのまま続ける。
/// 次の `setMarkedText` が入力先に残った未確定文字列を丸ごと置き換えるので、入力は正しくつながる。
/// アプリは名指しせず、入力先の状態だけで判定する。
public enum CommitCompositionPolicy {
    /// `commitComposition` が呼ばれても確定せず、未確定文字列を続けるべきか
    /// - Parameters:
    ///   - markedRange: 入力先の未確定範囲（`IMKTextInput.markedRange()`）
    ///   - selectedRange: 入力先の選択範囲（`IMKTextInput.selectedRange()`）
    ///   - clientLength: 入力先の文字数（`IMKTextInput.length()`）
    public static func shouldKeepComposition(markedRange: NSRange, selectedRange: NSRange, clientLength: Int) -> Bool {
        let clientStillHasMarkedText = markedRange.location != NSNotFound && markedRange.length > 0
        let clientReportsNoText = clientLength == 0 && selectedRange.location == NSNotFound
        return clientStillHasMarkedText && clientReportsNoText
    }
}
