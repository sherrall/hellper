import Foundation

/// 行动步骤。type = goal（一次性目标，勾选完成）/ habit（每日打卡，记录连续天数）。
/// habit 完成日期直接存字符串数组（["yyyy-MM-dd", ...]），数据量小、可靠性优先。
/// v1.1.0 起由 SwiftData @Model 迁移为纯 Codable struct。
struct ActionStep: Codable, Identifiable {
    var id: UUID
    var title: String
    var categoryID: String       // 关联 Category.id.uuidString；类别删除后级联清理
    var type: String             // StepType.rawValue
    var isCompleted: Bool        // 仅 goal 使用
    var doneDates: [String]      // 仅 habit 使用
    var createdAt: Date

    enum StepType: String, CaseIterable, Identifiable {
        case goal
        case habit

        var id: String { rawValue }

        var label: String {
            switch self {
            case .goal: return "Goal"
            case .habit: return "Habit"
            }
        }
    }

    init(id: UUID = UUID(),
         title: String,
         categoryID: String,
         type: String,
         isCompleted: Bool = false,
         createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.categoryID = categoryID
        self.type = type
        self.isCompleted = isCompleted
        self.doneDates = []
        self.createdAt = createdAt
    }

    // MARK: - Type Helpers

    var stepType: StepType {
        StepType(rawValue: type) ?? .goal
    }

    // MARK: - Habit Done Dates

    private static let dayKeyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        return formatter
    }()

    static func dayKey(_ date: Date) -> String {
        dayKeyFormatter.string(from: date)
    }

    func isDone(on date: Date) -> Bool {
        doneDates.contains(Self.dayKey(date))
    }

    mutating func toggleDone(on date: Date) {
        let key = Self.dayKey(date)
        if doneDates.contains(key) {
            doneDates.removeAll { $0 == key }
        } else {
            doneDates.append(key)
        }
    }

    /// 连续打卡天数：从今天（若今天未打卡则从昨天）往前连续计数。
    var currentStreak: Int {
        let done = Set(doneDates)
        guard !done.isEmpty else { return 0 }
        let calendar = Calendar.current
        var day = calendar.startOfDay(for: Date())
        if !done.contains(Self.dayKey(day)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var streak = 0
        while done.contains(Self.dayKey(day)) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }
}
