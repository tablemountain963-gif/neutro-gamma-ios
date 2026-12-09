import SwiftUI

@main
struct NeutroGammaApp: App {
    @State private var store = TerminalStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(Theme.sky)
        }
    }
}
