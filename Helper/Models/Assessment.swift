import Foundation
import SwiftData

/// 一次完整评估：日期 + 全部分数快照。
/// 分数以 JSON Data 存储（[ScoreEntry]），避免 SwiftData 数组关系查询坑。
@Model
final class Assessment {
    @Attribute(.unique) var id: UUID
    var date: Date
    var scoresData: Data

    // 解码缓存：scoresData 不变时不重复 JSONDecoder（HistoryView 列表滚动高频读取）
    @Transient private var cachedScores: [ScoreEntry]? = nil
    @Transient private var cachedBalanceScore: Double? = nil

    struct ScoreEntry: Codable, Hashable {
        let categoryID: String
        let value: Double   // 0...10
    }

    init(id: UUID = UUID(), date: Date, scores: [ScoreEntry]) {
        self.id = id
        self.date = date
        let encoder = JSONEncoder()
        self.scoresData = (try? encoder.encode(scores)) ?? Data()
    }

    // MARK: - Scores Accessors

    var scores: [ScoreEntry] {
        get {
            if let cachedScores { return cachedScores }
            guard !scoresData.isEmpty,
                  let entries = try? JSONDecoder().decode([ScoreEntry].self, from: scoresData)
            else { return [] }
            cachedScores = entries
            return entries
        }
        set {
            scoresData = (try? JSONEncoder().encode(newValue)) ?? Data()
            cachedScores = newValue
            cachedBalanceScore = nil // scores 变更时使平衡度缓存失效
        }
    }

    /// 平衡度总分 = 全部类别分数的算术平均（带缓存，scores 变更时失效）。
    var balanceScore: Double {
        if let cachedBalanceScore { return cachedBalanceScore }
        let entries = scores
        guard !entries.isEmpty else { return 0 }
        let total = entries.reduce(0) { $0 + $1.value }
        let computed = total / Double(entries.count)
        cachedBalanceScore = computed
        return computed
    }

    func score(for categoryID: UUID) -> Double? {
        scores.first { $0.categoryID == categoryID.uuidString }?.value
    }
}
