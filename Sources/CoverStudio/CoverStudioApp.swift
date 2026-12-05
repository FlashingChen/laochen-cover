import AppKit
import SwiftUI

@main
struct CoverStudioApp: App {
    @State private var viewModel = StudioViewModel()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.async {
            if let window = NSApplication.shared.windows.first {
                window.backgroundColor = TheaterTheme.bgNSColor
                window.isMovableByWindowBackground = false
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
