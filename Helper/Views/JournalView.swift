import SwiftUI
import SwiftData

/// 日记页：按日期分组列表（mood emoji + 类型标签），右上角新增进入编辑器。
struct JournalView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \JournalEntry.date, order: .reverse) private var entries: [JournalEntry]
    @State private var showEditor = false

    private struct DayGroup: Identifiable {
        let id: String
        let title: String
        let items: [JournalEntry]
    }

    private var dayGroups: [DayGroup] {
        var order: [String] = []
        var buckets: [String: [JournalEntry]] = [:]
        for entry in entries {
            let key = AppDateFormatter.keyDay.string(from: entry.date)
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(entry)
        }
        return order.map { key in
            let items = buckets[key] ?? []
            let title = AppDateFormatter.weekdayDay.string(from: items.first?.date ?? Date())
            return DayGroup(id: key, title: title, items: items)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    emptyState
                } else {
                    entryList
                }
            }
            .background(Color.helperBg)
            .navigationTitle("Journal")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showEditor = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(AppFont.heading())
                            .foregroundStyle(Color.helperPrimary)
                    }
                    .accessibilityLabel("New entry")
                }
            }
            .sheet(isPresented: $showEditor) {
                JournalEditorView()
            }
        }
    }

    // MARK: - Subviews

    private var entryList: some View {
        List {
            ForEach(dayGroups) { group in
                Section {
                    ForEach(group.items) { entry in
                        entryRow(entry)
                    }
                    .onDelete { offsets in
                        delete(entries: Array(group.items), at: offsets)
                    }
                } header: {
                    Text(group.title)
                        .font(AppFont.heading(14))
                        .foregroundStyle(Color.helperTextSecondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private func entryRow(_ entry: JournalEntry) -> some View {
        HStack(alignment: .top, spacing: AppSpacing.m) {
            Text(JournalMoodEmoji.emoji(for: entry.moods.first) ?? "📝")
                .font(.system(size: 26))
                .frame(width: 36)

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(entry.entryType.label)
                    .font(AppFont.micro())
                    .foregroundStyle(.white)
                    .padding(.horizontal, AppSpacing.s)
                    .padding(.vertical, 2)
                    .background(Color(hex: entry.entryType.colorHex))
                    .clipShape(Capsule())

                Text(entry.text)
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextPrimary)
                    .lineLimit(3)
            }

            Spacer(minLength: 0)

            Text(AppDateFormatter.time.string(from: entry.date))
                .font(AppFont.caption())
                .foregroundStyle(Color.helperTextTertiary)
                .monospacedDigit()
        }
        .padding(.vertical, AppSpacing.xs)
    }

    private var emptyState: some View {
        VStack(spacing: AppSpacing.m) {
            Image(systemName: "book.closed")
                .font(.system(size: 44))
                .foregroundStyle(Color.helperTextTertiary)
            Text("Your journal is empty")
                .font(AppFont.heading())
                .foregroundStyle(Color.helperTextPrimary)
            Text("Capture gratitude, reflections and daily check-ins.")
                .font(AppFont.callout())
                .foregroundStyle(Color.helperTextSecondary)
            Button {
                showEditor = true
            } label: {
                Label("Write an entry", systemImage: "square.and.pencil")
                    .font(AppFont.heading())
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, AppSpacing.xl)
                    .frame(height: 46)
                    .background(Color.helperPrimary)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions

    private func delete(entries groupEntries: [JournalEntry], at offsets: IndexSet) {
        for index in offsets {
            context.delete(groupEntries[index])
        }
        try? context.save()
    }
}

/// mood id → emoji 映射（列表展示用；MoodPicker 本身用 SF Symbol）。
enum JournalMoodEmoji {
    static let map: [String: String] = [
        "happy": "😊",
        "calm": "😌",
        "sad": "😢",
        "anxious": "😰",
        "angry": "😠",
        "tired": "😴",
        "focus": "🎯",
        "social": "💬",
        "exercise": "🏃",
        "sleep": "🛏️",
        "diet": "🥗",
        "work": "💼"
    ]

    static func emoji(for moodID: String?) -> String? {
        guard let moodID else { return nil }
        return map[moodID]
    }
}
