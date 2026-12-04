import SwiftUI

/// 根视图：5 个 Tab + Onboarding 全屏覆盖 + 评估向导覆盖 + 回到前台刷新 Widget。
struct RootView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("helper.hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var selectedTab = 0
    @State private var showWizard = false

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(selectedTab: $selectedTab)
                .tabItem { Label("Wheel", systemImage: "circle.hexagonspace.fill") }
                .tag(0)

            ActionsView()
                .tabItem { Label("Actions", systemImage: "checklist") }
                .tag(1)

            JournalView()
                .tabItem { Label("Journal", systemImage: "book.closed.fill") }
                .tag(2)

            HistoryView()
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
                .tag(3)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(4)
        }
        .tint(.helperPrimary)
        .fullScreenCover(
            isPresented: Binding(
                get: { !hasSeenOnboarding },
                set: { newValue in
                    if newValue == false { hasSeenOnboarding = true }
                }
            )
        ) {
            OnboardingView(onDone: {
                // 只翻转 onboarding 状态；评估向导由下方 onChange 延后一拍再 present，
                // 避免两个 fullScreenCover 并发 present 的竞态。
                hasSeenOnboarding = true
            })
        }
        .fullScreenCover(isPresented: $showWizard) {
            AssessmentWizardView()
        }
        .onChange(of: hasSeenOnboarding) { _, newValue in
            guard newValue else { return }
            Task { @MainActor in
                // 等待 onboarding cover 完成 dismiss 后再触发评估向导
                try? await Task.sleep(nanoseconds: 100_000_000)
                showWizard = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                appState.refreshWidgetSnapshot()
            }
        }
    }
}
