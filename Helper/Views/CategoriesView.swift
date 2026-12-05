import SwiftUI

/// 类别列表页：行 = 色点 + 名称 + "◷ n/m" 任务进度 + chevron；点击推入类别详情；
/// 拖拽重排保留；右上 + 新增（sheet：名称 + 12 色色板）。
struct CategoriesView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n

    @State private var showAdd = false

    var body: some View {
        List {
            ForEach(appState.categories) { category in
                NavigationLink(value: HomeDestination.categoryDetail(category.id)) {
                    row(for: category)
                }
                .listRowSeparator(.hidden)
            }
            .onMove(perform: move)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.helperBg)
        .navigationTitle(l10n.t("Categories"))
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
                .accessibilityLabel(l10n.t("Add category"))
            }
        }
        .sheet(isPresented: $showAdd) {
            AddCategorySheet()
        }
    }

    // MARK: - Row

    /// 行进度："◷ n/m"（n = 已完成 / m = 总数）。
    private func row(for category: Category) -> some View {
        let steps = appState.actionSteps.filter { $0.categoryID == category.id.uuidString }
        let done = steps.filter(\.isDone).count
        return HStack(spacing: AppSpacing.m) {
            Circle()
                .fill(Color(hex: category.colorHex))
                .frame(width: 14, height: 14)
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
}

/// 新增类别 sheet：名称 + 12 色色板（手册：原版是 12 色选择而非任意 ColorPicker）。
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
