import SwiftUI
import Charts

/// 历史页：最近两次轮图对比 + 类别 delta + 平衡度趋势 + 按月分组的评估列表。
struct HistoryView: View {
    private struct BalancePoint: Identifiable {
        let id = UUID()
        let date: Date
        let balance: Double
    }

    @EnvironmentObject private var appState: AppState

    private var categories: [Category] {
        appState.categories
    }

    private var assessments: [Assessment] {
        appState.assessments
    }

    private var activeCategories: [Category] {
        categories.filter { !$0.isArchived }
    }

    private var comparison: (previous: Assessment, current: Assessment)? {
        guard assessments.count >= 2 else { return nil }
        return (assessments[1], assessments[0])
    }

    private var balancePoints: [BalancePoint] {
        assessments.reversed().map { assessment in
            BalancePoint(date: assessment.date, balance: assessment.balanceScore)
        }
    }

    private struct MonthGroup: Identifiable {
        let id: String
        let title: String
        let items: [Assessment]
    }

    private var monthGroups: [MonthGroup] {
        var order: [String] = []
        var buckets: [String: [Assessment]] = [:]
        for assessment in assessments {
            let key = AppDateFormatter.keyMonth.string(from: assessment.date)
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(assessment)
        }
        return order.map { key in
            let items = buckets[key] ?? []
            let title = AppDateFormatter.monthYear.string(from: items.first?.date ?? Date())
            return MonthGroup(id: key, title: title, items: items)
        }
    }

