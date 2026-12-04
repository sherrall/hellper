import SwiftUI
import SwiftData

/// 首页：大标题 + 大轮图 + 注意力区域卡片（最低分类别）+ 12 行图例 + Reassess 按钮。
struct HomeView: View {
    @Binding var selectedTab: Int
    @Environment(AppState.self) private var appState
    @Query(sort: \Category.sortIndex) private var categories: [Category]
    @Query(sort: \Assessment.date, order: .reverse) private var assessments: [Assessment]
    @State private var showWizard = false

    private var activeCategories: [Category] {
        categories.filter { !$0.isArchived }
    }

    private var latest: Assessment? {
        assessments.first
    }

    private var sectors: [WheelSector] {
        activeCategories.map { category in
            WheelSector(
                id: category.id.uuidString,
                name: category.name,
                colorHex: category.colorHex,
                score: latest?.score(for: category.id) ?? 0
            )
        }
    }

    private var attentionSector: WheelSector? {
        let scored = sectors.filter { $0.score > 0 }
        return scored.min { $0.score < $1.score }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppSpacing.l) {
                    header
                    wheelCard
                    attentionCard
                    legendCard
                }
                .padding(.horizontal, AppSpacing.screenPadding)
                .padding(.vertical, AppSpacing.m)
            }
            .background(Color.helperBg)
            .safeAreaInset(edge: .bottom) {
                reassessButton
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { headerTitle } }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        selectedTab = 3
                    } label: {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(AppFont.heading())
                            .foregroundStyle(Color.helperPrimary)
                    }
                    .accessibilityLabel("History")
                }
            }
            .fullScreenCover(isPresented: $showWizard) {
                AssessmentWizardView()
            }
            .onAppear {
                appState.refreshWidgetSnapshot()
            }
        }
    }

    // MARK: - Subviews

    private var headerTitle: some View {
        Text("Your Wheel of Life")
            .font(AppFont.title())
            .foregroundStyle(Color.helperTextPrimary)
    }

    private var header: some View {
        EmptyView()
    }

    private var wheelCard: some View {
        VStack(spacing: AppSpacing.m) {
            if let latest {
                WheelChartView(sectors: sectors)
                    .frame(height: 300)
                Text(String(format: "Balance %.1f / 10", latest.balanceScore))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
                    .monospacedDigit()
            } else {
                WheelChartView(sectors: sectors)
                    .frame(height: 300)
                Text("No assessment yet — tap Reassess to begin.")
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.l)
        .helperCardStyle()
    }

    @ViewBuilder
    private var attentionCard: some View {
        if let sector = attentionSector {
            VStack(alignment: .leading, spacing: AppSpacing.s) {
                HStack(spacing: AppSpacing.s) {
                    Circle()
                        .fill(Color(hex: sector.colorHex))
                        .frame(width: 12, height: 12)
                    Text("Focus area")
                        .font(AppFont.micro())
                        .foregroundStyle(Color.helperTextTertiary)
                }
                Text(sector.name)
                    .font(AppFont.heading())
                    .foregroundStyle(Color.helperTextPrimary)
                Text("Your lowest score right now: \(formatScore(sector.score))/10")
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)

                Button {
                    selectedTab = 1
                } label: {
                    Label("Go to action steps", systemImage: "arrow.right")
                        .font(AppFont.heading(15))
                        .foregroundStyle(Color.helperPrimary)
                }
                .padding(.top, AppSpacing.xs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.l)
            .helperCardStyle()
        } else {
            VStack(alignment: .leading, spacing: AppSpacing.s) {
                Text("Ready for a check-in?")
                    .font(AppFont.heading())
                    .foregroundStyle(Color.helperTextPrimary)
                Text("Rate all twelve areas once to reveal your wheel and your focus area.")
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.l)
            .helperCardStyle()
        }
    }

    private var legendCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(activeCategories.enumerated()), id: \.element.id) { index, category in
                LegendRow(
                    category: category.asMoodCategory,
                    detail: "\(formatScore(latest?.score(for: category.id) ?? 0))/10"
                )
                if index < activeCategories.count - 1 {
                    Divider()
                        .background(Color.helperSeparator)
                        .padding(.leading, 44)
                }
            }
        }
        .padding(AppSpacing.m)
        .helperCardStyle()
    }

    private var reassessButton: some View {
        Button {
            showWizard = true
        } label: {
            Label("Reassess", systemImage: "arrow.counterclockwise")
                .font(AppFont.heading())
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Color.helperPrimary)
                .clipShape(Capsule())
                .shadow(color: AppShadow.floatingColor, radius: AppShadow.floatingRadius,
                        x: 0, y: AppShadow.floatingY)
        }
        .padding(.horizontal, AppSpacing.screenPadding)
        .padding(.bottom, AppSpacing.s)
        .accessibilityLabel("Reassess your wheel")
    }

    private func formatScore(_ score: Double) -> String {
        score == score.rounded() ? "\(Int(score))" : String(format: "%.1f", score)
    }
}
