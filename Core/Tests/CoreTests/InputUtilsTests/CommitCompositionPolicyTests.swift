import Core
import Foundation
import Testing

private let notFound = NSRange(location: NSNotFound, length: 0)

private func shouldKeep(markedRange: NSRange, selectedRange: NSRange, clientLength: Int) -> Bool {
    CommitCompositionPolicy.shouldKeepComposition(
        markedRange: { markedRange },
        selectedRange: { selectedRange },
        clientLength: { clientLength }
    )
}

@Test func commitCompositionPolicyKeepsCompositionWhenClientIsInconsistent() {
    // 未確定文字列はあるのに、文字数が 0 で選択範囲もない（確定しても反映されない）ときは未確定を続ける
    #expect(shouldKeep(markedRange: NSRange(location: 30345, length: 1), selectedRange: notFound, clientLength: 0))
    #expect(shouldKeep(markedRange: NSRange(location: 0, length: 3), selectedRange: notFound, clientLength: 0))
}

@Test func commitCompositionPolicyCommitsWhenClientIsAttached() {
    // 入力先が普通に取れるときは、これまでどおり確定する
    #expect(!shouldKeep(markedRange: NSRange(location: 29472, length: 7), selectedRange: NSRange(location: 29479, length: 0), clientLength: 29519))
    #expect(!shouldKeep(markedRange: NSRange(location: 0, length: 2), selectedRange: NSRange(location: 2, length: 0), clientLength: 2))
    // 文字数か選択範囲のどちらかが取れていれば確定する
    #expect(!shouldKeep(markedRange: NSRange(location: 118, length: 2), selectedRange: notFound, clientLength: 120))
    #expect(!shouldKeep(markedRange: NSRange(location: 0, length: 2), selectedRange: NSRange(location: 2, length: 0), clientLength: 0))
}

@Test func commitCompositionPolicyCommitsWhenClientHasNoMarkedText() {
    // 入力先に未確定文字列がない（未確定範囲を返さないアプリを含む）ときは、これまでどおり確定する
    #expect(!shouldKeep(markedRange: notFound, selectedRange: notFound, clientLength: 0))
    #expect(!shouldKeep(markedRange: NSRange(location: 5, length: 0), selectedRange: notFound, clientLength: 0))
}

@Test func commitCompositionPolicySkipsQueriesOnceDecided() {
    // 入力先への問い合わせは同期で重いことがあるため、判定がついた後の問い合わせは呼ばない
    // 未確定範囲が空なら、選択範囲と文字数は問い合わせない
    #expect(!CommitCompositionPolicy.shouldKeepComposition(
        markedRange: { notFound },
        selectedRange: {
            Issue.record("未確定範囲が空なのに selectedRange を問い合わせた")
            return notFound
        },
        clientLength: {
            Issue.record("未確定範囲が空なのに length を問い合わせた")
            return 0
        }
    ))
    // 選択範囲が取れたら、文字数は問い合わせない
    #expect(!CommitCompositionPolicy.shouldKeepComposition(
        markedRange: { NSRange(location: 0, length: 2) },
        selectedRange: { NSRange(location: 2, length: 0) },
        clientLength: {
            Issue.record("選択範囲が取れたのに length を問い合わせた")
            return 0
        }
    ))
}
