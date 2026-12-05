import SwiftUI

@main
struct HelperApp: App {
    @StateObject private var appState = AppState.shared
    @StateObject private var l10n = L10n.shared

    init() {
        // 主线程完成数据加载 + 种子数据 + 颜色迁移 + Widget 快照初始化
        AppState.shared.bootstrap()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environmentObject(l10n)
        }
    }
}
