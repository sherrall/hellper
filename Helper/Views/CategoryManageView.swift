import SwiftUI

/// 类别管理页：列表（色点 + 名称 + 分数徽章）、拖拽重排、添加/编辑（sheet）、删除（确认 + 级联）。
struct CategoryManageView: View {
    @EnvironmentObject private var appState: AppState

    @State private var showAdd = false
    @State private var editingCategory: Category?
    @State private var pendingDelete: Category?

    private var activeCategories: [Category] {
        appState.categories.filter { !$0.isArchived }
    }

    private var latest: Assessment? {
        appState.assessments.first
    }

    private var deleteBinding: Binding<Bool> {
        Binding(
            get: { pendingDelete != nil },
            set: { shown in
                if !shown { pendingDelete = nil }
            }
        )
    }

    var body: some View {
        List {
            ForEach(activeCategories) { category in
                row(for: category)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            pendingDelete = category
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
            }
            .onMove(perform: move)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.helperBg)
        .navigationTitle("Categories")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                EditButton()
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                        .font(AppFont.heading())
                        .foregroundStyle(Color.helperPrimary)
                }
                .accessibilityLabel("Add category")
            }
        }
        .sheet(isPresented: $showAdd) {
            CategoryEditSheet(category: nil)
        }
        .sheet(item: $editingCategory) { category in
            CategoryEditSheet(category: category)
        }
        .confirmationDialog(
            "Delete \"\(pendingDelete?.name ?? "")\"?",
            isPresented: deleteBinding,
            titleVisibility: .visible
        ) {
            Button("Delete Category", role: .destructive) {
                if let category = pendingDelete {
                    appState.deleteCategory(category)
                }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDelete = nil
            }
        } message: {
            Text("Action steps in this category will be removed. Your past assessments are kept.")
        }
    }

    // MARK: - Row

    private func row(for category: Category) -> some View {
        Button {
            editingCategory = category
        } label: {
            HStack(spacing: AppSpacing.m) {
                Circle()
                    .fill(Color(hex: category.colorHex))
                    .frame(width: 14, height: 14)
                Text(category.name)
                    .font(AppFont.body())
                    .foregroundStyle(Color.helperTextPrimary)
                    .lineLimit(1)
                Spacer()
                let score = latest?.score(for: category.id) ?? 0
                Text("\(Int(score.rounded()))/10")
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
                    .monospacedDigit()
                    .padding(.horizontal, AppSpacing.s)
                    .padding(.vertical, 2)
                    .background(Color.helperCardPressed)
                    .clipShape(Capsule())
                Image(systemName: "chevron.right")
                    .font(AppFont.micro())
                    .foregroundStyle(Color.helperTextTertiary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Reorder

    private func move(from source: IndexSet, to destination: Int) {
        var reordered = activeCategories
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, category) in reordered.enumerated() {
            var updated = category
            updated.sortIndex = index
            reordered[index] = updated
        }
        appState.updateCategories(reordered)
        appState.refreshWidgetSnapshot()
    }
}

/// 添加 / 编辑类别：名称 + 12 色色板选择。
struct CategoryEditSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let category: Category?   // nil = 新增

    @State private var name = ""
    @State private var colorHex = SeedData.palette[0]
    @State private var initialized = false

    private var columns: [GridItem] = Array(
        repeating: GridItem(.flexible(), spacing: AppSpacing.s),
        count: 6
    )

    init(category: Category?) {
        self.category = category
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Category name", text: $name)
                }

                Section("Color") {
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
                            .accessibilityLabel("Color \(hex)")
                        }
                    }
                    .padding(.vertical, AppSpacing.xs)
                }
            }
            .navigationTitle(category == nil ? "Add Category" : "Edit Category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") { save() }
                        .font(AppFont.heading())
                        .disabled(!canSave)
                }
            }
            .onAppear {
                guard !initialized else { return }
                initialized = true
                if let category {
                    name = category.name
                    colorHex = category.colorHex
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let category {
            var updated = category
            updated.name = trimmed
            updated.colorHex = colorHex
            appState.updateCategory(updated)
        } else {
            appState.insertCategory(Category(
                name: trimmed,
                colorHex: colorHex,
                sortIndex: nextSortIndex(),
                isCustom: true
            ))
        }
        appState.refreshWidgetSnapshot()
        dismiss()
    }

    private func nextSortIndex() -> Int {
        (appState.categories.map(\.sortIndex).max() ?? -1) + 1
    }
}
