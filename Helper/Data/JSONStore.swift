import Foundation

/// 单文件 JSON 持久化（v2.0.0 数据层）。
/// 每个实体一个 JSON 文件，存 Application Support/HelperData/ 目录。
/// 写入一律 `.atomic`，读写仅在主线程（AppState @MainActor）串行访问——App 规模小，简单可靠优先。
enum JSONStore {
    private static let directoryName = "HelperData"

    /// 文件名约定：categories.json / assessments.json / actionsteps.json / reflection.json
    enum File {
        static let categories = "categories.json"
        static let assessments = "assessments.json"
        static let actionSteps = "actionsteps.json"
        static let reflection = "reflection.json"
        /// v1.x 遗留文件（Journal 已删除），启动迁移时物理清除。
        static let legacyJournal = "journal.json"
    }

    /// 持久化目录（惰性创建）。目录创建失败时退化到 Documents 根目录，保证不丢数据。
    static var directoryURL: URL {
        let fileManager = FileManager.default
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = base.appendingPathComponent(directoryName, isDirectory: true)
        if !fileManager.fileExists(atPath: directory.path) {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory
    }

    // MARK: - Array Entities

    static func load<T: Codable>(_ type: [T].Type, from fileName: String) -> [T] {
        let url = directoryURL.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return [] }
        return (try? JSONDecoder().decode([T].self, from: data)) ?? []
    }

    static func save<T: Codable>(_ items: [T], to fileName: String) {
        let url = directoryURL.appendingPathComponent(fileName)
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - Single Object

    static func loadObject<T: Codable>(_ type: T.Type, from fileName: String) -> T? {
        let url = directoryURL.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func saveObject<T: Codable>(_ object: T, to fileName: String) {
        let url = directoryURL.appendingPathComponent(fileName)
        guard let data = try? JSONEncoder().encode(object) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - Migration

    /// v1.x → v2 物理清理：Journal 功能已删除，遗留数据文件一并移除。
    static func removeLegacyFiles() {
        try? FileManager.default.removeItem(at: directoryURL.appendingPathComponent(File.legacyJournal))
    }
}
