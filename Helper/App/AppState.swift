import Foundation
import WidgetKit

/// 全局应用状态单例：持有内存数据数组（经 JSONStore 持久化），负责种子写入、
/// 颜色迁移、反思存储、Widget 快照刷新与类别级联删除。
/// v2.0.0 对齐手册数据模型：仅 categories / assessments / actionSteps 三个 collection，
/// Journal 整体移除；反思文本单槽存储 + 镜像挂载最新 Assessment.note。
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published private(set) var categories: [Category]      // 按 sortIndex 升序
    @Published private(set) var assessments: [Assessment]   // 按 date 倒序（最新在前）
    @Published private(set) var actionSteps: [ActionStep]   // 按 createdAt 倒序
    @Published var reflection: Reflection                   // 单槽反思（HomeView Save 写入）

    private init() {
        let storedCategories = JSONStore.load([Category].self, from: JSONStore.File.categories)
        let storedAssessments = JSONStore.load([Assessment].self, from: JSONStore.File.assessments)
        let storedSteps = JSONStore.load([ActionStep].self, from: JSONStore.File.actionSteps)

        // ID 去重（防御重复 ID 的异常数据，保留首次出现）。
        self.categories = Self.deduplicatedByID(storedCategories) { $0.id }.sorted { $0.sortIndex < $1.sortIndex }
        self.assessments = Self.deduplicatedByID(storedAssessments) { $0.id }.sorted { $0.date > $1.date }
        self.actionSteps = Self.deduplicatedByID(storedSteps) { $0.id }.sorted { $0.createdAt > $1.createdAt }
        self.reflection = JSONStore.loadObject(Reflection.self, from: JSONStore.File.reflection)
            ?? Reflection(text: "")
    }

    private static func deduplicatedByID<T>(_ items: [T], key: (T) -> UUID) -> [T] {
        var seen = Set<UUID>()
        return items.filter { seen.insert(key($0)).inserted }
    }

    // MARK: - Bootstrap

    /// App 启动时调用（主线程）：遗留文件清理 + 种子判定 + 颜色迁移 + Widget 快照初始化。
    func bootstrap() {
        JSONStore.removeLegacyFiles()
        seedIfNeeded()
        migratePaletteIfNeeded()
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

    // MARK: - Palette Migration

    /// v1.x → v2 一次性颜色迁移：默认类别（name 命中英文原名）且颜色仍是旧色板时，
    /// 按 sortIndex 对齐换上手册新色板。用户自定义类别与已改名类别不动。
    private static let paletteMigratedKey = "helper.paletteMigrated"

    private func migratePaletteIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: Self.paletteMigratedKey) else { return }
        let legacy = Set(SeedData.legacyPalette)
        var changed = false
        for index in categories.indices {
            let category = categories[index]
            guard let seedIndex = SeedData.categories.firstIndex(where: { $0.name == category.name }),
                  legacy.contains(category.colorHex) else { continue }
            categories[index].colorHex = SeedData.categories[seedIndex].colorHex
            changed = true
        }
        if changed { persistCategories() }
        UserDefaults.standard.set(true, forKey: Self.paletteMigratedKey)
    }

    // MARK: - Widget Snapshot

    /// 重建 JSON 快照并写入 App Group 容器，然后请求 Widget 刷新时间线。
    /// 类别名按当前 App 语言写入翻译后显示名（Widget 直接显示，不再自行翻译）。
    /// 在评估保存、任务勾选、类别变更、语言切换、回到前台等时机调用。
    func refreshWidgetSnapshot() {
        let latest = assessments.first
        // uniquingKeysWith 防御重复 categoryID 的异常数据，避免 runtime trap。
        let scoreMap = Dictionary(
            (latest?.scores ?? []).map { ($0.categoryID, $0.value) },
            uniquingKeysWith: { first, _ in first }
        )

        let sectorScores = categories.map { scoreMap[$0.id.uuidString] ?? 0 }
        let balance = sectorScores.isEmpty
            ? 0
            : sectorScores.reduce(0, +) / Double(sectorScores.count)

        let snapshot = WidgetSnapshot(
            generatedAt: Date(),
            balanceScore: balance,
            categories: categories.map { category in
                WidgetSnapshot.CategoryScore(
                    name: L10n.shared.displayName(forCategoryNamed: category.name),
                    colorHex: category.colorHex,
                    score: scoreMap[category.id.uuidString] ?? 0
                )
            },
            todaySteps: actionSteps.filter { $0.parentID == nil && !$0.isDone }.prefix(3).map { step in
                let category = categories.first { $0.id.uuidString == step.categoryID }
                return WidgetSnapshot.StepItem(
                    id: step.id.uuidString,
                    title: step.title,
                    categoryName: L10n.shared.displayName(forCategoryNamed: category?.name ?? ""),
                    categoryColorHex: category?.colorHex ?? "8A92A0"
                )
            }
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
        refreshWidgetSnapshot()
    }

    /// 删除一条历史评估（历史轮次列表左滑）。
    func deleteAssessment(_ assessment: Assessment) {
        assessments.removeAll { $0.id == assessment.id }
        persistAssessments()
        refreshWidgetSnapshot()
    }

    /// 把反思文本挂载到最新评估的 note 字段（若有评估）。
    func attachReflectionToLatestAssessment(_ text: String) {
        guard !assessments.isEmpty else { return }
        assessments[0].note = text
        persistAssessments()
    }

    // MARK: - Reflection Operations

    /// 保存反思：单槽存储兜底 + 镜像挂载最新 Assessment.note，保证数据不丢。
    func saveReflection(text: String) {
        reflection = Reflection(text: text)
        JSONStore.saveObject(reflection, to: JSONStore.File.reflection)
        attachReflectionToLatestAssessment(text)
    }

    // MARK: - ActionStep Operations

    func insertStep(_ step: ActionStep) {
        guard !actionSteps.contains(where: { $0.id == step.id }) else { return }
        // v2.3.0：改为追加到末尾（不再按 createdAt 重排），保留手动排序结果；
        // 子任务展示顺序由 DFS 按数组序自然归位到父任务之后。
        actionSteps.append(step)
        persistActionSteps()
        refreshWidgetSnapshot()
    }

    /// v2.3.0：整体替换任务列表（任务树重排/增删后一次性提交，保留数组顺序）。
    func replaceSteps(_ steps: [ActionStep]) {
        actionSteps = Self.deduplicatedByID(steps) { $0.id }
        persistActionSteps()
        refreshWidgetSnapshot()
    }

    /// v2.3.0：更新一条历史评估（按 id 替换；编辑页「更新」按钮用）。
    func updateAssessment(_ assessment: Assessment) {
        guard let index = assessments.firstIndex(where: { $0.id == assessment.id }) else { return }
        assessments[index] = assessment
        assessments.sort { $0.date > $1.date }
        persistAssessments()
        refreshWidgetSnapshot()
    }

    func updateStep(_ step: ActionStep) {
        guard let index = actionSteps.firstIndex(where: { $0.id == step.id }) else { return }
        actionSteps[index] = step
        persistActionSteps()
        refreshWidgetSnapshot()
    }

    func deleteStep(_ step: ActionStep) {
        actionSteps.removeAll { $0.id == step.id }
        persistActionSteps()
        refreshWidgetSnapshot()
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
}
