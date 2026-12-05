import SwiftUI
import Charts

/// 类别详情页（v2 手册页面 H）：
/// 类别名可编辑 + 12 色调色板弹窗 + 该类别任务列表（增删改勾选）
/// + 该类别分数折线图 + 统计格 + 删除类别按钮（危险色，确认弹窗，级联删任务保留历史快照）。
struct CategoryDetailView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n

    let categoryID: UUID

    @State private var name = ""
    @State private var colorHex = SeedData.palette[0]
    @State private var initialized = false
    @State private var showColorPicker = false
    @State private var showAddTask = false
    @State private var showDeleteConfirm = false
    @FocusState private var nameFocused: Bool

    private var category: Category? {
        appState.categories.first { $0.id == categoryID }
    }

    private var tasks: [ActionStep] {
        appState.actionSteps.filter { $0.categoryID == categoryID.uuidString }
    }

    private struct CategoryPoint: Identifiable {
        let id = UUID()
        let date: Date
        let score: Double
    }

    /// 该类别分数折线数据（时间正序）。
    private var scorePoints: [CategoryPoint] {
        appState.assessments.reversed().compactMap { assessment in
            guard let score = assessment.score(for: categoryID) else { return nil }
            return CategoryPoint(date: assessment.date, score: score)
        }
    }

    private var statistics: (last: Double, max: Double, min: Double, average: Double)? {
        let values = appState.assessments.compactMap { $0.score(for: categoryID) }
        guard let first = values.first, !values.isEmpty else { return nil }
        return (
            last: first,
            max: values.max() ?? 0,
            min: values.min() ?? 0,
            average: values.reduce(0, +) / Double(values.count)
        )
    }

    var body: some View {
        Group {
            if let category {
                content(for: category)
            } else {
                EmptyView()
            }
        }
        .background(Color.helperBg)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: loadFromCategory)
    }

    private func loadFromCategory() {
        guard let category else { return }
        if !initialized {
            initialized = true
            name = category.name
            colorHex = category.colorHex
        }
    }

    // MARK: - Content

    private func content(for category: Category) -> some View {
        ScrollView {
            VStack(spacing: AppSpacing.l) {
                nameCard(category)
                tasksCard
                if let statistics {
                    chartCard(statistics)
                }
                deleteButton
            }
            .padding(.horizontal, AppSpacing.screenPadding)
            .padding(.vertical, AppSpacing.m)
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: AppSpacing.s) {
                    Circle()
                        .fill(Color(hex: category.colorHex))
                        .frame(width: 12, height: 12)
                    Text(category.displayName)
                        .font(AppFont.appTitle())
                        .foregroundStyle(Color.helperTextPrimary)
                        .lineLimit(1)
                }
            }
        }
        .sheet(isPresented: $showColorPicker) {
            ColorPaletteSheet(selectedHex: $colorHex) { hex in
                colorHex = hex
                persistChanges(categoryID: categoryID)
            }
        }
        .sheet(isPresented: $showAddTask) {
            CategoryTaskSheet(categoryID: categoryID)
        }
        .confirmationDialog(
            l10n.tf("Delete \"%@\"?", category.displayName),
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button(l10n.t("Delete Category"), role: .destructive) {
                appState.deleteCategory(category)
            }
            Button(l10n.t("Cancel"), role: .cancel) {}
        } message: {
            Text(l10n.t("Tasks in this category will be removed. Your past assessments are kept."))
        }
    }

    // MARK: - Name & Color

    private func nameCard(_ category: Category) -> some View {
        HStack(spacing: AppSpacing.m) {
            TextField(l10n.t("Category name"), text: $name)
                .font(AppFont.heading())
                .foregroundStyle(Color.helperTextPrimary)
                .focused($nameFocused)
                .onSubmit {
                    nameFocused = false
                    persistChanges(categoryID: category.id)
                }

            Button {
                showColorPicker = true
            } label: {
                Circle()
                    .fill(Color(hex: category.colorHex))
                    .frame(width: 28, height: 28)
                    .overlay(
                        Circle().strokeBorder(Color.helperSeparator, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(l10n.t("Color"))
        }
        .padding(AppSpacing.l)
        .helperCardStyle()
    }

    /// 名称或颜色变更后提交（名称空串时回退原名）。
    private func persistChanges(categoryID: UUID) {
        guard var updated = appState.categories.first(where: { $0.id == categoryID }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.name = trimmed.isEmpty ? updated.name : trimmed
        updated.colorHex = colorHex
        appState.updateCategory(updated)
        appState.refreshWidgetSnapshot()
    }

    // MARK: - Tasks

    private var tasksCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.m) {
            HStack {
                Text(l10n.t("Tasks"))
                    .font(AppFont.heading(16))
                    .foregroundStyle(Color.helperTextPrimary)
                Spacer()
                Button {
                    showAddTask = true
                } label: {
                    Image(systemName: "plus")
                        .font(AppFont.heading())
                        .foregroundStyle(Color.helperPrimary)
                }
                .accessibilityLabel(l10n.t("Add task"))
            }

            if tasks.isEmpty {
                Text(l10n.t("No tasks yet — add one to get started."))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
            } else {
                List {
                    ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
                        taskRow(task)
                    }
                    .onDelete(perform: deleteTasks)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .frame(minHeight: CGFloat(tasks.count) * 48)
                .padding(-AppSpacing.l)   // 抵消 List 默认水平缩进
            }
        }
        .padding(AppSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .helperCardStyle()
    }

    private func taskRow(_ task: ActionStep) -> some View {
        HStack(spacing: AppSpacing.m) {
            Button {
                var updated = task
                updated.isDone.toggle()
                appState.updateStep(updated)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                if task.isDone {
                    ZStack {
                        Circle()
                            .fill(Color(hex: colorHex))
                            .frame(width: 14, height: 14)
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                    }
                } else {
                    Circle()
                        .strokeBorder(Color(hex: colorHex), lineWidth: 1.5)
                        .frame(width: 14, height: 14)
                }
            }
            .buttonStyle(.plain)
            .frame(width: 30, height: 30)
            .accessibilityLabel(task.isDone
                                ? l10n.t("Mark as not done")
                                : l10n.t("Mark as done"))

            Text(task.title)
                .font(AppFont.body(15))
                .foregroundStyle(task.isDone ? Color.helperTextTertiary : Color.helperTextPrimary)
                .strikethrough(task.isDone)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private func deleteTasks(_ offsets: IndexSet) {
        for index in offsets {
            guard let task = tasks[safe: index] else { continue }
            appState.deleteStep(task)
        }
    }

    // MARK: - Chart & Statistics

    private func chartCard(_ stats: (last: Double, max: Double, min: Double, average: Double)) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.m) {
            if scorePoints.count >= 2 {
                Chart(scorePoints) { point in
                    LineMark(x: .value("Date", point.date), y: .value("Score", point.score))
                        .foregroundStyle(Color(hex: colorHex))
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    PointMark(x: .value("Date", point.date), y: .value("Score", point.score))
                        .foregroundStyle(Color(hex: colorHex))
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
                .frame(height: 160)
            } else {
                Text(l10n.t("Not enough assessments yet — complete at least two to see a trend."))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
            }

            HStack(alignment: .top, spacing: AppSpacing.m) {
                statCell(label: l10n.t("Last record"), value: stats.last)
                statCell(label: l10n.t("Maximum"), value: stats.max)
                statCell(label: l10n.t("Minimum"), value: stats.min)
                statCell(label: l10n.t("Average"), value: stats.average)
            }
        }
        .padding(AppSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .helperCardStyle()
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

    // MARK: - Delete

    private var deleteButton: some View {
        Button {
            showDeleteConfirm = true
        } label: {
            Text(l10n.t("Delete Category"))
                .font(AppFont.heading())
                .foregroundStyle(Color.helperDanger)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Color.helperDanger.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// 12 色调色板弹窗（手册：原版是 12 色选择）。
struct ColorPaletteSheet: View {
    @EnvironmentObject private var l10n: L10n
    @Environment(\.dismiss) private var dismiss

    @Binding var selectedHex: String
    let onSelect: (String) -> Void

    init(selectedHex: Binding<String>, onSelect: @escaping (String) -> Void) {
        self._selectedHex = selectedHex
        self.onSelect = onSelect
    }

    private var columns: [GridItem] = Array(
        repeating: GridItem(.flexible(), spacing: AppSpacing.m),
        count: 4
    )

    var body: some View {
        NavigationStack {
            VStack(spacing: AppSpacing.l) {
                LazyVGrid(columns: columns, spacing: AppSpacing.l) {
                    ForEach(SeedData.palette, id: \.self) { hex in
                        Button {
                            selectedHex = hex
                            onSelect(hex)
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            dismiss()
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 52, height: 52)
                                .overlay(
                                    Circle().strokeBorder(
                                        selectedHex == hex ? Color.helperTextPrimary : .clear,
                                        lineWidth: 2
                                    )
                                )
                                .padding(2)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(l10n.tf("Color %@", hex))
                    }
                }
                .padding(AppSpacing.l)
                Spacer()
            }
            .navigationTitle(l10n.t("Color"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(l10n.t("Cancel")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// 类别内新增任务 sheet：仅任务名（类别已固定）。
struct CategoryTaskSheet: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.dismiss) private var dismiss

    let categoryID: UUID
    @State private var title = ""

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(l10n.t("Task")) {
                    TextField(l10n.t("What do you want to do?"), text: $title)
                }
            }
            .navigationTitle(l10n.t("Add Task"))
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
        .presentationDetents([.medium])
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        appState.insertStep(ActionStep(title: trimmed, categoryID: categoryID.uuidString))
        dismiss()
    }
}
