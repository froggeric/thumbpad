import SwiftUI

@main
struct Watch4PadWatchApp: App {
    @StateObject private var connection = WatchConnection()

    var body: some Scene {
        WindowGroup {
            WatchControlView()
                .environmentObject(connection)
        }
    }
}
