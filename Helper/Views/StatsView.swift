import SwiftUI

/// Tab3「统计」：Section1 = 最新评估轮图卡 + Balance 分数；Section2 = 类别列表
/// （色点 + 名称 + ◷ n/m 任务进度，点击推入详情，拖拽重排保留）。
/// 导航栏：leading EditButton；trailing plus（新增类别）+ printer（PDF）+ gear（设置）。
struct StatsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n

    // v2.3.1：设置入口改为 sheet 弹出，不再依赖 NavigationStack push
    //（iOS 16.3 下 TabView 内 toolbar 的 push 两次修复均不可靠，sheet 通道实测稳定）。
    @State private var showSettings = false

    @State private var showAddCategory = false
    @State private var showShareSheet = false
    @State private var pdfURL: URL?
    @State private var isExportingPDF = false
    @State private var pdfError: String?

    private var latest: Assessment? { appState.assessments.first }

    var body: some View {
        List {
            Section {
                wheelCard
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            .listRowSeparator(.hidden)

            Section {
                ForEach(appState.categories) { category in
                NavigationLink(value: HomeDestination.categoryDetail(category.id)) {
                    row(for: category)
                }
                .listRowSeparatorTint(Color.helperSeparator)
                }
                .onMove(perform: move)
            }

            // v2.3.1：设置入口行（List 内永远渲染，不依赖 toolbar）。
            // 点击弹 sheet + 独立 NavigationStack，绕开外层栈的全部 iOS 16.3 导航坑。
            Section {
                Button {
                    showSettings = true
                } label: {
                    HStack(spacing: AppSpacing.m) {
                        Image(systemName: "gearshape")
                            .font(AppFont.heading())
                            .foregroundStyle(Color.helperPrimary)
                        Text(l10n.t("Settings"))
                            .font(AppFont.body())
                            .foregroundStyle(Color.helperTextPrimary)
                        Spacer()
                    }
                    .frame(minHeight: 44)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.helperBg)
        .navigationTitle(l10n.t("Stats"))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                EditButton()
            }
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    showAddCategory = true
                } label: {
                    Image(systemName: "plus")
                        .font(AppFont.heading())
                        .foregroundStyle(Color.helperPrimary)
                }
                .accessibilityLabel(l10n.t("Add category"))

                Button {
                    Task { await exportPDF() }
                } label: {
                    if isExportingPDF {
                        ProgressView()
                    } else {
                        Image(systemName: "printer")
                            .font(AppFont.heading())
                            .foregroundStyle(Color.helperPrimary)
                    }
                }
                .disabled(isExportingPDF || latest == nil)
                .accessibilityLabel(l10n.t("Export PDF report"))

                Button {
                    // v2.3.1：与 List 内设置行同路——sheet 弹出，不走 push
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(AppFont.heading())
                        .foregroundStyle(Color.helperPrimary)
                }
                .accessibilityLabel(l10n.t("Settings"))
            }
        }
        .sheet(isPresented: $showAddCategory) {
            AddCategorySheet()
        }
        .fullScreenCover(isPresented: $showSettings) {
            // v2.3.1：设置页自带 NavigationStack + 本地 navigationDestination（About 推入用），
            // 与外层 TabView 栈完全解耦。
            NavigationStack {
                SettingsView()
                    .navigationDestination(for: HomeDestination.self) { destination in
                        switch destination {
                        case .about:
                            AboutView()
                        case .categoryDetail(let id):
                            CategoryDetailView(categoryID: id)
                        case .settings:
                            SettingsView()
                        }
                    }
            }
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

    // MARK: - Wheel Card

    private var wheelCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.m) {
            if let latest {
                WheelChartView(sectors: sectors(for: latest))
                    .frame(height: 260)
                    .frame(maxWidth: .infinity)

                HStack {
                    Text(l10n.t("Balance"))
                        .font(AppFont.heading(16))
                        .foregroundStyle(Color.helperTextPrimary)
                    Spacer()
                    Text(l10n.tf("Balance: %.1f / 10", latest.balanceScore))
                        .font(AppFont.callout())
                        .foregroundStyle(Color.helperTextSecondary)
                        .monospacedDigit()
                }
            } else {
                Text(l10n.t("No assessments yet."))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, AppSpacing.xl)
            }
        }
        .padding(AppSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .helperCardStyle()
    }

    private func sectors(for assessment: Assessment) -> [WheelSector] {
        appState.categories.map { category in
            WheelSector(
                id: category.id.uuidString,
                name: category.displayName,
                colorHex: category.colorHex,
                score: assessment.score(for: category.id) ?? 0
            )
        }
    }

    // MARK: - Row（原 CategoriesView 原样搬运）

    /// 行进度："◷ n/m"（n = 已完成 / m = 总数）。
    private func row(for category: Category) -> some View {
        let steps = appState.actionSteps.filter { $0.categoryID == category.id.uuidString }
        let done = steps.filter(\.isDone).count
        return HStack(spacing: AppSpacing.m) {
            Circle()
                .fill(Color(hex: category.colorHex))
                .frame(width: 12, height: 12)
            Text(category.displayName)
                .font(AppFont.body())
                .foregroundStyle(Color.helperTextPrimary)
                .lineLimit(1)
            Spacer()
            Text("◷ \(done)/\(steps.count)")
                .font(AppFont.callout())
                .foregroundStyle(Color.helperTextSecondary)
                .monospacedDigit()
        }
        .frame(minHeight: 56)   // 手册页面 B：行高 ≈56pt
        .accessibilityElement(children: .combine)
    }

    // MARK: - Reorder

    private func move(from source: IndexSet, to destination: Int) {
        var reordered = appState.categories
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, category) in reordered.enumerated() {
            reordered[index].sortIndex = index
        }
        appState.updateCategories(reordered)
        appState.refreshWidgetSnapshot()
    }

    // MARK: - PDF Export（用最新 assessment）

    @MainActor
    private func exportPDF() async {
        pdfError = nil
        isExportingPDF = true
        defer { isExportingPDF = false }

        guard let latest else { return }
        let trend = appState.assessments.reversed().map { assessment in
            PDFReportService.TrendPoint(date: assessment.date, balance: assessment.balanceScore)
        }
        let stepsTotal = appState.actionSteps.count
        let stepsDone = appState.actionSteps.filter(\.isDone).count

        guard let url = await PDFReportService.generate(
            sectors: sectors(for: latest),
            trend: trend,
            stepsTotal: stepsTotal,
            stepsDone: stepsDone,
            reflection: latest.note
        ) else {
            pdfError = l10n.t("Could not generate the PDF report.")
            return
        }
        pdfURL = url
        showShareSheet = true
    }
}

