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
    ///
    /// 入力先への問い合わせは同期で行われ、時間がかかることがある（#395）。
    /// そのため値ではなくクロージャで受け取り、`markedRange` → `selectedRange` → `clientLength` の順に、
    /// 判定に必要なときだけ呼ぶ。判定がついた時点で、残りは呼ばない。
    /// - Parameters:
    ///   - markedRange: 入力先の未確定範囲を返す（`IMKTextInput.markedRange()`）
    ///   - selectedRange: 入力先の選択範囲を返す（`IMKTextInput.selectedRange()`）。未確定範囲が空でないときだけ呼ぶ
    ///   - clientLength: 入力先の文字数を返す（`IMKTextInput.length()`）。選択範囲が `NSNotFound` のときだけ呼ぶ
    public static func shouldKeepComposition(
        markedRange: () -> NSRange,
        selectedRange: () -> NSRange,
        clientLength: () -> Int
    ) -> Bool {
        // 入力先に未確定文字列がなければ、これまでどおり確定する
        let marked = markedRange()
        guard marked.location != NSNotFound, marked.length > 0 else {
            return false
        }
        // 選択範囲が取れれば、入力先は普通に取れているので確定する
        guard selectedRange().location == NSNotFound else {
            return false
        }
        // 文字数も 0 なら、入力先は食い違った状態にある
        return clientLength() == 0
    }
}
