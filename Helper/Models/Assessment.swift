import Foundation

/// 一次完整评估：日期 + 全部分数快照。
/// v1.1.0 起由 SwiftData @Model 迁移为纯 Codable struct，scores 直接存数组。
struct Assessment: Codable, Identifiable {
    var id: UUID
    var date: Date
    var scores: [ScoreEntry]

    struct ScoreEntry: Codable, Hashable {
        let categoryID: String
        let value: Double   // 0...10
    }

    init(id: UUID = UUID(), date: Date, scores: [ScoreEntry]) {
        self.id = id
        self.date = date
        self.scores = scores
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
