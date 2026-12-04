import Foundation
import os

/// 主 App 与 Widget Extension 之间通过 App Group 容器共享的 JSON 快照。
/// 主 App 负责写入；Widget 只读本文件，扩展内不触碰 SwiftData。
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
        let type: String   // "goal" | "habit"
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

    static let sample = WidgetSnapshot(
        generatedAt: Date(),
        balanceScore: 6.4,
        categories: [
            .init(name: "Health and well-being", colorHex: "22C55E", score: 7),
            .init(name: "Knowledge", colorHex: "3B82F6", score: 6),
            .init(name: "Emotional balance", colorHex: "8B5CF6", score: 5),
            .init(name: "Career and work", colorHex: "0EA5E9", score: 8),
            .init(name: "Social contribution", colorHex: "14B8A6", score: 4),
            .init(name: "Finances", colorHex: "F59E0B", score: 6),
            .init(name: "Friendship and family", colorHex: "EC4899", score: 7),
            .init(name: "Affection and love", colorHex: "EF4444", score: 5),
            .init(name: "Social life", colorHex: "F97316", score: 6),
            .init(name: "Hobbies and fun", colorHex: "6366F1", score: 5),
            .init(name: "Achievement and happiness", colorHex: "78716C", score: 7),
            .init(name: "Spirituality", colorHex: "64748B", score: 6)
        ],
        todaySteps: [
            .init(id: "sample-1", title: "Walk 30 minutes", categoryName: "Health and well-being", categoryColorHex: "22C55E", type: "habit"),
            .init(id: "sample-2", title: "Read 20 pages", categoryName: "Knowledge", categoryColorHex: "3B82F6", type: "habit"),
            .init(id: "sample-3", title: "Finish quarterly plan", categoryName: "Career and work", categoryColorHex: "0EA5E9", type: "goal")
        ]
    )
}
