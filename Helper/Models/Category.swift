import Foundation

/// 生活类别（轮图扇区）。12 个默认类别首次启动种子写入，用户可增删改排序。
/// v2 手册数据模型 Category{name, colorHex, order, isCustom}——isArchived 已移除
/// （旧 JSON 中的 isArchived 键在解码时自然忽略，存档类别恢复为可见）。
struct Category: Codable, Identifiable {
    var id: UUID
    var name: String
    var colorHex: String
    var sortIndex: Int
    var isCustom: Bool

    init(id: UUID = UUID(),
         name: String,
         colorHex: String,
         sortIndex: Int,
         isCustom: Bool = false) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortIndex = sortIndex
        self.isCustom = isCustom
    }
}
