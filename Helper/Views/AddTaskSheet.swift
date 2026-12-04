import SwiftUI
import SwiftData

/// 新增行动步骤：标题 + 类别 + 类型（Goal / Habit）。
struct AddTaskSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Query(sort: \Category.sortIndex) private var categories: [Category]

    @State private var title = ""
    @State private var categoryID: String?
    @State private var type: ActionStep.StepType = .goal

    private var activeCategories: [Category] {
        categories.filter { !$0.isArchived }
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (categoryID != nil || !activeCategories.isEmpty)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Task") {
                    TextField("What do you want to do?", text: $title)
                }

                Section("Category") {
                    if activeCategories.isEmpty {
                        Text("No categories available.")
                            .font(AppFont.callout())
                            .foregroundStyle(Color.helperTextSecondary)
                    } else {
                        Picker("Category", selection: $categoryID) {
                            ForEach(activeCategories) { category in
                                Text(category.name)
                                    .tag(category.id.uuidString)
                            }
                        }
                    }
                }

                Section("Type") {
                    Picker("Type", selection: $type) {
                        ForEach(ActionStep.StepType.allCases) { stepType in
                            Text(stepType.label).tag(stepType)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(type == .goal
                         ? "A one-off goal you complete and check off."
                         : "A daily habit you check in on every day and build a streak.")
                        .font(AppFont.caption())
                        .foregroundStyle(Color.helperTextSecondary)
                }
            }
            .navigationTitle("Add Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(AppFont.heading())
                        .disabled(!canSave)
                }
            }
            .onAppear {
                if categoryID == nil {
                    categoryID = activeCategories.first?.id.uuidString
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let targetCategoryID = categoryID ?? activeCategories.first?.id.uuidString
        guard let targetCategoryID else { return }
        context.insert(ActionStep(
            title: trimmed,
            categoryID: targetCategoryID,
            type: type.rawValue
        ))
        try? context.save()
        appState.refreshWidgetSnapshot()
        dismiss()
    }
}
