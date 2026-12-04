import Foundation
import SwiftData

/// 日记条目：文本 + 类型（gratitude/reflection/checkin）+ 情绪（MoodCategory id 数组，JSON Data 存储）。
@Model
final class JournalEntry {
    @Attribute(.unique) var id: UUID
    var date: Date
    var text: String
    var type: String          // JournalEntryType.rawValue
    var moodsData: Data       // [String]（MoodCategory.id）

    init(id: UUID = UUID(),
         date: Date,
         text: String,
         type: String,
         moods: [String]) {
        self.id = id
        self.date = date
        self.text = text
        self.type = type
        self.moodsData = (try? JSONEncoder().encode(moods)) ?? Data()
    }

    var moods: [String] {
        get {
            guard !moodsData.isEmpty,
                  let moods = try? JSONDecoder().decode([String].self, from: moodsData)
            else { return [] }
            return moods
        }
        set {
            moodsData = (try? JSONEncoder().encode(newValue)) ?? Data()
        }
    }

    var entryType: JournalEntryType {
        JournalEntryType(rawValue: type) ?? .checkin
    }
}

/// 日记类型标签。
enum JournalEntryType: String, CaseIterable, Identifiable {
    case gratitude
    case reflection
    case checkin

    var id: String { rawValue }

    var label: String {
        switch self {
        case .gratitude: return "Gratitude"
        case .reflection: return "Reflection"
        case .checkin: return "Check-in"
        }
    }

    var colorHex: String {
        switch self {
        case .gratitude: return "F59E0B"
        case .reflection: return "3B82F6"
        case .checkin: return "8B5CF6"
        }
    }
}
