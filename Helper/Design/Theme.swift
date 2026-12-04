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

    /// Light / Dark 双轨动态色。
    static func dynamic(light: String, dark: String) -> Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(hexString: dark)
                : UIColor(hexString: light)
        })
    }
}

// MARK: - Semantic Tokens

extension Color {
    // Primary
    static let helperPrimary = Color.dynamic(light: "2563EB", dark: "60A5FA")
    static let helperPrimaryPressed = Color.dynamic(light: "1D4ED8", dark: "3B82F6")

    // Feedback
    static let helperSuccess = Color.dynamic(light: "16A34A", dark: "4ADE80")
    static let helperWarning = Color.dynamic(light: "D97706", dark: "FBBF24")
    static let helperDanger  = Color.dynamic(light: "DC2626", dark: "F87171")

    // Surfaces
    static let helperBg          = Color.dynamic(light: "F7F8FA", dark: "0E1116")
    static let helperCard        = Color.dynamic(light: "FFFFFF", dark: "1A1F27")
    static let helperCardPressed = Color.dynamic(light: "F1F3F7", dark: "232936")
    static let helperSeparator   = Color.dynamic(light: "E5E8EE", dark: "2A3140")

    // Text
    static let helperTextPrimary   = Color.dynamic(light: "1A1F27", dark: "F2F4F8")
    static let helperTextSecondary = Color.dynamic(light: "5B6472", dark: "A8B0BC")
    static let helperTextTertiary  = Color.dynamic(light: "8A92A0", dark: "6B7480")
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

    static let floatingColor = Color.black.opacity(0.12)
    static let floatingRadius: CGFloat = 16
    static let floatingY: CGFloat = 6
}

// MARK: - Typography Tokens

enum AppFont {
    static func display(_ size: CGFloat? = nil) -> Font {
        .system(size: size ?? 34, weight: .bold, design: .default)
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

// MARK: - Mood Category Palette (12)

struct MoodCategory: Identifiable, Hashable {
    let id: String
    let name: String
    let symbol: String          // SF Symbol 名称
    let color: Color            // 主色：图标 / 图表 / 描边 / 滑块轨道
    let chipColor: Color        // 芯片色：小字白字底色（对比度均 ≥4.5:1）

    init(id: String, name: String, symbol: String,
         light: String, chip: String, dark: String) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.color = Color.dynamic(light: light, dark: dark)
        self.chipColor = Color(hex: chip)
    }
}

extension MoodCategory {
    static let all: [MoodCategory] = [
        MoodCategory(id: "happy",    name: "快乐", symbol: "face.smiling",  light: "F59E0B", chip: "B45309", dark: "FBBF24"),
        MoodCategory(id: "calm",     name: "平静", symbol: "leaf",          light: "14B8A6", chip: "0F766E", dark: "2DD4BF"),
        MoodCategory(id: "sad",      name: "悲伤", symbol: "cloud.rain",    light: "3B82F6", chip: "1D4ED8", dark: "93C5FD"),
        MoodCategory(id: "anxious",  name: "焦虑", symbol: "bolt.heart",    light: "8B5CF6", chip: "6D28D9", dark: "A78BFA"),
        MoodCategory(id: "angry",    name: "愤怒", symbol: "flame",         light: "EF4444", chip: "B91C1C", dark: "FCA5A5"),
        MoodCategory(id: "tired",    name: "疲惫", symbol: "moon.zzz",      light: "64748B", chip: "334155", dark: "94A3B8"),
        MoodCategory(id: "focus",    name: "专注", symbol: "target",        light: "0EA5E9", chip: "0369A1", dark: "38BDF8"),
        MoodCategory(id: "social",   name: "社交", symbol: "person.2",      light: "EC4899", chip: "BE185D", dark: "F472B6"),
        MoodCategory(id: "exercise", name: "运动", symbol: "figure.run",    light: "22C55E", chip: "15803D", dark: "4ADE80"),
        MoodCategory(id: "sleep",    name: "睡眠", symbol: "bed.double",    light: "6366F1", chip: "4338CA", dark: "818CF8"),
        MoodCategory(id: "diet",     name: "饮食", symbol: "fork.knife",    light: "F97316", chip: "C2410C", dark: "FB923C"),
        MoodCategory(id: "work",     name: "工作", symbol: "briefcase",     light: "78716C", chip: "57534E", dark: "A8A29E")
    ]

    static func category(for id: String) -> MoodCategory? {
        all.first { $0.id == id }
    }
}

// MARK: - Card Style Helper

extension View {
    /// 标准卡片样式：16pt 圆角 + 6% 阴影（Light）；Dark 下由背景层次承担，无需分支。
    func helperCardStyle() -> some View {
        self
            .background(Color.helperCard)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.l, style: .continuous))
            .shadow(color: AppShadow.cardColor, radius: AppShadow.cardRadius,
                    x: 0, y: AppShadow.cardY)
    }
}
