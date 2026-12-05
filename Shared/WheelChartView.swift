import SwiftUI

/// 轮图单个扇区的纯数据描述（主界面 / 详情 / Widget / PDF 共用）。
struct WheelSector: Identifiable, Hashable {
    let id: String
    let name: String
    let colorHex: String
    let score: Double   // 0...10
}

/// 生命之轮轮图（SwiftUI Canvas 绘制，v2 手册精确规格）：
/// - 扇区从 12 点方向顺时针排列，顺序 = sortIndex
/// - 外半径 = score/10 × R；中心留白 8pt（内半径 8pt）
/// - 填充 = 类别色 opacity 0.75；扇区留白 2°（两侧各 1°）
/// - 背景网格 = 5 圈同心十二边形 + 12 条放射线（#E0E0E0，1px）
/// - 分数 0 不可见、10 触外圈
/// - 主 App 内点击扇区弹出气泡（类别名 + 分数，白底圆角 8pt 阴影，自动消失）
/// - 纯参数化视图，主 App 与 Widget Extension（Shared 目录）均编译
struct WheelChartView: View {
    var sectors: [WheelSector]
    /// 是否绘制背景网格（Widget 缩略图关闭）。
    var showGrid: Bool = true
    /// 是否响应点击弹出分数气泡（Widget 内关闭）。
    var isInteractive: Bool = true

    /// 扇区角度步长：360 / 扇区数（默认 12 类别 → 30°）。
    private var sectorAngle: Double { 360.0 / Double(max(sectors.count, 1)) }

    @State private var tappedIndex: Int?

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let maxR = size / 2 - 2
            let innerR: CGFloat = 8

            ZStack {
                Canvas { context, _ in
                    if showGrid {
                        drawGrid(context: context, center: center, maxR: maxR)
                    }
                    for (index, sector) in sectors.enumerated() {
                        guard sector.score > 0 else { continue }   // 分数 0 不可见
                        let fraction = min(max(sector.score / 10, 0), 1)
                        let outerR = maxR * CGFloat(fraction)
                        guard outerR > innerR else { continue }
                        let start = angle(forIndex: index, isStart: true)
                        let end = angle(forIndex: index, isStart: false)
                        let path = Self.wedgePath(
                            center: center,
                            innerRadius: innerR,
                            outerRadius: outerR,
                            startAngle: start,
                            endAngle: end
                        )
                        context.fill(
                            path,
                            with: .color(Color(hex: sector.colorHex).opacity(0.75))
                        )
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)

                if isInteractive, let index = tappedIndex, sectors.indices.contains(index) {
                    scoreBubble(for: sectors[index], center: center, maxR: maxR)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                isInteractive
                    ? DragGesture(minimumDistance: 0).onEnded { g in
                        handleTap(location: g.location, center: center, maxR: maxR, innerR: innerR)
                    }
                    : nil
            )
        }
        .accessibilityLabel("Wheel of Life")
        .accessibilityValue(accessibilitySummary)
    }

    // MARK: - Geometry

    /// 扇区边界角度：index 0 起于 12 点方向（-90°），顺时针推进。
    private func angle(forIndex index: Int, isStart: Bool) -> Angle {
        let base = Double(index) * sectorAngle - 90
        let degrees = isStart ? base + 1 : base + sectorAngle - 1   // 2° 留白，两侧各 1°
        return Angle.degrees(degrees)
    }

    /// 扇环楔形：内弧（start→end）+ 外弧（end→start）围合。
    private static func wedgePath(center: CGPoint,
                                  innerRadius: CGFloat,
                                  outerRadius: CGFloat,
                                  startAngle: Angle,
                                  endAngle: Angle) -> Path {
        var path = Path()
        path.move(to: polarPoint(center: center, radius: innerRadius, angle: startAngle))
        path.addArc(
            center: center,
            radius: innerRadius,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: false
        )
        path.addLine(to: polarPoint(center: center, radius: outerRadius, angle: endAngle))
        path.addArc(
            center: center,
            radius: outerRadius,
            startAngle: endAngle,
            endAngle: startAngle,
            clockwise: true
        )
        path.closeSubpath()
        return path
    }

    private static func polarPoint(center: CGPoint, radius: CGFloat, angle: Angle) -> CGPoint {
        let radians = angle.radians
        return CGPoint(
            x: center.x + radius * CGFloat(cos(radians)),
            y: center.y + radius * CGFloat(sin(radians))
        )
    }

