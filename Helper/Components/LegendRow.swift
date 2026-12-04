import SwiftUI

/// 类别图例行（视觉设计规范 §5 LegendRow）
/// - 行高 44pt：左圆点（或芯片）+ body 文字 + 右对齐 callout 数值
/// - 两种风格：`plain`（圆点）与 `chip`（芯片色实底白字，用于小标签）
struct LegendRow: View {
    enum Style {
        /// 圆点 + 名称 + 右侧数值
        case plain
        /// 芯片底白字标签 + 名称 + 右侧数值
        case chip
    }

    let category: MoodCategory
    var title: String?
    var detail: String?
    var style: Style = .plain

    @ScaledMetric(relativeTo: .body) private var minHeight: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var dotSize: CGFloat = 16

    private var displayTitle: String { title ?? category.name }

    var body: some View {
        HStack(spacing: AppSpacing.s) {
            leadingElement

            Text(displayTitle)
                .font(AppFont.body())
                .foregroundColor(.helperTextPrimary)
                .lineLimit(1)

            Spacer(minLength: AppSpacing.s)

            if let detail {
                Text(detail)
                    .font(AppFont.callout())
                    .foregroundColor(.helperTextSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .frame(minHeight: minHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: - Leading Element

    @ViewBuilder
    private var leadingElement: some View {
        switch style {
        case .plain:
            Circle()
                .fill(category.color)
                .frame(width: dotSize, height: dotSize)

        case .chip:
            HStack(spacing: AppSpacing.xs) {
                Image(systemName: category.symbol)
                    .font(.system(size: 10, weight: .semibold))
                Text(category.name)
                    .font(AppFont.micro())
            }
            .foregroundColor(.white)
            .padding(.horizontal, AppSpacing.s)
            .padding(.vertical, AppSpacing.xs)
            .background(category.chipColor)
            .clipShape(Capsule())
            .fixedSize()
        }
    }
}

/// 带分隔线的图例列表容器（行间距 4pt，分隔线 inset 对齐文字）。
struct LegendList: View {
    let categories: [MoodCategory]
    let details: [MoodCategory: String]
    var style: LegendRow.Style = .plain

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(categories.enumerated()), id: \.element.id) { index, category in
                LegendRow(
                    category: category,
                    detail: details[category],
                    style: style
                )
                if index < categories.count - 1 {
                    Divider()
                        .background(Color.helperSeparator)
                        .padding(.leading, 44) // 对齐文字起始位置
                }
            }
        }
    }
}

// MARK: - Preview

#Preview("LegendRow") {
    VStack(spacing: AppSpacing.s) {
        LegendRow(category: MoodCategory.all[0], detail: "12 次")
        LegendRow(category: MoodCategory.all[6], detail: "8 次", style: .chip)
        Divider().padding(.horizontal, AppSpacing.m)
        LegendList(
            categories: Array(MoodCategory.all.prefix(4)),
            details: [
                MoodCategory.all[0]: "12 次",
                MoodCategory.all[1]: "9 次",
                MoodCategory.all[2]: "7 次",
                MoodCategory.all[3]: "4 次"
            ]
        )
    }
    .padding(AppSpacing.screenPadding)
    .background(Color.helperBg)
}
