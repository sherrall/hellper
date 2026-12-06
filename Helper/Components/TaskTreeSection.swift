import SwiftUI

/// 通用任务树区块（v2.3.0）：无限层级子任务 + 同级排序 + 勾选 + 左滑删除。
/// tasks 为扁平数组，数组顺序即展示顺序（DFS：顶级按序，子任务紧跟父后缩进展示）。
/// 数据源由调用方决定：新增流程绑全局 actionSteps（经 replaceSteps 提交），编辑历史绑评估快照数组。
struct TaskTreeSection: View {
    @Binding var tasks: [ActionStep]
    /// 是否显示底部「+ 添加任务」入口（手册页面 D 区块无 Add Task）
    var allowsAdd: Bool = true

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n

    @State private var showInput = false
    @State private var inputParent: ActionStep?

    // MARK: - 树展开（DFS）

    private var rows: [Row] {
        var result: [Row] = []
        var consumed = Set<UUID>()
        collect(parentID: nil, depth: 0, into: &result, consumed: &consumed)
        // 防御：父任务已消失的孤儿当作顶级展示
        for step in tasks where !consumed.contains(step.id) {
            consumed.insert(step.id)
            result.append(Row(step: step, depth: 0))
            collect(parentID: step.id, depth: 1, into: &result, consumed: &consumed)
        }
        return result
    }

    private struct Row {
        let step: ActionStep
        let depth: Int
    }

    private func collect(parentID: UUID?, depth: Int, into result: inout [Row], consumed: inout Set<UUID>) {
        for step in tasks where step.parentID == parentID && !consumed.contains(step.id) {
            consumed.insert(step.id)
            result.append(Row(step: step, depth: depth))
            collect(parentID: step.id, depth: depth + 1, into: &result, consumed: &consumed)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.m) {
            Text(l10n.t("What small step can you take today?"))
                .font(AppFont.heading(16))
                .foregroundStyle(Color.helperTextPrimary)

            if tasks.isEmpty {
                Text(l10n.t("No tasks yet — add one to get started."))
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.step.id) { index, row in
                        SwipeToDeleteRow {
                            taskRow(row)
                        } onDelete: {
                            delete(row.step)
                        }
                        if index < rows.count - 1 {
                            Divider().background(Color.helperSeparator)
                        }
                    }
                }
            }

            if allowsAdd {
                Button {
                    inputParent = nil
                    showInput = true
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
        }
        .padding(AppSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .helperCardStyle()
        .sheet(isPresented: $showInput) {
            TaskInputSheet(
                parent: inputParent,
                onAdd: { newStep in append(newStep, under: inputParent) }
            )
        }
    }

    // MARK: - Row UI

    private func taskRow(_ row: Row) -> some View {
        let step = row.step
        let category = appState.categories.first { $0.id.uuidString == step.categoryID }
        let color = Color(hex: category?.colorHex ?? "8A92A0")
        return HStack(spacing: AppSpacing.m) {
            Button {
                toggle(step)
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

            // 排序 / 子任务入口（≡ 手柄，弹菜单）
            Menu {
                Button {
                    inputParent = step
                    showInput = true
                } label: {
                    Label(l10n.t("Add Subtask"), systemImage: "plus")
                }
                Button {
                    move(step: step, offset: -1)
                } label: {
                    Label(l10n.t("Move Up"), systemImage: "arrow.up")
                }
                .disabled(!canMove(step, offset: -1))
                Button {
                    move(step: step, offset: +1)
                } label: {
                    Label(l10n.t("Move Down"), systemImage: "arrow.down")
                }
                .disabled(!canMove(step, offset: +1))
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.helperTextSecondary)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(l10n.t("Task options"))
        }
        .padding(.leading, CGFloat(row.depth) * 20)   // 子任务层级缩进
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Operations

    private func toggle(_ step: ActionStep) {
        if let index = tasks.firstIndex(where: { $0.id == step.id }) {
            tasks[index].isDone.toggle()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    /// 级联删除（父任务连同全部子孙）。
    private func delete(_ step: ActionStep) {
        let doomed = descendantIDs(of: step) + [step.id]
        tasks.removeAll { doomed.contains($0.id) }
    }

    private func descendantIDs(of step: ActionStep) -> [UUID] {
        var result: [UUID] = []
        var queue = [step.id]
        while !queue.isEmpty {
            let parent = queue.removeFirst()
            for child in tasks where child.parentID == parent {
                result.append(child.id)
                queue.append(child.id)
            }
        }
        return result
    }

    /// 添加任务/子任务：直接 append（数组序即展示序，DFS 自然归位）。
    private func append(_ step: ActionStep, under parent: ActionStep?) {
        tasks.append(step)
    }

    /// 同级存在相邻兄弟才可移动。
    private func canMove(_ step: ActionStep, offset: Int) -> Bool {
        neighbor(of: step, offset: offset) != nil
    }

    private func move(step: ActionStep, offset: Int) {
        guard let neighbor = neighbor(of: step, offset: offset),
              let i = tasks.firstIndex(where: { $0.id == step.id }),
              let j = tasks.firstIndex(where: { $0.id == neighbor.id }) else { return }
        tasks.swapAt(i, j)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func siblingIDs(of step: ActionStep) -> [UUID] {
        tasks.filter { $0.parentID == step.parentID }.map(\.id)
    }

    private func neighbor(of step: ActionStep, offset: Int) -> ActionStep? {
        let siblings = tasks.filter { $0.parentID == step.parentID }
        guard let index = siblings.firstIndex(where: { $0.id == step.id }) else { return nil }
        let target = index + offset
        guard siblings.indices.contains(target) else { return nil }
        return siblings[target]
    }
}

// MARK: - 任务/子任务输入 sheet

/// 新增任务（parent == nil，可选类别）或子任务（parent != nil，类别继承父任务）。
private struct TaskInputSheet: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.dismiss) private var dismiss

    let parent: ActionStep?
    let onAdd: (ActionStep) -> Void

    @State private var title = ""
    @State private var categoryID: String = ""

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !categoryID.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(l10n.t(parent == nil ? "Add Task" : "Add Subtask")) {
                    TextField(l10n.t("What do you want to do?"), text: $title)
                }
                // 子任务类别继承父任务，不显示选择器
                if parent == nil {
                    Section(l10n.t("Category")) {
                        Picker(l10n.t("Category"), selection: $categoryID) {
                            ForEach(appState.categories) { category in
                                Text(category.displayName).tag(category.id.uuidString)
                            }
                        }
                    }
                }
            }
            .navigationTitle(l10n.t(parent == nil ? "Add Task" : "Add Subtask"))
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
            .onAppear {
                if let parent {
                    categoryID = parent.categoryID
                } else if categoryID.isEmpty {
                    categoryID = appState.categories.first?.id.uuidString ?? ""
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !categoryID.isEmpty else { return }
        onAdd(ActionStep(
            title: trimmed,
            categoryID: categoryID,
            parentID: parent?.id
        ))
        dismiss()
    }
}
