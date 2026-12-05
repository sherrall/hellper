import SwiftUI

/// 打分滑条（v2 手册页面 C 规格）：
/// - 轨道 3pt 细线：已填段 = 类别色，未填段 #E5E5E5
/// - 滑块 20pt：白心 + 类别色描边
/// - 数值取整 1–10（整数步进），v2.1.1 起值域统一 1...10：thumb 位置、拖动换算、
///   刻度数字全部采用 (value-1)/9 映射，点击刻度 n 即得 n（修复 v2.1.0 错位）
struct ScoreSlider: View {
    @Binding var value: Double
    var tint: Color = .helperPrimary

    @State private var isDragging = false
    /// 轨道实际可用拖动宽度（由 GeometryReader 实测，= 轨道宽度 - 拇指直径）。
    @State private var usableWidth: CGFloat = 0

    @ScaledMetric(relativeTo: .body) private var thumbSize: CGFloat = 20

    private let minValue: Double = 1
    private let maxValue: Double = 10

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            scaleNumbers

            GeometryReader { geo in
                let width = geo.size.width
                let usable = max(width - thumbSize, 1)
                let fraction = normalizedProgress
                let thumbX = usable * fraction

                ZStack(alignment: .leading) {
                    // 未填段
                    Capsule()
                        .fill(Color.helperTrack)
                        .frame(height: 3)

                    // 已填段
                    Capsule()
                        .fill(tint)
                        .frame(width: max(thumbSize * fraction, 3), height: 3)

                    // 滑块：白心 + 类别色描边
                    Circle()
                        .fill(Color.white)
                        .overlay(Circle().strokeBorder(tint, lineWidth: 2))
                        .frame(width: thumbSize, height: thumbSize)
                        .shadow(color: AppShadow.cardColor, radius: 3, y: 1)
                        .scaleEffect(isDragging ? 1.15 : 1)
                        .offset(x: thumbX)
                        .animation(.spring(response: 0.25, dampingFraction: 0.8),
                                   value: isDragging)
                }
                .frame(width: width, height: geo.size.height, alignment: .center)
            }
            .frame(height: 44)   // 触达热区 ≥44pt
            .contentShape(Rectangle())
            .gesture(dragGesture)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { usableWidth = geo.size.width - thumbSize }
                        .onChange(of: geo.size.width) { newWidth in
                            usableWidth = newWidth - thumbSize
                        }
                }
            )

            endpointLabels
        }
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int(value)) of \(Int(maxValue))")        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(maxValue, value + 1)
            case .decrement: value = max(minValue, value - 1)
            @unknown default: break
            }
        }
    }

    // MARK: - Subviews

    /// 刻度数字 1–10（12pt 灰），与轨道横向对齐。
    private var scaleNumbers: some View {
        GeometryReader { geo in
            let usable = max(geo.size.width - thumbSize, 1)
            ForEach(1...10, id: \.self) { number in
                Text("\(number)")
                    .font(AppFont.micro(12))
                    .foregroundStyle(Color.helperTextSecondary)
                    .monospacedDigit()
                    .position(
                        x: thumbSize / 2 + usable * (CGFloat(number) - 1) / 9,
                        y: geo.size.height / 2
                    )
            }
        }
        .frame(height: 16)
    }

    /// 端点标签：左 "Not satisfied"，右 "Very satisfied"（11pt 灰）。
    private var endpointLabels: some View {
        HStack {
            Text(L10n.shared.t("Not satisfied"))
                .font(AppFont.micro(11))
                .foregroundStyle(Color.helperTextSecondary)
            Spacer()
            Text(L10n.shared.t("Very satisfied"))
                .font(AppFont.micro(11))
                .foregroundStyle(Color.helperTextSecondary)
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
        // 可用宽度来自 GeometryReader 实测（background GeometryReader 回写 usableWidth）
        // v2.1.1：/9 映射与刻度数字 (n-1)/9 摆放完全一致，点击刻度 n → 值恰好 n
        let clamped = min(max(x - thumbSize / 2, 0), usableWidth)
        let fraction = usableWidth > 0 ? clamped / usableWidth : 0
        let raw = minValue + (maxValue - minValue) * Double(fraction)
        let rounded = min(max(raw.rounded(), minValue), maxValue)   // 整数步进 1...10
        if Int(rounded) != Int(value) {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        value = rounded
    }

    private var normalizedProgress: Double {
        (value - minValue) / (maxValue - minValue)
    }
}
