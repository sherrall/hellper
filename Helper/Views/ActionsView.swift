import SwiftUI
import SwiftData

/// 行动步骤页：按类别归组列表，goal 勾选完成，habit 每日打卡 + 连续天数。
struct ActionsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query(sort: \Category.sortIndex) private var categories: [Category]
    @Query(sort: \ActionStep.createdAt, order: .reverse) private var steps: [ActionStep]
    @State private var showAdd = false

    private var activeCategories: [Category] {
        categories.filter { !$0.isArchived }
    }

    private struct StepGroup: Identifiable {
        let id: String
        let category: Category?
        let items: [ActionStep]
    }

    private var grouped: [StepGroup] {
        var usedIDs = Set<String>()
        var groups: [StepGroup] = []
        for category in activeCategories {
            let items = steps.filter { $0.categoryID == category.id.uuidString }
            if !items.isEmpty {
                groups.append(StepGroup(id: category.id.uuidString, category: category, items: items))
                usedIDs.insert(category.id.uuidString)
            }
        }
        let orphans = steps.filter { !usedIDs.contains($0.categoryID) }
        if !orphans.isEmpty {
            groups.append(StepGroup(id: "__other__", category: nil, items: orphans))
        }
        return groups
    }

    private var todaySummary: (done: Int, total: Int) {
        let today = Date()
        let done = steps.filter { step in
            switch step.stepType {
            case .goal: return step.isCompleted
            case .habit: return step.isDone(on: today)
            }
        }.count
        return (done, steps.count)
    }

    var body: some View {
        NavigationStack {
            Group {
                if steps.isEmpty {
                    emptyState
                } else {
                    stepList
                }
            }
            .background(Color.helperBg)
            .navigationTitle("Actions")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus")
                            .font(AppFont.heading())
                            .foregroundStyle(Color.helperPrimary)
                    }
                    .accessibilityLabel("Add task")
                }
            }
            .sheet(isPresented: $showAdd) {
                AddTaskSheet()
            }
        }
    }

    // MARK: - Subviews

    private var stepList: some View {
        List {
            Section {
                HStack(spacing: AppSpacing.s) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Color.helperSuccess)
                    Text("\(todaySummary.done) of \(todaySummary.total) done")
                        .font(AppFont.callout())
                        .foregroundStyle(Color.helperTextSecondary)
                        .monospacedDigit()
                }
            }

            ForEach(grouped) { group in
                Section {
                    ForEach(group.items) { step in
                        ActionStepRow(
                            step: step,
                            color: Color(hex: group.category?.colorHex ?? "8A92A0"),
                            onToggle: { toggle(step) }
                        )
                    }
                } header: {
                    HStack(spacing: AppSpacing.s) {
                        Circle()
                            .fill(Color(hex: group.category?.colorHex ?? "8A92A0"))
                            .frame(width: 10, height: 10)
                        Text(group.category?.name ?? "Other")
                            .font(AppFont.heading(14))
                            .foregroundStyle(Color.helperTextSecondary)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private var emptyState: some View {
        VStack(spacing: AppSpacing.m) {
            Image(systemName: "checklist")
                .font(.system(size: 44))
                .foregroundStyle(Color.helperTextTertiary)
            Text("No action steps yet")
                .font(AppFont.heading())
                .foregroundStyle(Color.helperTextPrimary)
            Text("Turn your focus area into goals and daily habits.")
                .font(AppFont.callout())
                .foregroundStyle(Color.helperTextSecondary)
            Button {
                showAdd = true
            } label: {
                Label("Add Task", systemImage: "plus")
                    .font(AppFont.heading())
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, AppSpacing.xl)
                    .frame(height: 46)
                    .background(Color.helperPrimary)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions

    private func toggle(_ step: ActionStep) {
        switch step.stepType {
        case .goal:
            step.isCompleted.toggle()
        case .habit:
            step.toggleDone(on: Date())
        }
        try? context.save()
        appState.refreshWidgetSnapshot()
    }
}

/// 单个步骤行：goal 显示完成勾选；habit 显示今日打卡 + 连续天数。
struct ActionStepRow: View {
    let step: ActionStep
    let color: Color
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: AppSpacing.m) {
            toggleButton

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(step.title)
                    .font(AppFont.body())
                    .foregroundStyle(isDone ? Color.helperTextTertiary : Color.helperTextPrimary)
                    .strikethrough(isDone && step.stepType == .goal)
                HStack(spacing: AppSpacing.s) {
                    Text(step.stepType.label)
                        .font(AppFont.micro())
                        .foregroundStyle(.white)
                        .padding(.horizontal, AppSpacing.s)
                        .padding(.vertical, 2)
                        .background(color)
                        .clipShape(Capsule())
                    if step.stepType == .habit {
                        Text(streakText)
                            .font(AppFont.micro())
                            .foregroundStyle(Color.helperTextSecondary)
                            .monospacedDigit()
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, AppSpacing.xs)
        .accessibilityElement(children: .combine)
    }

    private var isDone: Bool {
        switch step.stepType {
        case .goal: return step.isCompleted
        case .habit: return step.isDone(on: Date())
        }
    }

    private var streakText: String {
        let streak = step.currentStreak
        return streak > 0 ? "Streak: \(streak) day\(streak == 1 ? "" : "s")" : "Not started yet"
    }

    @ViewBuilder
    private var toggleButton: some View {
        Button {
            onToggle()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            if isDone {
                ZStack {
                    Circle()
                        .fill(color)
                        .frame(width: 28, height: 28)
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                }
            } else {
                Circle()
                    .strokeBorder(color, lineWidth: 2)
                    .frame(width: 28, height: 28)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isDone ? "Mark as not done" : "Mark as done")
    }
}
