import SwiftUI

@main
struct HaloJarvisWatchApp: App {
    @StateObject private var model = JarvisWatchModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .onAppear { model.activate() }
        }
    }
}
