import SwiftUI

/// 0–10 分评分滑块（视觉设计规范 §5 ScoreSlider）
/// - 轨道：8pt 胶囊，已选段类别色渐变，未选段 separator 色
/// - 拇指：28pt 白底圆 + 2pt 类别色描边
/// - 拖动时上方浮出数值气泡，跨过整数触发轻触感
struct ScoreSlider: View {
    let title: String
    @Binding var value: Double
    var tint: Color = .helperPrimary

    @State private var isDragging = false
    @State private var lastTick = 0
    /// 轨道实际可用拖动宽度（由 GeometryReader 实测，= 轨道宽度 - 拇指直径）。
    @State private var usableWidth: CGFloat = 0

    @ScaledMetric(relativeTo: .body) private var trackHeight: CGFloat = 8
    @ScaledMetric(relativeTo: .body) private var thumbSize: CGFloat = 28

    private let minValue: Double = 0
    private let maxValue: Double = 10

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(AppFont.heading())
                    .foregroundColor(.helperTextPrimary)
                Spacer()
                Text(valueText)
                    .font(AppFont.numeric(28))
                    .foregroundColor(tint)
                    .monospacedDigit()
            }

            sliderBody
                .frame(height: 44) // 触达热区 ≥44pt
                .contentShape(Rectangle())
                .gesture(dragGesture)
                .background(
                    // GeometryReader 实测轨道宽度（onGeometryChange 需 iOS 18，部署目标 17.0 故用此方案）
                    GeometryReader { geo in
                        Color.clear
                            .onAppear { usableWidth = geo.size.width - thumbSize }
                            .onChange(of: geo.size.width) { _, newWidth in
                                usableWidth = newWidth - thumbSize
                            }
                    }
                )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(Int(value)) of \(Int(maxValue))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(maxValue, value + 1)
            case .decrement: value = max(minValue, value - 1)
            @unknown default: break
            }
        }
    }

    // MARK: - Subviews

    private var sliderBody: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let usable = width - thumbSize
            let fraction = normalizedProgress
            let thumbX = usable * fraction

            ZStack(alignment: .leading) {
                // 轨道
                Capsule()
                    .fill(Color.helperSeparator)
                    .frame(height: trackHeight)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // 已选段
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(0.7), tint],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )
                    .frame(width: max(thumbSize * fraction, trackHeight), height: trackHeight)

                // 拇指
                Circle()
                    .fill(Color.helperCard)
                    .overlay(
                        Circle().strokeBorder(tint, lineWidth: 2)
                    )
                    .frame(width: thumbSize, height: thumbSize)
                    .shadow(color: AppShadow.cardColor, radius: 4, y: 1)
                    .scaleEffect(isDragging ? 1.12 : 1)
                    .offset(x: thumbX)
                    .animation(.spring(response: 0.25, dampingFraction: 0.8),
                               value: isDragging)

                // 数值气泡（拖动中显示）
                if isDragging {
                    Text(valueText)
                        .font(AppFont.micro(13))
                        .foregroundColor(.white)
                        .padding(.horizontal, AppSpacing.s)
                        .padding(.vertical, AppSpacing.xs)
                        .background(tint)
                        .clipShape(Capsule())
                        .fixedSize()
                        .offset(x: bubbleOffset(thumbX: thumbX, usable: usable))
                        .offset(y: -30)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .frame(width: width, height: geo.size.height, alignment: .center)
        }
    }

    // MARK: - Interaction

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { gesture in
                isDragging = true
                updateValue(inDragAt: gesture.location.x)
            }
            .onEnded { _ in
                isDragging = false
            }
    }

    private func updateValue(inDragAt x: CGFloat) {
        // 可用宽度来自 GeometryReader 实测（background GeometryReader 回写 usableWidth），
        // 不再依赖 UIScreen 估算——滑块嵌套在卡片内，屏宽估算会偏大导致拖到最右到不了 10 分。
        let clamped = min(max(x - thumbSize / 2, 0), usableWidth)
        let fraction = usableWidth > 0 ? clamped / usableWidth : 0
        let newValue = minValue + (maxValue - minValue) * Double(fraction)
        value = (newValue * 10).rounded() / 10 // 保留 1 位小数

        // 跨过整数时触发轻触感
        let tick = Int(value.rounded(.down))
        if tick != lastTick {
            lastTick = tick
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    // MARK: - Helpers

    private var normalizedProgress: Double {
        (value - minValue) / (maxValue - minValue)
    }

    private var valueText: String {
        value == value.rounded() ? "\(Int(value))" : String(format: "%.1f", value)
    }

    /// 气泡防溢出：靠左/靠右时收拢。
    private func bubbleOffset(thumbX: CGFloat, usable: CGFloat) -> CGFloat {
        let halfBubble: CGFloat = 26
        return min(max(thumbX, halfBubble), max(usable, halfBubble)) - thumbX
    }
}

// MARK: - Preview

#Preview("ScoreSlider") {
    struct PreviewContainer: View {
        @State private var score: Double = 6.5
        var body: some View {
            VStack(spacing: AppSpacing.xxl) {
                ScoreSlider(title: "此刻感受", value: $score, tint: MoodCategory.all[0].color)
                ScoreSlider(title: "专注程度", value: $score, tint: MoodCategory.all[6].color)
            }
            .padding(AppSpacing.screenPadding)
        }
    }
    return PreviewContainer()
        .background(Color.helperBg)
}
