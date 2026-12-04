import Foundation
import WidgetKit

/// 全局应用状态单例：持有内存数据数组（经 JSONStore 持久化），负责种子写入、
/// Widget 快照刷新与类别级联删除。v1.1.0 起由 SwiftData + @Observable 迁移为
/// ObservableObject + @Published（iOS 16 兼容），对外 API 形状保持不变。
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published private(set) var categories: [Category]      // 按 sortIndex 升序
    @Published private(set) var assessments: [Assessment]   // 按 date 倒序（最新在前）
    @Published private(set) var actionSteps: [ActionStep]   // 按 createdAt 倒序
    @Published private(set) var journalEntries: [JournalEntry] // 按 date 倒序

    private init() {
        let storedCategories = JSONStore.load([Category].self, from: JSONStore.File.categories)
        let storedAssessments = JSONStore.load([Assessment].self, from: JSONStore.File.assessments)
        let storedSteps = JSONStore.load([ActionStep].self, from: JSONStore.File.actionSteps)
        let storedEntries = JSONStore.load([JournalEntry].self, from: JSONStore.File.journal)

        // ID 去重（防御重复 ID 的异常数据，保留首次出现）。
        self.categories = Self.deduplicatedByID(storedCategories) { $0.id }.sorted { $0.sortIndex < $1.sortIndex }
        self.assessments = Self.deduplicatedByID(storedAssessments) { $0.id }.sorted { $0.date > $1.date }
        self.actionSteps = Self.deduplicatedByID(storedSteps) { $0.id }.sorted { $0.createdAt > $1.createdAt }
        self.journalEntries = Self.deduplicatedByID(storedEntries) { $0.id }.sorted { $0.date > $1.date }
    }

    private static func deduplicatedByID<T>(_ items: [T], key: (T) -> UUID) -> [T] {
        var seen = Set<UUID>()
        return items.filter { seen.insert(key($0)).inserted }
    }

    // MARK: - Bootstrap

    /// App 启动时调用（主线程）：数据已随 init 加载，这里完成种子判定 + Widget 快照初始化。
    func bootstrap() {
        seedIfNeeded()
        refreshWidgetSnapshot()
    }

    // MARK: - Seeding

    /// 种子写入：以 UserDefaults 标记（helper.didSeed）判定，而非空表判定——
    /// 用户删光类别后重启不应重新种入默认类别。
    private static let didSeedKey = "helper.didSeed"

    func seedIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: Self.didSeedKey) else { return }
        guard categories.isEmpty else {
            // 已有内容（如从旧版本升级），直接标记已种子，不再重复判定
            UserDefaults.standard.set(true, forKey: Self.didSeedKey)
            return
        }
        let seeded = SeedData.categories.enumerated().map { index, seed in
            Category(name: seed.name, colorHex: seed.colorHex, sortIndex: index)
        }
        categories = seeded
        persistCategories()
        UserDefaults.standard.set(true, forKey: Self.didSeedKey)
    }

    // MARK: - Widget Snapshot

    /// 重建 JSON 快照并写入 App Group 容器，然后请求 Widget 刷新时间线。
    /// 在评估保存、任务勾选、类别变更、回到前台等时机调用。
    func refreshWidgetSnapshot() {
        let active = categories.filter { !$0.isArchived }

        let latest = assessments.first
        // uniquingKeysWith 防御重复 categoryID 的异常数据，避免 runtime trap。
        let scoreMap = Dictionary(
            (latest?.scores ?? []).map { ($0.categoryID, $0.value) },
            uniquingKeysWith: { first, _ in first }
        )

        let sectorScores = active.map { scoreMap[$0.id.uuidString] ?? 0 }
        let balance = sectorScores.isEmpty
            ? 0
            : sectorScores.reduce(0, +) / Double(sectorScores.count)

        let categoryNames = Dictionary(
            uniqueKeysWithValues: active.map { ($0.id.uuidString, $0.name) }
        )
        let categoryColors = Dictionary(
            uniqueKeysWithValues: active.map { ($0.id.uuidString, $0.colorHex) }
        )

        let now = Date()
        let pending = actionSteps.filter { step in
            switch step.stepType {
            case .goal: return !step.isCompleted
            case .habit: return !step.isDone(on: now)
            }
        }
        let stepItems = pending.prefix(3).map { step -> WidgetSnapshot.StepItem in
            WidgetSnapshot.StepItem(
                id: step.id.uuidString,
                title: step.title,
                categoryName: categoryNames[step.categoryID] ?? "Other",
                categoryColorHex: categoryColors[step.categoryID] ?? "8A92A0",
                type: step.type
            )
        }

        let snapshot = WidgetSnapshot(
            generatedAt: Date(),
            balanceScore: balance,
            categories: active.map { category in
                WidgetSnapshot.CategoryScore(
                    name: category.name,
                    colorHex: category.colorHex,
                    score: scoreMap[category.id.uuidString] ?? 0
                )
            },
            todaySteps: Array(stepItems)
        )
        WidgetSnapshot.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Category Operations

    /// 新增类别（ID 去重：已存在同 ID 则忽略）。
    func insertCategory(_ category: Category) {
        guard !categories.contains(where: { $0.id == category.id }) else { return }
        categories.append(category)
        categories.sort { $0.sortIndex < $1.sortIndex }
        persistCategories()
    }

    /// 更新类别（按 id 匹配替换）。
    func updateCategory(_ category: Category) {
        guard let index = categories.firstIndex(where: { $0.id == category.id }) else { return }
        categories[index] = category
        categories.sort { $0.sortIndex < $1.sortIndex }
        persistCategories()
    }

    /// 批量更新（拖拽重排后一次性写入，避免多次落盘）。
    func updateCategories(_ updated: [Category]) {
        for category in updated {
            if let index = categories.firstIndex(where: { $0.id == category.id }) {
                categories[index] = category
            } else {
                categories.append(category)
            }
        }
        categories.sort { $0.sortIndex < $1.sortIndex }
        persistCategories()
    }

    /// 删除类别：级联删除其下全部行动步骤；历史评估快照保留（UI 侧跳过缺失类别）。
    func deleteCategory(_ category: Category) {
        let key = category.id.uuidString
        categories.removeAll { $0.id == category.id }
        actionSteps.removeAll { $0.categoryID == key }
        persistCategories()
        persistActionSteps()
        refreshWidgetSnapshot()
    }

    // MARK: - Assessment Operations

    func insertAssessment(_ assessment: Assessment) {
        guard !assessments.contains(where: { $0.id == assessment.id }) else { return }
        assessments.append(assessment)
        assessments.sort { $0.date > $1.date }
        persistAssessments()
    }

    // MARK: - ActionStep Operations

    func insertStep(_ step: ActionStep) {
        guard !actionSteps.contains(where: { $0.id == step.id }) else { return }
        actionSteps.append(step)
        actionSteps.sort { $0.createdAt > $1.createdAt }
        persistActionSteps()
    }

    func updateStep(_ step: ActionStep) {
        guard let index = actionSteps.firstIndex(where: { $0.id == step.id }) else { return }
        actionSteps[index] = step
        persistActionSteps()
    }

    // MARK: - JournalEntry Operations

    func insertJournalEntry(_ entry: JournalEntry) {
        guard !journalEntries.contains(where: { $0.id == entry.id }) else { return }
        journalEntries.append(entry)
        journalEntries.sort { $0.date > $1.date }
        persistJournalEntries()
    }

    func deleteJournalEntry(_ entry: JournalEntry) {
        journalEntries.removeAll { $0.id == entry.id }
        persistJournalEntries()
    }

    // MARK: - Persistence

    private func persistCategories() {
        JSONStore.save(categories, to: JSONStore.File.categories)
    }

    private func persistAssessments() {
        JSONStore.save(assessments, to: JSONStore.File.assessments)
    }

    private func persistActionSteps() {
        JSONStore.save(actionSteps, to: JSONStore.File.actionSteps)
    }

    private func persistJournalEntries() {
        JSONStore.save(journalEntries, to: JSONStore.File.journal)
    }
}
