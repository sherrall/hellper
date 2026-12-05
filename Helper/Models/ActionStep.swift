import Foundation

/// 行动步骤（v2 手册对齐）：任务只有 {id, title, categoryID, isDone}。
/// 手册没有 goal/habit 类型区分与连续打卡，全部移除。
struct ActionStep: Codable, Identifiable {
    var id: UUID
    var title: String
    var categoryID: String       // 关联 Category.id.uuidString；类别删除后级联清理
    var isDone: Bool
    var createdAt: Date

    init(id: UUID = UUID(),
         title: String,
         categoryID: String,
         isDone: Bool = false,
         createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.categoryID = categoryID
        self.isDone = isDone
        self.createdAt = createdAt
    }

    // MARK: - 旧数据兼容

    /// v1.x 数据的 type 为 "goal"/"habit"、完成标记为 isCompleted（habit 存 doneDates）。
    /// 新 struct 只保留布尔完成态：优先读 isDone，缺失时回退 isCompleted；
    /// 旧 habit 的 doneDates 已无业务含义，丢弃（多余字段自然忽略）。
    enum CodingKeys: String, CodingKey {
        case id, title, categoryID, isDone, isCompleted, createdAt, type, doneDates
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try container.decode(String.self, forKey: .title)
        categoryID = try container.decode(String.self, forKey: .categoryID)
        isDone = try container.decodeIfPresent(Bool.self, forKey: .isDone)
            ?? container.decodeIfPresent(Bool.self, forKey: .isCompleted)
            ?? false
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }

    /// 编码只写新 schema 四字段，旧字段（type / doneDates）不再落盘。
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(categoryID, forKey: .categoryID)
        try container.encode(isDone, forKey: .isDone)
        try container.encode(createdAt, forKey: .createdAt)
    }
}