    var body: some View {
        NavigationStack {
            // List 惰性渲染，替代 ScrollView+VStack 全量构建（评估记录多时滚动开销线性增长）
            List {
                if let comparison {
                    Section {
                    comparisonCard(previous: comparison.previous, current: comparison.current)
                        .padding(.horizontal, AppSpacing.screenPadding)
                        .padding(.bottom, AppSpacing.l) // 替代 iOS 17-only listRowSpacing 的行间距模拟
                    }
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if balancePoints.count >= 2 {
                    Section {
                        trendCard
                            .padding(.horizontal, AppSpacing.screenPadding)
                            .padding(.bottom, AppSpacing.l)
                    }
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    ForEach(monthGroups) { group in
                        monthGroupCard(group)
                            .padding(.horizontal, AppSpacing.screenPadding)
                            .padding(.bottom, AppSpacing.l)
                    }
                    if assessments.isEmpty {
                        Text("No assessments yet.")
                            .font(AppFont.callout())
                            .foregroundStyle(Color.helperTextSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(AppSpacing.xl)
                            .helperCardStyle()
                            .padding(.horizontal, AppSpacing.screenPadding)
                    }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.helperBg)
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Comparison

    private func comparisonCard(previous: Assessment, current: Assessment) -> some View {
        VStack(spacing: AppSpacing.m) {
            Text("Latest comparison")
                .font(AppFont.heading())
                .foregroundStyle(Color.helperTextPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: AppSpacing.m) {
                miniWheel(assessment: previous, caption: AppDateFormatter.day.string(from: previous.date))
                Divider()
                    .frame(height: 120)
                miniWheel(assessment: current, caption: AppDateFormatter.day.string(from: current.date))
            }
            .frame(maxWidth: .infinity)

            VStack(spacing: 0) {
                ForEach(Array(activeCategories.enumerated()), id: \.element.id) { index, category in
                    if let previousScore = previous.score(for: category.id),
                       let currentScore = current.score(for: category.id) {
                        DeltaRow(
                            name: category.name,
                            color: Color(hex: category.colorHex),
                            previous: previousScore,
                            current: currentScore
                        )
                        if index < activeCategories.count - 1 {
                            Divider()
                                .background(Color.helperSeparator)
                                .padding(.leading, 44)
                        }
                    }
                }
            }
        }
        .padding(AppSpacing.l)
        .helperCardStyle()
    }

    private func miniWheel(assessment: Assessment, caption: String) -> some View {
        VStack(spacing: AppSpacing.s) {
            WheelChartView(
                sectors: activeCategories.map { category in
                    WheelSector(
                        id: category.id.uuidString,
                        name: category.name,
                        colorHex: category.colorHex,
                        score: assessment.score(for: category.id) ?? 0
                    )
                },
                showGuideRings: false
            )
            .frame(width: 130, height: 130)
            Text(caption)
                .font(AppFont.caption())
                .foregroundStyle(Color.helperTextSecondary)
            Text(String(format: "%.1f", assessment.balanceScore))
                .font(AppFont.numeric(16))
                .foregroundStyle(Color.helperTextPrimary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Trend

    private var trendCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.s) {
            Text("Balance over time")
                .font(AppFont.heading())
                .foregroundStyle(Color.helperTextPrimary)
            Chart(balancePoints) { point in
                LineMark(x: .value("Date", point.date), y: .value("Balance", point.balance))
                    .foregroundStyle(Color.helperPrimary)
                    .interpolationMethod(.catmullRom)
                PointMark(x: .value("Date", point.date), y: .value("Balance", point.balance))
                    .foregroundStyle(Color.helperPrimary)
            }
            .chartYScale(domain: 0...10)
            .frame(height: 160)
        }
        .padding(AppSpacing.l)
        .helperCardStyle()
    }

    // MARK: - Month List

    /// 单个月份分组卡片：月份标题 + 组内评估行（行内已合并 Divider）。
    private func monthGroupCard(_ group: MonthGroup) -> some View {
        VStack(spacing: 0) {
            Text(group.title)
                .font(AppFont.heading(15))
                .foregroundStyle(Color.helperTextSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, AppSpacing.s)

            ForEach(Array(group.items.enumerated()), id: \.element.id) { index, assessment in
                assessmentRow(assessment)
                if index < group.items.count - 1 {
                    Divider()
                        .background(Color.helperSeparator)
                        .padding(.leading, 44)
                }
            }
        }
        .padding(AppSpacing.m)
        .helperCardStyle()
    }

    private func assessmentRow(_ assessment: Assessment) -> some View {
        HStack(spacing: AppSpacing.s) {
            Circle()
                .fill(Color.helperPrimary.opacity(0.7))
                .frame(width: 12, height: 12)
            Text(AppDateFormatter.day.string(from: assessment.date))
                .font(AppFont.body())
                .foregroundStyle(Color.helperTextPrimary)
            Spacer()
            Text(String(format: "%.1f", assessment.balanceScore))
                .font(AppFont.callout())
                .foregroundStyle(Color.helperTextSecondary)
                .monospacedDigit()
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// 单行 delta：名称 + 分数迁移 + 升降徽章（绿升红降）。
private struct DeltaRow: View {
    let name: String
    let color: Color
    let previous: Double
    let current: Double

    private var delta: Double { current - previous }

    var body: some View {
        HStack(spacing: AppSpacing.s) {
            Circle()
                .fill(color)
                .frame(width: 12, height: 12)
            Text(name)
                .font(AppFont.body())
                .foregroundStyle(Color.helperTextPrimary)
                .lineLimit(1)
            Spacer(minLength: AppSpacing.s)
            Text("\(format(previous)) → \(format(current))")
                .font(AppFont.callout())
                .foregroundStyle(Color.helperTextSecondary)
                .monospacedDigit()
            Text(deltaBadgeText)
                .font(AppFont.micro())
                .foregroundStyle(delta >= 0 ? Color.helperSuccess : Color.helperDanger)
                .padding(.horizontal, AppSpacing.s)
                .padding(.vertical, 2)
                .background(
                    (delta >= 0 ? Color.helperSuccess : Color.helperDanger).opacity(0.12)
                )
                .clipShape(Capsule())
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var deltaBadgeText: String {
        let rounded = Int(delta.rounded())
        return rounded >= 0 ? "+\(rounded)" : "\(rounded)"
    }

    private func format(_ value: Double) -> String {
        value == value.rounded() ? "\(Int(value))" : String(format: "%.1f", value)
    }
}
