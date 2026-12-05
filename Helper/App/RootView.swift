import SwiftUI

/// v2 手册导航：无 TabBar，单一 NavigationStack 推入流。
/// 根 = HomeView（轮图总览页），推入页：Categories / CategoryDetail / Assessment / History / Settings / About。
struct RootView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("helper.hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            HomeView()
                .navigationDestination(for: HomeDestination.self) { destination in
                    switch destination {
                    case .categories:
                        CategoriesView()
                    case .categoryDetail(let id):
                        CategoryDetailView(categoryID: id)
                    case .assessment:
                        AssessmentView()
                    case .history:
                        HistoryView()
                    case .settings:
                        SettingsView()
                    case .about:
                        AboutView()
                    }
                }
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
                hasSeenOnboarding = true
                // Onboarding 完成后直接推入打分页（等 cover 完成动画再推，避免并发 present 竞态）
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 100_000_000)
                    path.append(HomeDestination.assessment)
                }
            })
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                appState.refreshWidgetSnapshot()
            }
        }
    }
}

/// HomeView 可推入的目标页（value-based 路由）。
enum HomeDestination: Hashable {
    case categories
    case categoryDetail(UUID)
    case assessment
    case history
    case settings
    case about
}
