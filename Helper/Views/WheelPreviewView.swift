import SwiftUI
import Charts

/// 「你的生活之轮」页面（v2.3.0 双模式）：
/// - .create：Tab1「创建生活之轮」按钮 fullScreenCover 弹出，底部「保存」按钮；
///   任务区编辑全局任务列表，保存写入新评估 + 快照。
/// - .edit：最近页点历史轮次推入，同布局但数据来自该评估快照（任务/反思可改，v2.3.0 起不再是只读详情页），
///   底部「更新」按钮回写该评估。
/// 导航栏：左上关闭 + 居中标题 + 右上打印机（PDF 导出）。
/// 图例行点击（v2.3.0）：弹出该类别统计趋势 sheet（折线图 + 四统计）。
struct WheelPreviewView: View {
    enum Mode {
        /// 新建：draftValues = 打分页滑条值拷贝；onSaved = 保存成功回调（打分页重置）
        case create(draftValues: [UUID: Double], onSaved: () -> Void)
        /// 编辑历史评估（只改 note 与任务快照；分数展示不编辑）
        case edit(Assessment)
    }

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.dismiss) private var dismiss

    let mode: Mode

    // create 模式状态
    private var draftValues: [UUID: Double] {
        if case .create(let draftValues, _) = mode { return draftValues }
        return [:]
    }
    private var onSaved: () -> Void {
        if case .create(_, let onSaved) = mode { return onSaved }
        return {}
    }

    // edit 模式状态（页面内编辑副本，点「更新」一次性回写）
    @State private var editSteps: [ActionStep] = []
    @State private var initialized = false

    @State private var reflectionText = ""
    @State private var showShareSheet = false
    @State private var pdfURL: URL?
    @State private var isExportingPDF = false
    @State private var pdfError: String?
    /// 趋势 sheet 目标（UUID 需要 Identifiable 包装才能用 .sheet(item:)）
    private struct TrendTarget: Identifiable {
        let id: UUID
    }

    @State private var trendCategoryID: TrendTarget?

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    /// 当前展示分数（edit 用该评估快照；create 用打分页草稿）。
    private func displayedScore(for category: Category) -> Double {
        if case .edit(let assessment) = mode {
            return assessment.score(for: category.id) ?? 0
        }
        return draftValues[category.id] ?? 1
    }

    private var sectors: [WheelSector] {
        appState.categories.map { category in
            WheelSector(
                id: category.id.uuidString,
                name: category.displayName,
                colorHex: category.colorHex,
                score: displayedScore(for: category)
            )
        }
    }

    var body: some View {
        // v2.3.1 修复闪退：编辑模式由外层 NavigationStack 推入，不得再内嵌 NavigationStack
        //（iOS 16 推入含内嵌导航栈的 destination 会崩溃）；仅创建模式（fullScreenCover）内嵌栈。
        if isEditing {
            decoratedContent
        } else {
            NavigationStack {
                decoratedContent
            }
        }
    }

    /// 页面主体 + 导航栏 + sheet/alert + onAppear（两种模式共用）。
    private var decoratedContent: some View {
        pageContent
            .toolbar {
                // 编辑模式下 leading 留空 → 显示系统返回键；创建模式显示自定义关闭键
                ToolbarItem(placement: .navigationBarLeading) {
                    if !isEditing {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(AppFont.heading(17))
                                .foregroundStyle(Color.helperTextPrimary)
                        }
                        .accessibilityLabel(l10n.t("Close"))
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text(l10n.t("Your wheel of life"))
                        .font(AppFont.heading())
                        .foregroundStyle(Color.helperTextPrimary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await exportPDF() }
                    } label: {
                        if isExportingPDF {
                            ProgressView()
                        } else {
                            Image(systemName: "printer")
                                .font(AppFont.heading(17))
                                .foregroundStyle(Color.helperPrimary)
                        }
                    }
                    .disabled(isExportingPDF)
                    .accessibilityLabel(l10n.t("Export PDF report"))
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let pdfURL {
                    ShareLinkView(pdfURL: pdfURL)
                }
            }
            .sheet(item: $trendCategoryID) { target in
                CategoryTrendSheet(categoryID: target.id)
            }
            .alert(
                l10n.t("Error"),
                isPresented: Binding(
                    get: { pdfError != nil },
                    set: { if !$0 { pdfError = nil } }
                )
            ) {
                Button(l10n.t("OK"), role: .cancel) {}
            } message: {
                Text(pdfError ?? "")
            }
            .onAppear(perform: loadIfNeeded)
    }

    private var pageContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.l) {
                WheelChartView(sectors: sectors)
                    .frame(height: 260)
                    .frame(maxWidth: .infinity)
                    .padding(AppSpacing.l)
                    .helperCardStyle()

                legendCard
                stepsSection
                reflectionSection

                primaryButton
                    .padding(.top, AppSpacing.m)
                    .padding(.bottom, AppSpacing.xl)
            }
            .padding(.horizontal, AppSpacing.screenPadding)
        }
        .background(Color.helperBg)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// edit 模式：进入时从评估快照加载编辑副本（一次）。
    private func loadIfNeeded() {
        guard !initialized else { return }
        initialized = true
        if case .edit(let assessment) = mode {
            editSteps = assessment.steps
            reflectionText = assessment.note
        }
    }

    // MARK: - 图例列表（点击类别 → 趋势 sheet）

    private var legendCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(appState.categories.enumerated()), id: \.element.id) { index, category in
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    trendCategoryID = TrendTarget(id: category.id)
                } label: {
                    LegendRow(
                        name: category.displayName,
                        colorHex: category.colorHex,
                        detail: formatScore(displayedScore(for: category))
                    )
                }
                .buttonStyle(.plain)
                if index < appState.categories.count - 1 {
                    Divider()
                        .background(Color.helperSeparator)
                        .padding(.leading, 38)
                }
            }
        }
        .padding(AppSpacing.m)
        .helperCardStyle()
    }

    // MARK: - 行动步骤区（v2.3.0：通用任务树组件，支持子任务/排序/编辑）

    private var stepsSection: some View {
        Group {
            if isEditing {
                // 编辑历史：直接操作该评估的任务快照（不污染全局任务列表）
                TaskTreeSection(tasks: $editSteps, allowsAdd: true)
            } else {
                // 新建流程：操作全局任务列表
                TaskTreeSection(
                    tasks: Binding(
                        get: { appState.actionSteps },
                        set: { appState.replaceSteps($0) }
                    ),
                    allowsAdd: true
                )
            }
        }
    }

    // MARK: - Reflection

    private var reflectionSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.s) {
            Text(l10n.t("Any thoughts or reflections?"))
                .font(AppFont.heading(15))
                .foregroundStyle(Color.helperTextPrimary)

            ReflectionInputField(text: $reflectionText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 主按钮（create = 保存 / edit = 更新）

    private var primaryButton: some View {
        Button {
            isEditing ? update() : save()
        } label: {
            Text(l10n.t(isEditing ? "Update" : "Save"))
                .font(AppFont.heading())
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Color.helperPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func save() {
        let entries = appState.categories.map { category in
            Assessment.ScoreEntry(
                categoryID: category.id.uuidString,
                value: draftValues[category.id] ?? 1
            )
        }
        let assessment = Assessment(
            date: Date(),
            scores: entries,
            steps: appState.actionSteps
        )
        appState.insertAssessment(assessment)
        // P5 修复：反思为空时不覆盖单槽反思与最新 note（避免误清用户已保存的反思）
        if !reflectionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            appState.saveReflection(text: reflectionText)
        }
        ReviewPrompter.recordSaveAndPromptIfNeeded()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        onSaved()
        dismiss()
    }

    /// v2.3.0：更新历史评估（分数不变，回写反思与任务快照）。
    private func update() {
        guard case .edit(let original) = mode else { return }
        var updated = original
        updated.note = reflectionText
        updated.steps = editSteps
        appState.updateAssessment(updated)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        dismiss()
    }

    // MARK: - PDF Export

    @MainActor
    private func exportPDF() async {
        pdfError = nil
        isExportingPDF = true
        defer { isExportingPDF = false }

        let trend = appState.assessments.reversed().map { assessment in
            PDFReportService.TrendPoint(date: assessment.date, balance: assessment.balanceScore)
        }
        let stepsForReport = isEditing ? editSteps : appState.actionSteps
        let stepsTotal = stepsForReport.count
        let stepsDone = stepsForReport.filter(\.isDone).count

        guard let url = await PDFReportService.generate(
            sectors: sectors,
            trend: trend,
            stepsTotal: stepsTotal,
            stepsDone: stepsDone,
            reflection: reflectionText
        ) else {
            pdfError = l10n.t("Could not generate the PDF report.")
            return
        }
        pdfURL = url
        showShareSheet = true
    }

    private func formatScore(_ score: Double) -> String {
        score == score.rounded() ? "\(Int(score))" : String(format: "%.1f", score)
    }
}

// MARK: - 类别统计趋势 sheet（v2.3.0：点击图例类别弹出）

/// 单类别趋势：折线图（该类别历次分数）+ 四统计格。
struct CategoryTrendSheet: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.dismiss) private var dismiss

    let categoryID: UUID

    private struct CategoryPoint: Identifiable {
        let id = UUID()
        let date: Date
        let score: Double
    }

    private var category: Category? {
        appState.categories.first { $0.id == categoryID }
    }

    private var scorePoints: [CategoryPoint] {
        appState.assessments.reversed().compactMap { assessment in
            guard let score = assessment.score(for: categoryID) else { return nil }
            return CategoryPoint(date: assessment.date, score: score)
        }
    }

    private var statistics: (last: Double, max: Double, min: Double, average: Double)? {
        let values = appState.assessments.compactMap { $0.score(for: categoryID) }
        guard !values.isEmpty else { return nil }
        return (
            last: values.first ?? 0,
            max: values.max() ?? 0,
            min: values.min() ?? 0,
            average: values.reduce(0, +) / Double(values.count)
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppSpacing.l) {
                    if let category {
                        VStack(alignment: .leading, spacing: AppSpacing.m) {
                            HStack(spacing: AppSpacing.s) {
                                Circle()
                                    .fill(Color(hex: category.colorHex))
                                    .frame(width: 12, height: 12)
                                Text(category.displayName)
                                    .font(AppFont.heading())
                                    .foregroundStyle(Color.helperTextPrimary)
                            }

                            if let statistics, scorePoints.count >= 2 {
                                Chart(scorePoints) { point in
                                    LineMark(x: .value("Date", point.date), y: .value("Score", point.score))
                                        .foregroundStyle(Color(hex: category.colorHex))
                                        .lineStyle(StrokeStyle(lineWidth: 2))
                                    PointMark(x: .value("Date", point.date), y: .value("Score", point.score))
                                        .foregroundStyle(Color(hex: category.colorHex))
                                        .symbolSize(36)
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
                                .frame(height: 180)

                                HStack(alignment: .top, spacing: AppSpacing.m) {
                                    statCell(label: l10n.t("Last record"), value: statistics.last)
                                    statCell(label: l10n.t("Maximum"), value: statistics.max)
                                    statCell(label: l10n.t("Minimum"), value: statistics.min)
                                    statCell(label: l10n.t("Average"), value: statistics.average)
                                }
                            } else {
                                Text(l10n.t("Not enough assessments yet — complete at least two to see a trend."))
                                    .font(AppFont.callout())
                                    .foregroundStyle(Color.helperTextSecondary)
                                    .padding(.vertical, AppSpacing.l)
                            }
                        }
                        .padding(AppSpacing.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .helperCardStyle()
                    }
                }
                .padding(.horizontal, AppSpacing.screenPadding)
                .padding(.vertical, AppSpacing.m)
            }
            .background(Color.helperBg)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(l10n.t("Close")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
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
}
