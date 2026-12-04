import Foundation
import Observation
import SwiftData
import WidgetKit

/// 全局应用状态单例：持有 ModelContainer，负责种子写入、Widget 快照刷新与类别级联删除。
@MainActor
@Observable
final class AppState {
    static let shared = AppState()

    private(set) var modelContainer: ModelContainer?

    var modelContext: ModelContext? {
        modelContainer?.mainContext
    }

    private init() {}

    // MARK: - Container

    /// 线程安全的容器构造（App init 与 Scene 均可调用）。
    nonisolated static func makeContainer() -> ModelContainer {
        let schema = Schema([
            Category.self,
            Assessment.self,
            ActionStep.self,
            JournalEntry.self
        ])
        do {
            let configuration = ModelConfiguration(schema: schema)
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Helper: unable to create ModelContainer — \(error)")
        }
    }

    func bootstrap(container: ModelContainer) {
        self.modelContainer = container
        seedIfNeeded()
        refreshWidgetSnapshot()
    }

    // MARK: - Seeding

    /// 种子写入：以 UserDefaults 标记（helper.didSeed）判定，而非表空判定——
    /// 用户删光类别后重启不应重新种入默认类别。
    private static let didSeedKey = "helper.didSeed"

    func seedIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: Self.didSeedKey) else { return }
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<Category>()
        let existing = (try? context.fetch(descriptor)) ?? []
        guard existing.isEmpty else {
            // 数据库已有内容（如从旧版本升级），直接标记已种子，不再重复判定
            UserDefaults.standard.set(true, forKey: Self.didSeedKey)
            return
        }
        for (index, seed) in SeedData.categories.enumerated() {
            context.insert(Category(
                name: seed.name,
                colorHex: seed.colorHex,
                sortIndex: index
            ))
        }
        do {
            try context.save()
            UserDefaults.standard.set(true, forKey: Self.didSeedKey)
        } catch {
            // 保存失败则不写标记，下次启动重试种入
        }
    }

    // MARK: - Widget Snapshot

    /// 重建 JSON 快照并写入 App Group 容器，然后请求 Widget 刷新时间线。
    /// 在评估保存、任务勾选、类别变更、回到前台等时机调用。
    func refreshWidgetSnapshot() {
        guard let context = modelContext else { return }

        let categoryDescriptor = FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortIndex)])
        let categories = ((try? context.fetch(categoryDescriptor)) ?? []).filter { !$0.isArchived }

        let assessmentDescriptor = FetchDescriptor<Assessment>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        let latest = (try? context.fetch(assessmentDescriptor))?.first
        // uniquingKeysWith 防御重复 categoryID 的异常数据，避免 runtime trap。
        let scoreMap = Dictionary(
            (latest?.scores ?? []).map { ($0.categoryID, $0.value) },
            uniquingKeysWith: { first, _ in first }
        )

        let sectorScores = categories.map { scoreMap[$0.id.uuidString] ?? 0 }
        let balance = sectorScores.isEmpty
            ? 0
            : sectorScores.reduce(0, +) / Double(sectorScores.count)

        let categoryNames = Dictionary(
            uniqueKeysWithValues: categories.map { ($0.id.uuidString, $0.name) }
        )
        let categoryColors = Dictionary(
            uniqueKeysWithValues: categories.map { ($0.id.uuidString, $0.colorHex) }
        )

        let stepDescriptor = FetchDescriptor<ActionStep>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        let steps = (try? context.fetch(stepDescriptor)) ?? []
        let now = Date()
        let pending = steps.filter { step in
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
            categories: categories.map { category in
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

    // MARK: - Category Deletion（级联）

    /// 删除类别：级联删除其下全部行动步骤；历史评估快照保留（UI 侧跳过缺失类别）。
    func deleteCategory(_ category: Category) {
        guard let context = modelContext else { return }
        let key = category.id.uuidString
        let descriptor = FetchDescriptor<ActionStep>(
            predicate: #Predicate { step in
                step.categoryID == key
            }
        )
        let relatedSteps = (try? context.fetch(descriptor)) ?? []
        for step in relatedSteps {
            context.delete(step)
        }
        context.delete(category)
        try? context.save()
        refreshWidgetSnapshot()
    }
}
