import Foundation
import os

/// 主 App 与 Widget Extension 之间通过 App Group 容器共享的 JSON 快照。
/// 主 App 负责写入；Widget 只读本文件，扩展内不触碰主 App 数据层。
/// v2.0.0：StepItem 移除 type 字段（goal/habit 区分已删）；类别名为写入时已翻译的显示名。
struct WidgetSnapshot: Codable {
    struct CategoryScore: Codable, Identifiable, Hashable {
        let name: String
        let colorHex: String
        let score: Double

        var id: String { name }
    }

    struct StepItem: Codable, Identifiable, Hashable {
        let id: String
        let title: String
        let categoryName: String
        let categoryColorHex: String

        enum CodingKeys: String, CodingKey {
            case id, title, categoryName, categoryColorHex, type
        }

        init(id: String, title: String, categoryName: String, categoryColorHex: String) {
            self.id = id
            self.title = title
            self.categoryName = categoryName
            self.categoryColorHex = categoryColorHex
        }

        /// 旧快照 JSON 带 type 键：解码时自然忽略。
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(String.self, forKey: .id)
            title = try container.decode(String.self, forKey: .title)
            categoryName = try container.decode(String.self, forKey: .categoryName)
            categoryColorHex = try container.decode(String.self, forKey: .categoryColorHex)
        }
    }

    let generatedAt: Date
    let balanceScore: Double
    let categories: [CategoryScore]
    let todaySteps: [StepItem]

    // MARK: - Storage (App Group)

    static let appGroupID = "group.com.sherrall.helper"
    static let fileName = "widget-snapshot.json"

    private static let logger = Logger(subsystem: "com.sherrall.helper", category: "WidgetSnapshot")
    private static let missingContainerLock = NSLock()
    private static var didLogMissingContainer = false

    /// 缺少 App Group 容器时只告警一次（线程安全）。
    private static func logMissingContainerOnce() {
        missingContainerLock.lock()
        defer { missingContainerLock.unlock() }
        guard !didLogMissingContainer else { return }
        didLogMissingContainer = true
        logger.warning("App Group container unavailable for \(appGroupID, privacy: .public); widget snapshot I/O skipped.")
    }

    /// App Group 容器。无签名环境（本地调试/CI）下返回 nil，
    /// 调用方（save/load）直接短路并告警一次，避免各进程回退到自身 Caches 造成 App/Widget 读写不一致的"假数据"。
    static var containerURL: URL? {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            return url
        }
        logMissingContainerOnce()
        return nil
    }

    static var fileURL: URL? {
        containerURL?.appendingPathComponent(fileName)
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let url = fileURL else {
            logger.warning("Widget snapshot save skipped: no App Group container.")
            return
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(snapshot) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func load() -> WidgetSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else {
            if containerURL == nil {
                logger.warning("Widget snapshot load skipped: no App Group container.")
            }
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    // MARK: - Placeholder（Widget 首次渲染/无快照时使用）

    /// v2 手册分值 [2,10,2,7,4,9,8,10,5,2,3,5]，类别名/色板按手册新配置。
    static let sample = WidgetSnapshot(
        generatedAt: Date(),
        balanceScore: 5.6,   // 手册分值 [2,10,2,7,4,9,8,10,5,2,3,5] 均值 = 67/12 ≈ 5.6
        categories: [
            .init(name: "Health and well-being", colorHex: "F2637A", score: 2),
            .init(name: "Knowledge", colorHex: "FFA65C", score: 10),
            .init(name: "Emotional balance", colorHex: "FFB75E", score: 2),
            .init(name: "Career and work", colorHex: "FFDE4D", score: 7),
            .init(name: "Social contribution", colorHex: "E6E84F", score: 4),
            .init(name: "Finances", colorHex: "B8E790", score: 9),
            .init(name: "Friendship and family", colorHex: "37D2A4", score: 8),
            .init(name: "Affection and love", colorHex: "54E1DE", score: 10),
            .init(name: "Social life", colorHex: "2FC6D4", score: 5),
            .init(name: "Hobbies and fun", colorHex: "8B7FD4", score: 2),
            .init(name: "Achievement and happiness", colorHex: "B549C4", score: 3),
            .init(name: "Spirituality", colorHex: "F58FA8", score: 5)
        ],
        todaySteps: [
            .init(id: "sample-1", title: "Go for a 20-min walk", categoryName: "Health and well-being", categoryColorHex: "F2637A"),
            .init(id: "sample-2", title: "Read 20 pages", categoryName: "Knowledge", categoryColorHex: "FFA65C"),
            .init(id: "sample-3", title: "Update LinkedIn profile", categoryName: "Career and work", categoryColorHex: "FFDE4D")
        ]
    )
}
