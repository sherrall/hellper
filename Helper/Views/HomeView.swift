import SwiftUI

/// 首页（v2 手册页面 E + 轮图总览）：导航栏 "Your whelper"（粗体 20pt）+ 打印机 / 齿轮入口。
/// 内容：轮图 → 图例列表 → Categories / History 入口 → 行动步骤区 → 反思输入区 → Save → Reassess。
struct HomeView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n

    @State private var showAddTask = false
    @State private var reflectionText = ""
    @State private var showShareSheet = false
    @State private var pdfURL: URL?
    @State private var pdfError: String?
    @State private var isExportingPDF = false

    private var latest: Assessment? {
        appState.assessments.first
    }

    private var sectors: [WheelSector] {
        appState.categories.map { category in
            WheelSector(
                id: category.id.uuidString,
                name: category.displayName,
                colorHex: category.colorHex,
                score: latest?.score(for: category.id) ?? 0
            )
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.l) {
                wheelCard
                legendCard
                entriesCard
                stepsSection
                reflectionSection
                saveButton
                reassessButton
                if let pdfError {
                    Text(pdfError)
                        .font(AppFont.caption())
                        .foregroundStyle(Color.helperDanger)
                }
            }
            .padding(.horizontal, AppSpacing.screenPadding)
            .padding(.vertical, AppSpacing.m)
        }
        .background(Color.helperBg)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .sheet(isPresented: $showAddTask) {
            AddTaskSheet()
        }
        .sheet(isPresented: $showShareSheet) {
            if let pdfURL {
                ShareLinkView(pdfURL: pdfURL)
            }
        }
        .onAppear {
            reflectionText = appState.reflection.text
            appState.refreshWidgetSnapshot()
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Text(l10n.t("Your whelper"))
                .font(AppFont.appTitle())
                .foregroundStyle(Color.helperTextPrimary)
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                Task { await exportPDF() }
            } label: {
                Image(systemName: "printer")
                    .font(AppFont.heading())
                    .foregroundStyle(Color.helperPrimary)
            }
            .disabled(isExportingPDF)
            .accessibilityLabel(l10n.t("Export PDF report"))
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            NavigationLink(value: HomeDestination.settings) {
                Image(systemName: "gearshape")
                    .font(AppFont.heading())
                    .foregroundStyle(Color.helperPrimary)
            }
            .accessibilityLabel(l10n.t("Settings"))
        }
    }

    // MARK: - Wheel

    private var wheelCard: some View {
        VStack(spacing: AppSpacing.m) {
            WheelChartView(sectors: sectors)
                .frame(height: 300)
            if let latest {
                Text(l10n.tf("Balance: %.1f / 10", latest.balanceScore))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
                    .monospacedDigit()
            } else {
                Text(l10n.t("No assessment yet — tap Reassess to begin."))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.l)
        .helperCardStyle()
    }

    // MARK: - Legend

    private var legendCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(appState.categories.enumerated()), id: \.element.id) { index, category in
                NavigationLink(value: HomeDestination.categoryDetail(category.id)) {
                    LegendRow(
                        name: category.displayName,
                        colorHex: category.colorHex,
                        detail: formatScore(latest?.score(for: category.id) ?? 0)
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

    // MARK: - Entries（Categories / History）

    private var entriesCard: some View {
        VStack(spacing: 0) {
            NavigationLink(value: HomeDestination.categories) {
                entryRow(label: l10n.t("Categories"), systemImage: "square.grid.3x3")
            }
            .buttonStyle(.plain)
            Divider()
                .background(Color.helperSeparator)
                .padding(.leading, AppSpacing.m)
            NavigationLink(value: HomeDestination.history) {
                entryRow(label: l10n.t("History"), systemImage: "clock.arrow.circlepath")
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, AppSpacing.m)
        .helperCardStyle()
    }

    private func entryRow(label: String, systemImage: String) -> some View {
        HStack(spacing: AppSpacing.m) {
            Image(systemName: systemImage)
                .font(AppFont.body())
                .foregroundStyle(Color.helperPrimary)
                .frame(width: 24)
            Text(label)
                .font(AppFont.body())
                .foregroundStyle(Color.helperTextPrimary)
            Spacer()
            Image(systemName: "chevron.right")
                .font(AppFont.micro())
                .foregroundStyle(Color.helperTextTertiary)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    // MARK: - Action Steps（手册页面 E 区域 D3/E3）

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

    // MARK: - Save / Reassess

    private var saveButton: some View {
        Button {
            saveReflection()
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

    private var reassessButton: some View {
        NavigationLink(value: HomeDestination.assessment) {
            Text(l10n.t("Reassess"))
                .font(AppFont.heading())
                .foregroundStyle(Color.helperPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Color.helperCardPressed)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func saveReflection() {
        appState.saveReflection(text: reflectionText)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    // MARK: - PDF Export

    private func exportPDF() async {
        pdfError = nil
        isExportingPDF = true
        defer { isExportingPDF = false }

        let latest = appState.assessments.first
        let sectors = appState.categories.map { category in
            WheelSector(
                id: category.id.uuidString,
                name: category.displayName,
                colorHex: category.colorHex,
                score: latest?.score(for: category.id) ?? 0
            )
        }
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
            reflection: latest?.note ?? ""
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

/// PDF 分享容器视图（HomeView / SettingsView 共用）。
struct ShareLinkView: View {
    let pdfURL: URL

    var body: some View {
        VStack(spacing: AppSpacing.l) {
            Image(systemName: "doc.richtext.fill")
                .font(.system(size: 44))
                .foregroundStyle(Color.helperPrimary)
            Text(L10n.shared.t("Your report is ready"))
                .font(AppFont.heading())
                .foregroundStyle(Color.helperTextPrimary)
            ShareLink(item: pdfURL) {
                Label(L10n.shared.t("Share PDF"), systemImage: "square.and.arrow.up")
                    .font(AppFont.heading())
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, AppSpacing.xl)
                    .frame(height: 48)
                    .background(Color.helperPrimary)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.helperBg)
        .presentationDetents([.medium])
    }
}
