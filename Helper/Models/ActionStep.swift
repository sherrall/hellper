import Foundation

/// 行动步骤（v2 手册对齐）：任务只有 {id, title, categoryID, isDone}。
/// 手册没有 goal/habit 类型区分与连续打卡，全部移除。
/// v2.3.0：加 parentID 支持无限层级子任务（子任务还有子任务）；数组顺序即展示顺序（可手动重排）。
struct ActionStep: Codable, Identifiable {
    var id: UUID
    var title: String
    var categoryID: String       // 关联 Category.id.uuidString；类别删除后级联清理
    var isDone: Bool
    var createdAt: Date
    /// 父任务 id（nil = 顶级任务）。父任务删除时级联删除全部子孙。
    var parentID: UUID?

    init(id: UUID = UUID(),
         title: String,
         categoryID: String,
         isDone: Bool = false,
         createdAt: Date = Date(),
         parentID: UUID? = nil) {
        self.id = id
        self.title = title
        self.categoryID = categoryID
        self.isDone = isDone
        self.createdAt = createdAt
        self.parentID = parentID
    }

    // MARK: - 旧数据兼容

    /// v1.x 数据的 type 为 "goal"/"habit"、完成标记为 isCompleted（habit 存 doneDates）。
    /// 新 struct 只保留布尔完成态：优先读 isDone，缺失时回退 isCompleted；
    /// 旧 habit 的 doneDates 已无业务含义，丢弃（多余字段自然忽略）。
    enum CodingKeys: String, CodingKey {
        case id, title, categoryID, isDone, isCompleted, createdAt, type, doneDates, parentID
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
        // v2.2.x 评估快照（StepSnapshot）与 v2.2.x 任务均无 parentID：缺失回退 nil（顶级）
        parentID = try container.decodeIfPresent(UUID.self, forKey: .parentID)
    }

    /// 编码只写当前 schema 字段，旧字段（type / doneDates）不再落盘。
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(categoryID, forKey: .categoryID)
        try container.encode(isDone, forKey: .isDone)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(parentID, forKey: .parentID)
    }
}
