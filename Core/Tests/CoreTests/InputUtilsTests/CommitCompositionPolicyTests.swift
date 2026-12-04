import Core
import Foundation
import Testing

private let notFound = NSRange(location: NSNotFound, length: 0)

@Test func commitCompositionPolicyKeepsCompositionWhenClientIsInconsistent() {
    // 未確定文字列はあるのに、文字数が 0 で選択範囲もない（確定しても反映されない）ときは未確定を続ける
    #expect(CommitCompositionPolicy.shouldKeepComposition(markedRange: NSRange(location: 30345, length: 1), selectedRange: notFound, clientLength: 0))
    #expect(CommitCompositionPolicy.shouldKeepComposition(markedRange: NSRange(location: 0, length: 3), selectedRange: notFound, clientLength: 0))
}

@Test func commitCompositionPolicyCommitsWhenClientIsAttached() {
    // 入力先が普通に取れるときは、これまでどおり確定する
    #expect(!CommitCompositionPolicy.shouldKeepComposition(markedRange: NSRange(location: 29472, length: 7), selectedRange: NSRange(location: 29479, length: 0), clientLength: 29519))
    #expect(!CommitCompositionPolicy.shouldKeepComposition(markedRange: NSRange(location: 0, length: 2), selectedRange: NSRange(location: 2, length: 0), clientLength: 2))
    // 文字数か選択範囲のどちらかが取れていれば確定する
    #expect(!CommitCompositionPolicy.shouldKeepComposition(markedRange: NSRange(location: 118, length: 2), selectedRange: notFound, clientLength: 120))
    #expect(!CommitCompositionPolicy.shouldKeepComposition(markedRange: NSRange(location: 0, length: 2), selectedRange: NSRange(location: 2, length: 0), clientLength: 0))
}

@Test func commitCompositionPolicyCommitsWhenClientHasNoMarkedText() {
    // 入力先に未確定文字列がない（未確定範囲を返さないアプリを含む）ときは、これまでどおり確定する
    #expect(!CommitCompositionPolicy.shouldKeepComposition(markedRange: notFound, selectedRange: notFound, clientLength: 0))
    #expect(!CommitCompositionPolicy.shouldKeepComposition(markedRange: NSRange(location: 5, length: 0), selectedRange: notFound, clientLength: 0))
}
