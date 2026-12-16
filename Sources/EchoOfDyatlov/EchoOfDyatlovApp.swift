import SwiftUI
import HiddenOnesKit
import DyatlovCore

@main
struct EchoOfDyatlovApp: App {
    @StateObject private var model = EchoOfDyatlovApp.makeModel()

    var body: some Scene {
        WindowGroup {
            DyatlovRootView(model: model)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }

    /// Store-screenshot hook: CI launches with
    /// `--screen=title|file|deduce|hint|solved|late`.
    private static func makeModel() -> DyatlovAppModel {
        let arg = CommandLine.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
        let model = DyatlovAppModel(loadFromDisk: arg == nil)
        #if DEBUG
        if let arg { model.loadPreview(named: arg) }
        #endif
        return model
    }
}