import SwiftUI

/// v2.1.0 底部 3 栏 TabView：新增（启动默认）/ 最近 / 统计。
/// 单一 NavigationStack 包住 TabView，categoryDetail/settings/about 的 push
/// 由根级 navigationDestination 统一处理（HistoryView 自带 HistoryDestination，无需 Root 处理）。
struct RootView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("helper.hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var path = NavigationPath()   // 保留：categoryDetail 推入仍走根栈注册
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
            // P1 修复：iOS 16.0–16.3 中 tab 内容内的 .toolbar(.hidden) 失效且可能污染其它 tab，
            // 改在 TabView 层按选中态统一控制（「新增」隐藏导航栏，其余显示 large title）。
            .toolbar(selectedTab == 0 ? .hidden : .visible, for: .navigationBar)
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
                    // v2.3.0：历史详情由只读页改为可编辑「你的生活之轮」（任务/反思可改 + 更新按钮）
                    WheelPreviewView(mode: .edit(assessment))
                } else {
                    // P2 修复：删除记录后返回栈中详情页不再渲染空壳
                    Text(l10n.t("No assessments yet."))
                        .font(AppFont.callout())
                        .foregroundStyle(Color.helperTextSecondary)
                }
            }
        }
        .tint(.helperPrimary)
        .onAppear {
            // P6 防御：App.init 里 bootstrap 已刷过一次，这里兜底冷启动时 WidgetCenter 尚未就绪的场景
            appState.refreshWidgetSnapshot()
        }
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
