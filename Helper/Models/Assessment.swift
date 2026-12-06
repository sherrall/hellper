import Foundation

/// 一次完整评估：日期 + 全部分数快照 + 反思备注。
/// v2 手册数据模型 Wheel{createdAt, scores}；note 字段为反思输入的挂载点（拍板决策：
/// 反思文本挂在最新一条 Assessment 上，无独立列表页；无评估时另有 Reflection 单槽存储兜底）。
struct Assessment: Codable, Identifiable {
    var id: UUID
    var date: Date
    var scores: [ScoreEntry]
    var note: String
    /// v2.1.1：保存评估时冻结的行动步骤快照。
    /// v2.3.0：类型改为 [ActionStep]（与全局任务同构，支持 parentID 子任务树）；
    /// 旧数据（v2.2.x StepSnapshot {title,categoryID,isDone}）解码时 id/createdAt/parentID 自动补默认值。
    var steps: [ActionStep]

    struct ScoreEntry: Codable, Hashable {
        let categoryID: String
        let value: Double   // 1...10（v2.1.1 起滑条值域 1–10）
    }

    init(id: UUID = UUID(), date: Date, scores: [ScoreEntry], note: String = "", steps: [ActionStep] = []) {
        self.id = id
        self.date = date
        self.scores = scores
        self.note = note
        self.steps = steps
    }

    enum CodingKeys: String, CodingKey {
        case id, date, scores, note, steps
    }

    /// 旧数据（v1.x）无 note / steps 字段：缺失时回退空值。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        date = try container.decode(Date.self, forKey: .date)
        scores = try container.decode([ScoreEntry].self, forKey: .scores)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        steps = try container.decodeIfPresent([ActionStep].self, forKey: .steps) ?? []
    }

    // MARK: - Accessors

    /// 平衡度总分 = 全部类别分数的算术平均。
    var balanceScore: Double {
        guard !scores.isEmpty else { return 0 }
        let total = scores.reduce(0) { $0 + $1.value }
        return total / Double(scores.count)
    }

    func score(for categoryID: UUID) -> Double? {
        scores.first { $0.categoryID == categoryID.uuidString }?.value
    }
}

/// 反思单槽存储（拍板决策）：HomeView Save 始终写这里，保证"无评估记录时反思不丢"。
/// 同时镜像写入最新 Assessment.note（若有评估），PDF 报告从 Assessment.note 取。
struct Reflection: Codable {
    var text: String
    var updatedAt: Date

    init(text: String, updatedAt: Date = Date()) {
        self.text = text
        self.updatedAt = updatedAt
    }
}
