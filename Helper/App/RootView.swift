import SwiftUI

/// v2.1.0 底部 3 栏 TabView：新增（启动默认）/ 最近 / 统计。
/// 单一 NavigationStack 包住 TabView，categoryDetail/settings/about 的 push
/// 由根级 navigationDestination 统一处理（HistoryView 自带 HistoryDestination，无需 Root 处理）。
struct RootView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("helper.hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var path = NavigationPath()
    @State private var selectedTab = 0

    var body: some View {
        NavigationStack(path: $path) {
            TabView(selection: $selectedTab) {
                AssessmentView()
                    .tabItem {
                        Label(l10n.t("New"), systemImage: "plus.circle.fill")
                    }
                    .tag(0)

                HistoryView()
                    .tabItem {
                        Label(l10n.t("Recent"), systemImage: "clock.arrow.circlepath")
                    }
                    .tag(1)

                StatsView()
                    .tabItem {
                        Label(l10n.t("Stats"), systemImage: "chart.pie.fill")
                    }
                    .tag(2)
            }
            .navigationDestination(for: HomeDestination.self) { destination in
                switch destination {
                case .categoryDetail(let id):
                    CategoryDetailView(categoryID: id)
                case .settings:
                    SettingsView()
                case .about:
                    AboutView()
                }
            }
            .navigationDestination(for: HistoryDestination.self) { destination in
                if case .detail(let id) = destination,
                   let assessment = appState.assessments.first(where: { $0.id == id }) {
                    AssessmentDetailView(assessment: assessment)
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
                // v2.1.0：默认 tab 即「新增」打分页，无需再推入
                selectedTab = 0
            })
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                appState.refreshWidgetSnapshot()
            }
        }
    }
}

/// v2.1.0：删除 .categories / .assessment / .history 三个 case（原入口已被 TabView 取代）。
enum HomeDestination: Hashable {
    case categoryDetail(UUID)
    case settings
    case about
}
