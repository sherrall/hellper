import SwiftUI

/// 类别图例行（v2 手册：左色点 + 类别名 + 右侧数值，行点击推入类别详情）。
struct LegendRow: View {
    let name: String
    let colorHex: String
    var detail: String?

    @ScaledMetric(relativeTo: .body) private var minHeight: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var dotSize: CGFloat = 14

    var body: some View {
        HStack(spacing: AppSpacing.m) {
            Circle()
                .fill(Color(hex: colorHex))
                .frame(width: dotSize, height: dotSize)

            Text(name)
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
}
