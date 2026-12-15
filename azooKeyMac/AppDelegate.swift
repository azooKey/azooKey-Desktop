//
//  AppDelegate.swift
//  AppDelegate
//
//  Created by ensan on 2021/09/06.
//

import Cocoa
import Core
import InputMethodKit
import KanaKanjiConverterModuleWithDefaultDictionary
import SwiftUI

// Necessary to launch this app
class NSManualApplication: NSApplication {
    let appDelegate = AppDelegate()

    override init() {
        super.init()
        self.delegate = appDelegate
    }

    required init?(coder: NSCoder) {
        // No need for implementation
        fatalError("init(coder:) has not been implemented")
    }
}

@main
class AppDelegate: NSObject, NSApplicationDelegate {
    var server: IMKServer?
    weak var configWindow: NSWindow?
    weak var userDictionaryEditorWindow: NSWindow?
    var configWindowController: NSWindowController?
    var userDictionaryEditorWindowController: NSWindowController?
    let kanaKanjiConverter = KanaKanjiConverter.withDefaultDictionary()
    private let learningDataCommitScheduler = DebouncedActionScheduler()
    private static let learningDataCommitDelay: TimeInterval = 2

    @MainActor
    func scheduleLearningDataCommit() {
        learningDataCommitScheduler.schedule(after: Self.learningDataCommitDelay) { [weak self] in
            self?.kanaKanjiConverter.commitUpdateLearningData()
        }
    }

    @MainActor
    func postponeLearningDataCommit() {
        learningDataCommitScheduler.postponeIfScheduled(after: Self.learningDataCommitDelay)
    }

    private var userDictionaryMemoryDirectoryURL: URL {
        AppGroup.memoryDirectoryURL()
    }

    private func exportInitialUserDictionaryIfNeeded() {
        let memoryDirectoryURL = self.userDictionaryMemoryDirectoryURL
        Task.detached(priority: .utility) {
            do {
                if !CompiledUserDictionaryStore.hasExportedDictionary(memoryDirectoryURL: memoryDirectoryURL) {
                    try CompiledUserDictionaryStore.exportCurrentDictionaries(memoryDirectoryURL: memoryDirectoryURL)
                }
                await MainActor.run {
                    self.reloadUserDictionary(memoryDirectoryURL: memoryDirectoryURL)
                }
            } catch {
                print("Failed to export compiled user dictionary: \(error)")
            }
        }
    }

    @discardableResult
    func exportUserDictionaryAndReloadConverter() -> Task<Bool, Never> {
        let memoryDirectoryURL = self.userDictionaryMemoryDirectoryURL
        return Task.detached(priority: .utility) {
            do {
                try CompiledUserDictionaryStore.exportCurrentDictionaries(memoryDirectoryURL: memoryDirectoryURL)
                await MainActor.run {
                    self.reloadUserDictionary(memoryDirectoryURL: memoryDirectoryURL)
                }
                return true
            } catch {
                print("Failed to export compiled user dictionary: \(error)")
                return false
            }
        }
    }

    private func reloadUserDictionary(memoryDirectoryURL: URL) {
        self.kanaKanjiConverter.updateUserDictionaryURL(
            CompiledUserDictionaryStore.directoryURL(memoryDirectoryURL: memoryDirectoryURL),
            forceReload: true
        )
    }

    private static func buildSwiftUIWindow(
        _ view: some View,
        contentRect: NSRect = NSRect(x: 0, y: 0, width: 400, height: 300),
        styleMask: NSWindow.StyleMask = [.titled, .closable, .resizable, .borderless],
        title: String = ""
    ) -> (window: NSWindow, windowController: NSWindowController) {
        // Create a new window
        let window = NSWindow(
            contentRect: contentRect,
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )
        // Set the window title
        window.title = title
        window.contentViewController = NSHostingController(rootView: view)
        // Keep window with in a controller
        let windowController = NSWindowController(window: window)
        // Show the window
        window.level = .modalPanel
        window.makeKeyAndOrderFront(nil)
        return (window, windowController)
    }

    func openConfigWindow() {
        if let configWindow {
            // Show the window
            configWindow.level = .modalPanel
            configWindow.makeKeyAndOrderFront(nil)
        } else {
            // Create a new window
            (self.configWindow, self.configWindowController) = Self.buildSwiftUIWindow(ConfigWindow(), title: "設定")
        }
    }

    func openUserDictionaryEditorWindow() {
        if let userDictionaryEditorWindow {
            // Show the window
            userDictionaryEditorWindow.level = .modalPanel
            userDictionaryEditorWindow.makeKeyAndOrderFront(nil)
        } else {
            (self.userDictionaryEditorWindow, self.userDictionaryEditorWindowController) = Self.buildSwiftUIWindow(UserDictionaryEditorWindow(), title: "設定")
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try LegacyDataMigration.applyStagedLearning(to: AppGroup.memoryDirectoryURL())
        } catch {
            NSLog("Failed to import legacy learning data: %@", error.localizedDescription)
        }
        // Insert code here to initialize your application
        self.server = IMKServer(name: Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String, bundleIdentifier: Bundle.main.bundleIdentifier)
        NSLog("tried connection")

        // Keychainから設定値を非同期で読み込み
        Task {
            await Config.OpenAiApiKey.loadFromKeychain()
        }
        self.exportInitialUserDictionaryIfNeeded()
        // Zenzai のモデル読み込みと Metal の初回初期化を、最初の入力より前に済ませる
        ZenzaiPrewarmer.prewarm()

        // Check if mainMenu exists, or create it
        if NSApp.mainMenu == nil {
            NSApp.mainMenu = NSMenu()
        }

        // Add an Edit menu
        let editMenu = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        NSApp.mainMenu?.addItem(editMenu)
        let editSubmenu = NSMenu(title: "Edit")
        editMenu.submenu = editSubmenu

        // Add standard Edit actions
        editSubmenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editSubmenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editSubmenu.addItem(NSMenuItem.separator())
        editSubmenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editSubmenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editSubmenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editSubmenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
    }

    func applicationWillTerminate(_ notification: Notification) {
        learningDataCommitScheduler.cancel()
        kanaKanjiConverter.commitUpdateLearningData()
    }
}
