import SwiftUI

// MARK: - PortPeek

/// Menu-bar utility: what's listening, what's busy, what's running.
@main
struct PortPeekApp: App {
    @StateObject private var viewModel = PeekViewModel()

    var body: some Scene {
        MenuBarExtra("PortPeek", systemImage: "point.3.connected.trianglepath.dotted") {
            PeekView(viewModel: viewModel)
        }
        .menuBarExtraStyle(.window)
    }
}
