import SwiftUI
import UIKit

// MARK: - Hex init

extension UIColor {
    convenience init(hexString: String) {
        var value = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        var rgb: UInt64 = 0
        Scanner(string: value).scanHexInt64(&rgb)
        let r = CGFloat((rgb >> 16) & 0xFF) / 255.0
        let g = CGFloat((rgb >> 8) & 0xFF) / 255.0
        let b = CGFloat(rgb & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}

extension Color {
    /// 从 "RRGGBB" 或 "#RRGGBB" 创建固定颜色。
    init(hex: String) {
        self.init(uiColor: UIColor(hexString: hex))
    }
}

// MARK: - Semantic Tokens（v2 手册配色：accent 珊瑚粉 #F5637B，背景纯白）

extension Color {
    // Primary（珊瑚粉）
    static let helperPrimary = Color(hex: "F5637B")

    // Feedback
    static let helperSuccess = Color(hex: "37D2A4")
    static let helperDanger  = Color(hex: "E5484D")

    // Surfaces（背景纯白）
    static let helperBg          = Color(hex: "FFFFFF")
    static let helperCard        = Color(hex: "FFFFFF")
    static let helperCardPressed = Color(hex: "F5F5F5")
    static let helperSeparator   = Color(hex: "EDEDED")
    static let helperGrid        = Color(hex: "E0E0E0")   // 轮图网格
    static let helperTrack       = Color(hex: "E5E5E5")   // 滑条未填段 / 输入框边框

    // Text
    static let helperTextPrimary   = Color(hex: "1A1A1A")
    static let helperTextSecondary = Color(hex: "9E9E9E")
    static let helperTextTertiary  = Color(hex: "B0B0B0")
}

// MARK: - Spacing / Radius / Shadow Tokens

enum AppSpacing {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 16
    static let l: CGFloat = 20
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    static let screenPadding: CGFloat = 20
}

enum AppRadius {
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let pill: CGFloat = 999
}

enum AppShadow {
    static let cardColor = Color.black.opacity(0.06)
    static let cardRadius: CGFloat = 8
    static let cardY: CGFloat = 2

    static let bubbleColor = Color.black.opacity(0.15)
    static let bubbleRadius: CGFloat = 6
    static let bubbleY: CGFloat = 2
}

// MARK: - Typography Tokens

enum AppFont {
    static func display(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 34, weight: .bold, design: .default)
    }
    /// Onboarding 标题（手册：30pt 两行）。
    static func onboardingTitle(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 30, weight: .bold, design: .default)
    }
    /// App 标题（手册：粗体 20pt）。
    static func appTitle(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 20, weight: .bold, design: .default)
    }
    /// 打分页大标题（手册：28pt 粗体左对齐）。
    static func pageHeading(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 28, weight: .bold, design: .default)
    }
    static func title(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 22, weight: .semibold, design: .default)
    }
    static func heading(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 17, weight: .semibold, design: .default)
    }
    static func body(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 17, weight: .regular, design: .default)
    }
    static func callout(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 15, weight: .regular, design: .default)
    }
    static func caption(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 13, weight: .regular, design: .default)
    }
    static func micro(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 11, weight: .medium, design: .default)
    }
    /// 数字展示（评分、统计）：等宽数字变体。
    static func numeric(_ size: CGFloat = 34) -> Font {
        .system(size: size, weight: .bold, design: .monospaced)
    }
}

// MARK: - Card Style Helper

extension View {
    /// 标准卡片样式：16pt 圆角 + 6% 阴影。
    func helperCardStyle() -> some View {
        self
            .background(Color.helperCard)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.l, style: .continuous))
            .shadow(color: AppShadow.cardColor, radius: AppShadow.cardRadius,
                    x: 0, y: AppShadow.cardY)
    }
}
