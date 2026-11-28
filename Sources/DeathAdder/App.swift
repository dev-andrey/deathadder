import SwiftUI

@main
struct DeathAdderApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("DeathAdder", systemImage: "computermouse") {
            MenuView(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
