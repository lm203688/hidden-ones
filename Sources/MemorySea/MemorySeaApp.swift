import SwiftUI
import HiddenOnesKit
import MemorySeaCore

@main
struct MemorySeaApp: App {
    @StateObject private var model = MemorySeaApp.makeModel()

    var body: some Scene {
        WindowGroup {
            MemorySeaRootView(model: model)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }

    /// Store-screenshot hook: CI launches with
    /// `--screen=title|board|merge|order|archive|late`.
    private static func makeModel() -> MemorySeaAppModel {
        let arg = CommandLine.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
        let model = MemorySeaAppModel(loadFromDisk: arg == nil)
        #if DEBUG
        if let arg { model.loadPreview(named: arg) }
        #endif
        return model
    }
}