import SwiftUI
import HiddenOnesKit
import TinnitusCore

@main
struct TinnitusApp: App {
    @StateObject private var model = TinnitusApp.makeModel()

    var body: some Scene {
        WindowGroup {
            TinnitusRootView(model: model)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }

    /// Store-screenshot hook: CI launches with `--screen=title|play|result|free`.
    /// Fixture runs never load or write the disk save.
    private static func makeModel() -> TinnitusAppModel {
        let arg = CommandLine.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
        let model = TinnitusAppModel(loadFromDisk: arg == nil)
        #if DEBUG
        if let arg { model.loadPreview(named: arg) }
        #endif
        return model
    }
}
