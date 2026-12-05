import SwiftUI

/// 新增行动步骤 sheet（HomeView "+ Add Task"）：任务名 + 类别选择。
/// v2 手册无 goal/habit 类型区分，Type 分段控件已删除。
struct AddTaskSheet: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var categoryID: String?

    private var categories: [Category] {
        appState.categories
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (categoryID != nil || !categories.isEmpty)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(l10n.t("Task")) {
                    TextField(l10n.t("What do you want to do?"), text: $title)
                }

                Section(l10n.t("Category")) {
                    if categories.isEmpty {
                        Text(l10n.t("No categories available."))
                            .font(AppFont.callout())
                            .foregroundStyle(Color.helperTextSecondary)
                    } else {
                        Picker(l10n.t("Category"), selection: $categoryID) {
                            ForEach(categories) { category in
                                Text(category.displayName)
                                    .tag(category.id.uuidString)
                            }
                        }
                    }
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
            .onAppear {
                if categoryID == nil {
                    categoryID = categories.first?.id.uuidString
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let targetCategoryID = categoryID ?? categories.first?.id.uuidString
        guard let targetCategoryID else { return }
        appState.insertStep(ActionStep(title: trimmed, categoryID: targetCategoryID))
        dismiss()
    }
}
