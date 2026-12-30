import SwiftUI

@main
struct AppBlockerApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .dsScreen()
                .task {
                    await model.bootstrap()
                }
        }
    }
}
