import SwiftUI
import Charts

/// 历史页（v2 手册页面 D）：四统计数字横排 + 平衡度折线图 + 历史轮次列表（缩略轮图 + 日期，点开详情，左滑删除）。
struct HistoryView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n

    private struct BalancePoint: Identifiable {
        let id = UUID()
        let date: Date
        let balance: Double
    }

    private var assessments: [Assessment] {
        appState.assessments
    }

    /// 折线数据：按时间正序。
    private var balancePoints: [BalancePoint] {
        assessments.reversed().map { assessment in
            BalancePoint(date: assessment.date, balance: assessment.balanceScore)
        }
    }

    /// 四统计：Last record / Maximum / Minimum / Average。
    private var statistics: (last: Double, max: Double, min: Double, average: Double)? {
        guard let first = assessments.first else { return nil }
        let values = assessments.map(\.balanceScore)
        return (
            last: first.balanceScore,
            max: values.max() ?? 0,
            min: values.min() ?? 0,
            average: values.reduce(0, +) / Double(values.count)
        )
    }

    var body: some View {
        Group {
            if assessments.isEmpty {
                emptyState
            } else {
                contentList
            }
        }
        .background(Color.helperBg)
        .navigationTitle(l10n.t("Recent"))
        .navigationBarTitleDisplayMode(.large)
    }

    // MARK: - Content

    private var contentList: some View {
        List {
            Section {
                if let statistics {
                    statisticsRow(statistics)
                        .padding(.horizontal, AppSpacing.screenPadding)
                        .padding(.bottom, AppSpacing.l)
                }
                trendCard
                    .padding(.horizontal, AppSpacing.screenPadding)
                    .padding(.bottom, AppSpacing.l)
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            Section {
                ForEach(assessments) { assessment in
                    NavigationLink(value: HistoryDestination.detail(assessment.id)) {
                        assessmentRow(assessment)
                    }
                    .listRowSeparator(.hidden)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            appState.deleteAssessment(assessment)
                        } label: {
                            Label(l10n.t("Delete"), systemImage: "trash")
                        }
                    }
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(
                top: AppSpacing.xs,
                leading: AppSpacing.screenPadding,
                bottom: AppSpacing.xs,
                trailing: AppSpacing.screenPadding
            ))

            // v2.2.0 手册页面 D：小步任务列表区块（复用页面 E 组件：空心圆 + 任务名 + #类别，可勾选）
            Section {
                stepsCard
                    .listRowSeparator(.hidden)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    // MARK: - Steps Card（页面 D 区块：行动步骤）

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.m) {
            Text(l10n.t("What small step can you take today?"))
                .font(AppFont.heading(16))
                .foregroundStyle(Color.helperTextPrimary)
                .padding(.horizontal, AppSpacing.screenPadding)

            VStack(spacing: 0) {
                if appState.actionSteps.isEmpty {
                    Text(l10n.t("No tasks yet — add one to get started."))
                        .font(AppFont.callout())
                        .foregroundStyle(Color.helperTextSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(AppSpacing.l)
                } else {
                    ForEach(Array(appState.actionSteps.enumerated()), id: \.element.id) { index, step in
                        stepRow(step)
                        if index < appState.actionSteps.count - 1 {
                            Divider()
                                .background(Color.helperSeparator)
                                .padding(.horizontal, AppSpacing.screenPadding)
                        }
                    }
                }
            }
            .padding(.horizontal, AppSpacing.screenPadding)
            .background(Color.helperCard)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.l, style: .continuous))
            .shadow(color: AppShadow.cardColor, radius: AppShadow.cardRadius, x: 0, y: AppShadow.cardY)
        }
    }

    private func stepRow(_ step: ActionStep) -> some View {
        let category = appState.categories.first { $0.id.uuidString == step.categoryID }
        let color = Color(hex: category?.colorHex ?? "8A92A0")
        return HStack(spacing: AppSpacing.m) {
            Button {
                var updated = step
                updated.isDone.toggle()
                appState.updateStep(updated)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                if step.isDone {
                    ZStack {
                        Circle().fill(color).frame(width: 14, height: 14)
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                    }
                } else {
                    Circle().strokeBorder(color, lineWidth: 1.5).frame(width: 14, height: 14)
                }
            }
            .buttonStyle(.plain)
            .frame(width: 30, height: 30)
            .accessibilityLabel(step.isDone ? l10n.t("Mark as not done") : l10n.t("Mark as done"))

            VStack(alignment: .leading, spacing: 2) {
                Text(step.title)
                    .font(AppFont.body(15))
                    .foregroundStyle(step.isDone ? Color.helperTextTertiary : Color.helperTextPrimary)
                    .strikethrough(step.isDone)
                Text("# \(category?.displayName ?? l10n.t("Other"))")
                    .font(AppFont.caption(12))
                    .foregroundStyle(Color.helperTextSecondary)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Statistics

    private func statisticsRow(_ stats: (last: Double, max: Double, min: Double, average: Double)) -> some View {
        HStack(alignment: .top, spacing: AppSpacing.m) {
            statCell(label: l10n.t("Last record"), value: stats.last)
            statCell(label: l10n.t("Maximum"), value: stats.max)
            statCell(label: l10n.t("Minimum"), value: stats.min)
            statCell(label: l10n.t("Average"), value: stats.average)
        }
        .frame(maxWidth: .infinity)
    }

    private func statCell(label: String, value: Double) -> some View {
        VStack(spacing: AppSpacing.xs) {
            Text(String(format: "%.1f", value))
                .font(AppFont.numeric(24))
                .foregroundStyle(Color.helperTextPrimary)
                .monospacedDigit()
            Text(label)
                .font(AppFont.micro(11))
                .foregroundStyle(Color.helperTextSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Trend（折线图：珊瑚粉 2pt + 实心点 6pt，Y 轴 1-10，X 轴月份）

    private var trendCard: some View {
        Chart(balancePoints) { point in
            LineMark(x: .value("Date", point.date), y: .value("Balance", point.balance))
                .foregroundStyle(Color.helperPrimary)
                .lineStyle(StrokeStyle(lineWidth: 2))
            PointMark(x: .value("Date", point.date), y: .value("Balance", point.balance))
                .foregroundStyle(Color.helperPrimary)
                .symbolSize(36)   // 实心点 6pt
        }
        .chartYScale(domain: 1...10)
        .chartXAxis {
            AxisMarks(values: .stride(by: .month)) { _ in
                AxisValueLabel(format: .dateTime.month(.abbreviated))
                    .font(AppFont.micro(10))
                    .foregroundStyle(Color.helperTextSecondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                    .foregroundStyle(Color.helperSeparator)
                AxisValueLabel()
                    .font(AppFont.micro(10))
                    .foregroundStyle(Color.helperTextSecondary)
            }
        }
        .frame(height: 200)
        .padding(AppSpacing.m)
        .helperCardStyle()
    }

    // MARK: - Rows

    /// 历史轮次行：轮图缩略（小号 WheelChartView 复用）+ 日期。
    private func assessmentRow(_ assessment: Assessment) -> some View {
        HStack(spacing: AppSpacing.m) {
            WheelChartView(
                sectors: appState.categories.map { category in
                    WheelSector(
                        id: category.id.uuidString,
                        name: category.displayName,
                        colorHex: category.colorHex,
                        score: assessment.score(for: category.id) ?? 0
                    )
                },
                showGrid: false,
                isInteractive: false
            )
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(AppDateFormatter.day.string(from: assessment.date))
                    .font(AppFont.body())
                    .foregroundStyle(Color.helperTextPrimary)
                Text(l10n.tf("Balance: %.1f / 10", assessment.balanceScore))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, AppSpacing.s)
        .padding(.horizontal, AppSpacing.m)
        .helperCardStyle()
        .accessibilityElement(children: .combine)
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(spacing: AppSpacing.m) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 44))
                .foregroundStyle(Color.helperTextTertiary)
            Text(l10n.t("No assessments yet."))
                .font(AppFont.heading())
                .foregroundStyle(Color.helperTextPrimary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// HistoryView 内部路由（评估详情页）。
/// v2.1.0：改为 internal 并由 RootView 统一注册 destination（iOS 16.0–16.3 中
/// navigationDestination 注册在 TabView tab 内容内不可靠）。
enum HistoryDestination: Hashable {
    case detail(UUID)
}

/// 单次评估详情：全尺寸轮图 + 类别分数列表 + 反思备注。
struct AssessmentDetailView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    let assessment: Assessment

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.l) {
                WheelChartView(
                    sectors: appState.categories.map { category in
                        WheelSector(
                            id: category.id.uuidString,
                            name: category.displayName,
                            colorHex: category.colorHex,
                            score: assessment.score(for: category.id) ?? 0
                        )
                    }
                )
                .frame(height: 300)

                Text(AppDateFormatter.full.string(from: assessment.date))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)

                VStack(spacing: 0) {
                    ForEach(Array(appState.categories.enumerated()), id: \.element.id) { index, category in
                        LegendRow(
                            name: category.displayName,
                            colorHex: category.colorHex,
                            detail: formatScore(assessment.score(for: category.id) ?? 0)
                        )
                        if index < appState.categories.count - 1 {
                            Divider()
                                .background(Color.helperSeparator)
                                .padding(.leading, 38)
                        }
                    }
                }
                .padding(AppSpacing.m)
                .helperCardStyle()

                if !assessment.note.isEmpty {
                    VStack(alignment: .leading, spacing: AppSpacing.s) {
                        Text(l10n.t("Any thoughts or reflections?"))
                            .font(AppFont.heading(15))
                            .foregroundStyle(Color.helperTextPrimary)
                        Text(assessment.note)
                            .font(AppFont.body(14))
                            .foregroundStyle(Color.helperTextPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(AppSpacing.l)
                    .helperCardStyle()
                }

                // v2.1.1：保存评估时冻结的任务快照（只读展示）
                if !assessment.steps.isEmpty {
                    stepsSnapshotCard
                }
            }
            .padding(.horizontal, AppSpacing.screenPadding)
            .padding(.vertical, AppSpacing.m)
        }
        .background(Color.helperBg)
        .navigationTitle(l10n.t("Assessment"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// v2.1.1：任务快照卡（只读，无勾选交互、无左滑删除）。
    private var stepsSnapshotCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.m) {
            Text(l10n.t("What small step can you take today?"))
                .font(AppFont.heading(16))
                .foregroundStyle(Color.helperTextPrimary)

            ForEach(Array(assessment.steps.enumerated()), id: \.offset) { index, step in
                HStack(spacing: AppSpacing.m) {
                    snapshotCheckCircle(for: step)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title)
                            .font(AppFont.body(15))
                            .foregroundStyle(step.isDone ? Color.helperTextTertiary : Color.helperTextPrimary)
                            .strikethrough(step.isDone)
                        Text("# \(categoryName(for: step.categoryID))")
                            .font(AppFont.caption(12))
                            .foregroundStyle(Color.helperTextSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(AppSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .helperCardStyle()
    }

    /// 只读勾选圆圈：isDone = 类别色实心 + 白勾；未完成 = 类别色描边空心。
    private func snapshotCheckCircle(for step: StepSnapshot) -> some View {
        let color = Color(hex: categoryColorHex(for: step.categoryID))
        return Group {
            if step.isDone {
                ZStack {
                    Circle().fill(color).frame(width: 14, height: 14)
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.white)
                }
            } else {
                Circle().strokeBorder(color, lineWidth: 1.5).frame(width: 14, height: 14)
            }
        }
    }

    private func categoryName(for categoryID: String) -> String {
        appState.categories.first { $0.id.uuidString == categoryID }?.displayName ?? l10n.t("Other")
    }

    private func categoryColorHex(for categoryID: String) -> String {
        appState.categories.first { $0.id.uuidString == categoryID }?.colorHex ?? "8A92A0"
    }

    private func formatScore(_ score: Double) -> String {
        score == score.rounded() ? "\(Int(score))" : String(format: "%.1f", score)
    }
}
