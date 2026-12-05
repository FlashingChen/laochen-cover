import AppKit
import SwiftUI

@main
struct CoverStudioApp: App {
    @State private var viewModel = StudioViewModel()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.async {
            NSApplication.shared.activate(ignoringOtherApps: true)
            if let window = NSApplication.shared.windows.first {
                window.backgroundColor = NSColor(red: 0.043, green: 0.055, blue: 0.075, alpha: 1.0)
                window.isMovableByWindowBackground = true
            }
        }
    }

    var body: some Scene {
        WindowGroup("CoverStudio") {
            MainWindowView(viewModel: viewModel)
                .preferredColorScheme(.dark)
                .frame(minWidth: 1180, minHeight: 760)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1380, height: 880)
    }
}
