import Foundation

/// 首次启动种子数据与通用色板（v2 手册配色：12 类别色板按序）。
enum SeedData {
    struct SeedCategory {
        let name: String
        let colorHex: String
    }

    /// 12 个默认类别。数据层始终存英文原名；显示层经 L10n 按语言翻译
    /// （name 命中默认英文名才翻译，用户改名后显示用户名）。
    static let categories: [SeedCategory] = [
        SeedCategory(name: "Health and well-being", colorHex: "F2637A"),
        SeedCategory(name: "Knowledge", colorHex: "FFA65C"),
        SeedCategory(name: "Emotional balance", colorHex: "FFB75E"),
        SeedCategory(name: "Career and work", colorHex: "FFDE4D"),
        SeedCategory(name: "Social contribution", colorHex: "E6E84F"),
        SeedCategory(name: "Finances", colorHex: "B8E790"),
        SeedCategory(name: "Friendship and family", colorHex: "37D2A4"),
        SeedCategory(name: "Affection and love", colorHex: "54E1DE"),
        SeedCategory(name: "Social life", colorHex: "2FC6D4"),
        SeedCategory(name: "Hobbies and fun", colorHex: "8B7FD4"),
        SeedCategory(name: "Achievement and happiness", colorHex: "B549C4"),
        SeedCategory(name: "Spirituality", colorHex: "F58FA8")
    ]

    /// 自定义类别 / 类别详情页可选颜色（与默认类别同源色板，按手册顺序）。
    static let palette: [String] = [
        "F2637A", "FFA65C", "FFB75E", "FFDE4D",
        "E6E84F", "B8E790", "37D2A4", "54E1DE",
        "2FC6D4", "8B7FD4", "B549C4", "F58FA8"
    ]

    /// v1.x 旧默认色板（用于一次性颜色迁移：默认类别名命中且颜色仍为旧值时换新色板）。
    static let legacyPalette: [String] = [
        "22C55E", "3B82F6", "8B5CF6", "0EA5E9",
        "14B8A6", "F59E0B", "EC4899", "EF4444",
        "F97316", "6366F1", "78716C", "64748B"
    ]
}
