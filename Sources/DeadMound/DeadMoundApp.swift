import SwiftUI
import HiddenOnesKit
import DeadMoundCore

@main
struct DeadMoundApp: App {
    @StateObject private var model = DeadMoundApp.makeModel()

    var body: some Scene {
        WindowGroup {
            MoundRootView(model: model)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }

    /// Store-screenshot hook: CI launches with `--screen=field|surge|late|levelup|talents`.
    /// Fixture runs never load or write the disk save.
    private static func makeModel() -> DeadMoundModel {
        let arg = CommandLine.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
        let model = DeadMoundModel(loadFromDisk: arg == nil)
        #if DEBUG
        if let arg { model.loadPreview(named: arg) }
        #endif
        return model
    }
}