    /// 背景网格：5 圈同心十二边形（顶点对齐扇区边界）+ 12 条放射线。
    private func drawGrid(context: GraphicsContext, center: CGPoint, maxR: CGFloat) {
        let innerR: CGFloat = 8
        let vertices = max(sectors.count, 3)

        for ring in 1...5 {
            let r = innerR + (maxR - innerR) * CGFloat(ring) / 5
            var polygon = Path()
            for k in 0...vertices {
                let angle = Angle.degrees(Double(k % vertices) / Double(vertices) * 360 - 90)
                let point = Self.polarPoint(center: center, radius: r, angle: angle)
                if k == 0 {
                    polygon.move(to: point)
                } else {
                    polygon.addLine(to: point)
                }
            }
            polygon.closeSubpath()
            context.stroke(polygon, with: .color(Color.helperGrid), lineWidth: 1)
        }

        for k in 0..<vertices {
            let angle = Angle.degrees(Double(k) / Double(vertices) * 360 - 90)
            var line = Path()
            line.move(to: Self.polarPoint(center: center, radius: innerR, angle: angle))
            line.addLine(to: Self.polarPoint(center: center, radius: maxR, angle: angle))
            context.stroke(line, with: .color(Color.helperGrid), lineWidth: 1)
        }
    }

    // MARK: - Tap & Bubble

    /// 点击坐标 → 极角 → 扇区序号；半径落在中心留白内不响应。
    private func handleTap(location: CGPoint, center: CGPoint, maxR: CGFloat, innerR: CGFloat) {
        let dx = location.x - center.x
        let dy = location.y - center.y
        let distance = sqrt(dx * dx + dy * dy)
        guard distance > innerR, distance <= maxR else {
            tappedIndex = nil
            return
        }
        // atan2 结果：0 = 3 点方向；12 点方向 = -90°，故 +90 校正到「12 点起顺时针」。
        var degrees = (atan2(dy, dx) * 180 / .pi) + 90
        if degrees < 0 { degrees += 360 }
        let index = Int(degrees / sectorAngle) % max(sectors.count, 1)
        tappedIndex = index

        // 气泡自动消失
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [self] in
            if tappedIndex == index { tappedIndex = nil }
        }
    }

    /// 分数气泡：白底圆角 8pt 阴影，定位在扇区中线上、外半径处，防溢出收拢。
    @ViewBuilder
    private func scoreBubble(for sector: WheelSector, center: CGPoint, maxR: CGFloat) -> some View {
        let index = sectors.firstIndex(where: { $0.id == sector.id }) ?? 0
        let midDegrees = Double(index) * sectorAngle - 90 + sectorAngle / 2
        let midAngle = Angle.degrees(midDegrees)
        let anchor = Self.polarPoint(center: center, radius: maxR * 0.72, angle: midAngle)

        Text("\(sector.name)  \(formatScore(sector.score))")
            .font(AppFont.caption(12).weight(.semibold))
            .foregroundStyle(Color.helperTextPrimary)
            .padding(.horizontal, AppSpacing.m)
            .padding(.vertical, AppSpacing.s)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: AppShadow.bubbleColor, radius: AppShadow.bubbleRadius,
                    x: 0, y: AppShadow.bubbleY)
            .fixedSize()
            .offset(
                x: clampBubbleOffset(anchor.x - center.x, halfWidth: geoWidth(for: center) / 2),
                y: clampBubbleOffset(anchor.y - center.y, halfWidth: geoHeight(for: center) / 2)
            )
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
            .animation(.easeOut(duration: 0.15), value: tappedIndex)
    }

    private func geoWidth(for center: CGPoint) -> CGFloat { center.x * 2 }
    private func geoHeight(for center: CGPoint) -> CGFloat { center.y * 2 }

    /// 气泡中心相对 offset 的防溢出收拢。
    private func clampBubbleOffset(_ value: CGFloat, halfWidth: CGFloat) -> CGFloat {
        let limit = max(halfWidth - 60, 0)
        return min(max(value, -limit), limit)
    }

    private func formatScore(_ score: Double) -> String {
        score == score.rounded() ? "\(Int(score))" : String(format: "%.1f", score)
    }

    // MARK: - Accessibility

    private var accessibilitySummary: String {
        guard !sectors.isEmpty else { return "No assessment yet" }
        let items = sectors.map { "\($0.name) \($0.score.rounded()) out of 10" }
        return items.joined(separator: ", ")
    }
}
