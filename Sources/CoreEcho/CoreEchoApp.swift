import SwiftUI
import HiddenOnesKit
import CoreEchoCore

@main
struct CoreEchoApp: App {
    @StateObject private var model = CoreEchoApp.makeModel()

    var body: some Scene {
        WindowGroup {
            CoreEchoView(model: model)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }

    /// Store-screenshot hook: CI launches with `--screen=live|deep|core` so the
    /// capture shows a rig partway down, a rig near the core, or the completion
    /// card, instead of an empty shaft. Fixtures never load or write the disk
    /// save, so a capture run cannot damage a player's progress.
    private static func makeModel() -> CoreEchoModel {
        let screen = CommandLine.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
        switch screen {
        case "live":
            return model(depth: 1_180, resonance: 342, bit: 3, rig: 2, echo: 1, nodes: 10, heat: 0.34, drilling: true)
        case "deep":
            return model(depth: 4_980, resonance: 18_640, bit: 8, rig: 7, echo: 4, nodes: 43, heat: 0.52, drilling: true)
        case "core":
            return model(depth: CoreEchoConfig.totalDepth, resonance: 64_200, bit: 11, rig: 9, echo: 6, nodes: 60, heat: 0, drilling: false)
        default:
            return CoreEchoModel()
        }
    }

    private static func model(depth: Double,
                              resonance: Double,
                              bit: Int,
                              rig: Int,
                              echo: Int,
                              nodes: Int,
                              heat: Double,
                              drilling: Bool) -> CoreEchoModel {
        var state = CoreEchoState()
        state.depth = depth
        state.resonance = resonance
        state.bitLevel = bit
        state.rigLevel = rig
        state.echoLevel = echo
        state.claimedNodes = nodes
        state.heat = heat
        state.runs = 3
        let model = CoreEchoModel(state: state)
        if drilling { model.setDrilling(true) }
        return model
    }
}