import Foundation

/// 首次启动种子数据与通用色板。
enum SeedData {
    struct SeedCategory {
        let name: String
        let colorHex: String
    }

    /// 12 个默认类别，色板取自 Theme.swift 的 12 类别色（MoodCategory.all 的 light 值）。
    static let categories: [SeedCategory] = [
        SeedCategory(name: "Health and well-being", colorHex: "22C55E"),
        SeedCategory(name: "Knowledge", colorHex: "3B82F6"),
        SeedCategory(name: "Emotional balance", colorHex: "8B5CF6"),
        SeedCategory(name: "Career and work", colorHex: "0EA5E9"),
        SeedCategory(name: "Social contribution", colorHex: "14B8A6"),
        SeedCategory(name: "Finances", colorHex: "F59E0B"),
        SeedCategory(name: "Friendship and family", colorHex: "EC4899"),
        SeedCategory(name: "Affection and love", colorHex: "EF4444"),
        SeedCategory(name: "Social life", colorHex: "F97316"),
        SeedCategory(name: "Hobbies and fun", colorHex: "6366F1"),
        SeedCategory(name: "Achievement and happiness", colorHex: "78716C"),
        SeedCategory(name: "Spirituality", colorHex: "64748B")
    ]

    /// 自定义类别可选颜色（与默认类别同源色板）。
    static let palette: [String] = [
        "F59E0B", "14B8A6", "3B82F6", "8B5CF6",
        "EF4444", "64748B", "0EA5E9", "EC4899",
        "22C55E", "6366F1", "F97316", "78716C"
    ]
}
