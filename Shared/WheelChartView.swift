import SwiftUI

/// 轮图单个扇区的纯数据描述（主界面 / 详情对比 / Widget / PDF 共用）。
struct WheelSector: Identifiable, Hashable {
    let id: String
    let name: String
    let colorHex: String
    let score: Double   // 0...10
}

/// 雷达玫瑰轮图（SwiftUI Canvas 绘制）：
/// - 12 扇区，每扇区 30°，扇区间隙 2°（两侧各 1°）
/// - 半径 = score/10 × maxR，中心留白 15%（内半径 = maxR × 0.15）
/// - 每扇区填类别色，另绘制 25/50/75/100% 参考环
/// - 纯参数化视图，主 App 与 Widget Extension（Shared 目录）均编译
struct WheelChartView: View {
    var sectors: [WheelSector]
    var showGuideRings: Bool = true

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let maxR = min(size.width, size.height) / 2 - 2
            guard maxR > 0 else { return }
            let innerR = maxR * 0.15
            let gapDegrees = 2.0
            let sectorAngle = 360.0 / Double(max(sectors.count, 1))

            if showGuideRings {
                for fraction in [0.25, 0.5, 0.75, 1.0] {
                    let r = innerR + (maxR - innerR) * fraction
                    let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                    context.stroke(
                        Path(ellipseIn: rect),
                        with: .color(Color.helperSeparator),
                        lineWidth: 0.5
                    )
                }
            }

            for (index, sector) in sectors.enumerated() {
                let start = Angle.degrees(
                    Double(index) * sectorAngle - 90 + gapDegrees / 2
                )
                let end = Angle.degrees(
                    Double(index + 1) * sectorAngle - 90 - gapDegrees / 2
                )
                let fraction = min(max(sector.score / 10, 0), 1)
                let outerR = innerR + (maxR - innerR) * fraction
                let path = Self.wedgePath(
                    center: center,
                    innerRadius: innerR,
                    outerRadius: max(outerR, innerR),
                    startAngle: start,
                    endAngle: end
                )
                context.fill(path, with: .color(Color(hex: sector.colorHex)))
            }
        }
        .accessibilityLabel("Wheel of Life")
        .accessibilityValue(accessibilitySummary)
    }

    // MARK: - Geometry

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

    // MARK: - Accessibility

    private var accessibilitySummary: String {
        guard !sectors.isEmpty else { return "No assessment yet" }
        let items = sectors.map { "\($0.name) \($0.score.rounded()) out of 10" }
        return items.joined(separator: ", ")
    }
}
