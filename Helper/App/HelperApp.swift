import SwiftUI
import SwiftData

@main
struct HelperApp: App {
    private let container = AppState.makeContainer()
    @State private var appState = AppState.shared

    init() {
        // 主线程完成容器注入 + 种子数据 + Widget 快照初始化
        AppState.shared.bootstrap(container: container)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
        }
        .modelContainer(container)
    }
}
