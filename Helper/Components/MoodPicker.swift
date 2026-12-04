import SwiftUI

/// 12 类别情绪选择网格（视觉设计规范 §5 MoodPicker）
/// - 3 列网格，芯片高 40pt，pill 圆角，micro 字号
/// - 选中态：芯片色实底 + 白字；未选中：1pt separator 描边 + 二级文字
/// - 单选默认，`allowsMultipleSelection` 可切换多选
struct MoodPicker: View {
    var categories: [MoodCategory] = MoodCategory.all
    @Binding var selection: Set<String>
    var allowsMultipleSelection = false

    @ScaledMetric(relativeTo: .body) private var chipHeight: CGFloat = 40
    private let columns: [GridItem] = Array(
        repeating: GridItem(.flexible(), spacing: AppSpacing.s),
        count: 3
    )

    var body: some View {
        LazyVGrid(columns: columns, spacing: AppSpacing.s) {
            ForEach(categories) { category in
                moodChip(for: category)
            }
        }
    }

    // MARK: - Chip

    @ViewBuilder
    private func moodChip(for category: MoodCategory) -> some View {
        let isSelected = selection.contains(category.id)

        Button {
            toggle(category)
        } label: {
            HStack(spacing: AppSpacing.xs) {
                Image(systemName: category.symbol)
                    .font(.system(size: 12, weight: .semibold))
                Text(category.name)
                    .font(AppFont.micro())
                    .lineLimit(1)
            }
            .foregroundColor(isSelected ? .white : .helperTextSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: chipHeight)
            .background(chipBackground(isSelected: isSelected, category: category))
            .clipShape(Capsule())
            .overlay(
                Capsule().strokeBorder(
                    isSelected ? Color.clear : Color.helperSeparator,
                    lineWidth: 1
                )
            )
        }
        .buttonStyle(.plain)
        .scaleEffect(isSelected ? 1.0 : 0.98)
        .animation(.spring(response: 0.25, dampingFraction: 0.75), value: isSelected)
        .accessibilityLabel(category.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func chipBackground(isSelected: Bool, category: MoodCategory) -> Color {
        isSelected ? category.chipColor : Color.helperCard
    }

    // MARK: - Selection Logic

    private func toggle(_ category: MoodCategory) {
        if allowsMultipleSelection {
            if selection.contains(category.id) {
                selection.remove(category.id)
            } else {
                selection.insert(category.id)
            }
        } else {
            selection = [category.id]
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

// MARK: - Convenience Binding

extension MoodPicker {
    /// 单选便捷初始化：绑定单个 `String?`。
    static func single(
        selection binding: Binding<String?>,
        categories: [MoodCategory] = MoodCategory.all
    ) -> some View {
        MoodPicker(
            categories: categories,
            selection: Binding(
                get: { binding.wrappedValue.map { [$0] } ?? [] },
                set: { binding.wrappedValue = $0.first }
            ),
            allowsMultipleSelection: false
        )
    }
}

// MARK: - Preview

#Preview("MoodPicker") {
    struct PreviewContainer: View {
        @State private var single: Set<String> = ["happy"]
        @State private var singleID: String? = "happy"
        @State private var multi: Set<String> = ["calm", "focus"]
        var body: some View {
            VStack(spacing: AppSpacing.xl) {
                MoodPicker(selection: $single)
                MoodPicker(selection: $multi, allowsMultipleSelection: true)
                MoodPicker.single(selection: $singleID)
            }
            .padding(AppSpacing.screenPadding)
        }
    }
    return PreviewContainer()
        .background(Color.helperBg)
}