/// 新增类别 sheet（原 CategoriesView.swift 搬出，实现不变）：名称 + 12 色色板
/// （手册：原版是 12 色选择而非任意 ColorPicker）。
struct AddCategorySheet: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var colorHex = SeedData.palette[0]

    private var columns: [GridItem] = Array(
        repeating: GridItem(.flexible(), spacing: AppSpacing.s),
        count: 6
    )

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(l10n.t("Name")) {
                    TextField(l10n.t("Category name"), text: $name)
                }

                Section(l10n.t("Color")) {
                    LazyVGrid(columns: columns, spacing: AppSpacing.s) {
                        ForEach(SeedData.palette, id: \.self) { hex in
                            Button {
                                colorHex = hex
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle().strokeBorder(
                                            colorHex == hex ? Color.helperTextPrimary : .clear,
                                            lineWidth: 2
                                        )
                                    )
                                    .padding(2)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(l10n.tf("Color %@", hex))
                        }
                    }
                    .padding(.vertical, AppSpacing.xs)
                }
            }
            .navigationTitle(l10n.t("Add Category"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(l10n.t("Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(l10n.t("Save")) { save() }
                        .font(AppFont.heading())
                        .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        appState.insertCategory(Category(
            name: trimmed,
            colorHex: colorHex,
            sortIndex: (appState.categories.map(\.sortIndex).max() ?? -1) + 1,
            isCustom: true
        ))
        appState.refreshWidgetSnapshot()
        dismiss()
    }
}
