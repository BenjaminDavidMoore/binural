import SwiftUI

@main
struct BinauralApp: App {
    @State private var engine = BinauralEngine()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(engine)
                .preferredColorScheme(.dark)
        }
    }
}
