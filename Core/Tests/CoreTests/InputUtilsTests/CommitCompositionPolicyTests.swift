import Core
import Foundation
import Testing

@Test func commitCompositionPolicyKeepsCompositionWhenNotesIsDetached() {
    // 「メモ」で入力先が空のときは、確定しても反映されないので未確定を続ける
    #expect(CommitCompositionPolicy.shouldKeepComposition(bundleIdentifier: "com.apple.Notes", clientLength: 0, selectedLocation: NSNotFound))
}

@Test func commitCompositionPolicyCommitsWhenNotesIsAttached() {
    // 「メモ」でも入力先が普通に取れるときは、これまでどおり確定する
    #expect(!CommitCompositionPolicy.shouldKeepComposition(bundleIdentifier: "com.apple.Notes", clientLength: 29519, selectedLocation: 29479))
    #expect(!CommitCompositionPolicy.shouldKeepComposition(bundleIdentifier: "com.apple.Notes", clientLength: 0, selectedLocation: 0))
    #expect(!CommitCompositionPolicy.shouldKeepComposition(bundleIdentifier: "com.apple.Notes", clientLength: 120, selectedLocation: NSNotFound))
}

@Test func commitCompositionPolicyCommitsInOtherApps() {
    // ほかのアプリでは、入力先が空でもこれまでどおり確定する
    #expect(!CommitCompositionPolicy.shouldKeepComposition(bundleIdentifier: "com.apple.Safari", clientLength: 0, selectedLocation: NSNotFound))
    #expect(!CommitCompositionPolicy.shouldKeepComposition(bundleIdentifier: nil, clientLength: 0, selectedLocation: NSNotFound))
}
