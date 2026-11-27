import SwiftUI

@main
struct GuiwuApp: App {
    @StateObject private var store = ItemsStore()

    var body: some Scene {
        Window("物日", id: "main") {
            ContentView(store: store)
                .frame(minWidth: 760, minHeight: 500)
                .environment(\.locale, GuiwuFormatting.locale)
                .preferredColorScheme(.light)
        }
        .defaultSize(width: 940, height: 620)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("添加物品") {
                    NotificationCenter.default.post(name: .addItem, object: nil)
                }
                .keyboardShortcut("n")
            }
        }
    }
}

extension Notification.Name {
    static let addItem = Notification.Name("GuiwuAddItem")
}
