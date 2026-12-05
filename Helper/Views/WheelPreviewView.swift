import SwiftUI

/// 「你的生活之轮」预览页（Tab1「创建生活之轮」按钮 fullScreenCover 弹出）。
/// 导航栏：左上关闭 + 居中标题 + 右上打印机（PDF 导出）。
/// 内容：轮图（按本次打分绘制）+ 图例 + 行动步骤区 + 反思输入 + 保存按钮。
/// 保存：insertAssessment → saveReflection → ReviewPrompter → onSaved（打分页重置）→ dismiss。
struct WheelPreviewView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.dismiss) private var dismiss

    /// 本次打分值的拷贝（cover 内不回写打分页状态）。
    let draftValues: [UUID: Double]
    /// 保存成功后的回调（打分页滑条重置回 1）。
    let onSaved: () -> Void

    @State private var reflectionText = ""
    @State private var showAddTask = false
    @State private var showShareSheet = false
    @State private var pdfURL: URL?
    @State private var isExportingPDF = false
    @State private var pdfError: String?

    private var sectors: [WheelSector] {
        appState.categories.map { category in
            WheelSector(
                id: category.id.uuidString,
                name: category.displayName,
                colorHex: category.colorHex,
                score: draftValues[category.id] ?? 1
            )
        }
    }

    var body: some View {
        NavigationStack {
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

                    saveButton
                        .padding(.top, AppSpacing.m)
                        .padding(.bottom, AppSpacing.xl)
                }
                .padding(.horizontal, AppSpacing.screenPadding)
            }
            .background(Color.helperBg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(AppFont.heading(17))
                            .foregroundStyle(Color.helperTextPrimary)
                    }
                    .accessibilityLabel(l10n.t("Close"))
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
            .sheet(isPresented: $showAddTask) {
                AddTaskSheet()
            }
            .sheet(isPresented: $showShareSheet) {
                if let pdfURL {
                    ShareLinkView(pdfURL: pdfURL)
                }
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
        }
    }

    // MARK: - 图例列表（按本次 draftValues 计算分数）

    private var legendCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(appState.categories.enumerated()), id: \.element.id) { index, category in
                LegendRow(
                    name: category.displayName,
                    colorHex: category.colorHex,
                    detail: formatScore(draftValues[category.id] ?? 1)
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
    }

    // MARK: - Action Steps（原 HomeView 区块原样搬运）

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.m) {
            Text(l10n.t("What small step can you take today?"))
                .font(AppFont.heading(16))
                .foregroundStyle(Color.helperTextPrimary)

            if appState.actionSteps.isEmpty {
                Text(l10n.t("No tasks yet — add one to get started."))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(appState.actionSteps.enumerated()), id: \.element.id) { index, step in
                        SwipeToDeleteRow {
                            taskRow(step)
                        } onDelete: {
                            deleteStep(at: index)
                        }
                        if index < appState.actionSteps.count - 1 {
                            Divider()
                                .background(Color.helperSeparator)
                        }
                    }
                }
            }

            Button {
                showAddTask = true
            } label: {
                HStack(spacing: AppSpacing.s) {
                    Image(systemName: "plus")
                        .font(AppFont.heading(20))
                    Text(l10n.t("Add Task"))
                        .font(AppFont.heading(16))
                }
                .foregroundStyle(Color.helperPrimary)
                .frame(minHeight: 40)
            }
            .buttonStyle(.plain)
        }
        .padding(AppSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .helperCardStyle()
    }

    /// 任务行：空心圆（描边类别色，14pt）+ 任务名 + 次行 "# 类别名"。
    private func taskRow(_ step: ActionStep) -> some View {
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
                        Circle()
                            .fill(color)
                            .frame(width: 14, height: 14)
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                    }
                } else {
                    Circle()
                        .strokeBorder(color, lineWidth: 1.5)
                        .frame(width: 14, height: 14)
                }
            }
            .buttonStyle(.plain)
            .frame(width: 30, height: 30)
            .accessibilityLabel(step.isDone
                                ? l10n.t("Mark as not done")
                                : l10n.t("Mark as done"))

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

    private func deleteStep(at index: Int) {
        guard let step = appState.actionSteps[safe: index] else { return }
        appState.deleteStep(step)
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

    // MARK: - Save

    private var saveButton: some View {
        Button {
            save()
        } label: {
            Text(l10n.t("Save"))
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
            steps: appState.actionSteps.map { step in
                StepSnapshot(title: step.title, categoryID: step.categoryID, isDone: step.isDone)
            }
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

    // MARK: - PDF Export（sectors 用本次 draftValues）

    @MainActor
    private func exportPDF() async {
        pdfError = nil
        isExportingPDF = true
        defer { isExportingPDF = false }

        let trend = appState.assessments.reversed().map { assessment in
            PDFReportService.TrendPoint(date: assessment.date, balance: assessment.balanceScore)
        }
        let stepsTotal = appState.actionSteps.count
        let stepsDone = appState.actionSteps.filter(\.isDone).count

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
