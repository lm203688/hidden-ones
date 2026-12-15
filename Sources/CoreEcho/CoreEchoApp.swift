import SwiftUI
import HiddenOnesKit
import CoreEchoCore

@main
struct CoreEchoApp: App {
    @StateObject private var model = CoreEchoModel()

    var body: some Scene {
        WindowGroup {
            CoreEchoView(model: model)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }
}