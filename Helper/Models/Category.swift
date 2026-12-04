import Foundation
import SwiftData

/// 生活类别（轮图扇区）。12 个默认类别首次启动种子写入，用户可增删改排序。
@Model
final class Category {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorHex: String
    var sortIndex: Int
    var isCustom: Bool
    var isArchived: Bool

    init(id: UUID = UUID(),
         name: String,
         colorHex: String,
         sortIndex: Int,
         isCustom: Bool = false,
         isArchived: Bool = false) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortIndex = sortIndex
        self.isCustom = isCustom
        self.isArchived = isArchived
    }
}
