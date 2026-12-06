@testable import Core
import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary
import Testing

private let keypadKeys: [(keyCode: UInt16, text: String)] = [
    (0x52, "0"), (0x53, "1"), (0x54, "2"), (0x55, "3"), (0x56, "4"),
    (0x57, "5"), (0x58, "6"), (0x59, "7"), (0x5B, "8"), (0x5C, "9"),
    (0x41, "."), (0x5F, ","), (0x4B, "/"), (0x43, "*"), (0x4E, "-"),
    (0x45, "+"), (0x51, "=")
]

private func makeKeypadEvent(keyCode: UInt16, text: String, modifiers: KeyEventCore.ModifierFlag = []) -> KeyEventCore {
    KeyEventCore(
        modifierFlags: modifiers,
        characters: text,
        charactersIgnoringModifiers: text,
        keyCode: keyCode
    )
}

private func event(
    _ state: InputState,
    _ userAction: UserAction,
    modifiers: KeyEventCore.ModifierFlag = []
) -> (ClientAction, ClientActionCallback) {
    state.event(
        eventCore: makeKeypadEvent(keyCode: 0x53, text: "1", modifiers: modifiers),
        userAction: userAction,
        inputLanguage: .japanese,
        liveConversionEnabled: false,
        enableDebugWindow: false,
        enableSuggestion: false
    )
}

@Test func testKeypadKeysResolveToHalfWidthDirectInput() {
    for (keyCode, text) in keypadKeys {
        let action = UserAction.getUserAction(
            eventCore: makeKeypadEvent(keyCode: keyCode, text: text),
            inputLanguage: .japanese
        )
        guard case .keypad(let resolved) = action else {
            Issue.record("Expected keypad for keyCode \(keyCode), got \(action)")
            continue
        }
        #expect(resolved == text)

        let (clientAction, callback) = event(.none, action)
        guard case .insertWithoutMarkedText(let inserted) = clientAction, case .fallthrough = callback else {
            Issue.record("Expected insertWithoutMarkedText for \(text), got \(clientAction), \(callback)")
            continue
        }
        #expect(inserted == text)
    }

    // kVK_F20 はテンキーではない
    if case .keypad = UserAction.getUserAction(eventCore: makeKeypadEvent(keyCode: 0x5A, text: "\u{F723}"), inputLanguage: .japanese) {
        Issue.record("Expected keyCode 0x5A not to be a keypad key")
    }
    // Control + テンキーはホストアプリへ渡す
    let control = UserAction.getUserAction(eventCore: makeKeypadEvent(keyCode: 0x53, text: "1", modifiers: [.control]), inputLanguage: .japanese)
    guard case .unknown = control else {
        Issue.record("Expected Control+keypad to be unknown, got \(control)")
        return
    }
}

private struct KeypadPunctuationCase {
    let keyCode: UInt16
    let text: String
    let modifiers: KeyEventCore.ModifierFlag
}

@Test func testModifiedKeypadPunctuation() {
    let cases: [KeypadPunctuationCase] = [
        .init(keyCode: 0x4B, text: "/", modifiers: [.shift]),
        .init(keyCode: 0x4B, text: "/", modifiers: [.option]),
        .init(keyCode: 0x4B, text: "/", modifiers: [.shift, .option]),
        .init(keyCode: 0x5F, text: ",", modifiers: [.option]),
        .init(keyCode: 0x41, text: ".", modifiers: [.option])
    ]
    for testCase in cases {
        let key = makeKeypadEvent(keyCode: testCase.keyCode, text: testCase.text, modifiers: testCase.modifiers)
        let action = UserAction.getUserAction(eventCore: key, inputLanguage: .japanese,
                                             transformShortcut: .init(key: "s", modifiers: [.control]))
        guard case .keypad(let resolved) = action else {
            Issue.record("Expected keypad for \(testCase.text) with \(testCase.modifiers), got \(action)")
            continue
        }
        #expect(resolved == testCase.text)
    }
    let slash = makeKeypadEvent(keyCode: 0x4B, text: "/", modifiers: [.shift])
    guard case .suggest = UserAction.getUserAction(eventCore: slash, inputLanguage: .japanese,
                                                  transformShortcut: .init(key: "/", modifiers: [.shift])) else {
        Issue.record("Expected configured shortcut to take precedence over keypad slash")
        return
    }
}

@Test func testKeypadInputInEachInputState() {
    guard case .appendDirectToMarkedText("1") = event(.composing, .keypad("1")).0 else {
        Issue.record("Expected appendDirectToMarkedText in composing")
        return
    }
    guard case .appendDirectToMarkedText("1") = event(.replaceSuggestion, .keypad("1")).0 else {
        Issue.record("Expected appendDirectToMarkedText in replaceSuggestion")
        return
    }
    for state in [InputState.previewing, .selecting] {
        let (action, callback) = event(state, .keypad("1"))
        guard case .commitMarkedTextAndInsertWithoutMarkedText("1") = action, case .transition(.none) = callback else {
            Issue.record("Expected commit and direct insert in \(state), got \(action), \(callback)")
            return
        }
    }
    guard case .insertWithoutMarkedText("`1") = event(.attachDiacritic("`"), .keypad("1")).0 else {
        Issue.record("Expected diacritic and keypad text in attachDiacritic")
        return
    }
    guard case .appendToUnicodeInput("1") = event(.unicodeInput(""), .keypad("1")).0 else {
        Issue.record("Expected keypad digit to be appended to unicode input")
        return
    }
    guard case .consume = event(.unicodeInput(""), .keypad("+")).0 else {
        Issue.record("Expected keypad symbol to be consumed in unicode input")
        return
    }
    guard case .fallthrough = event(.composing, .keypad("1"), modifiers: [.command]).0,
          case .fallthrough = event(.composing, .keypad("1"), modifiers: [.option]).0 else {
        Issue.record("Expected Command/Option + keypad to fall through")
        return
    }
}

@MainActor
@Test func testDirectKeypadInputIsNotRewrittenByKanaInput() {
    let manager = SegmentsManager(
        kanaKanjiConverter: .withDefaultDictionary(),
        applicationDirectoryURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true),
        containerURL: nil,
        context: .init(useZenzai: false)
    )
    manager.insertAtCursorPosition("a", inputStyle: .mapped(id: .defaultKanaJIS))
    manager.insertAtCursorPosition("1", inputStyle: .direct)
    #expect(manager.convertTarget.hasSuffix("1"))
}
