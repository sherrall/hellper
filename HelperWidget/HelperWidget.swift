import WidgetKit
import SwiftUI

/// 轮图 Widget：small = 迷你轮图 + 平衡分；medium = 轮图 + 今日未完成任务（最多 3 条）。
/// 数据来自 App Group 容器内的 JSON 快照（WidgetSnapshot），扩展内不触碰主 App 数据层。
/// 文案经 WidgetL10n 按系统语言取串；类别名由主 App 写入快照时已翻译。
struct HelperWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.sherrall.helper.wheel", provider: SnapshotProvider()) { entry in
            WidgetEntryView(entry: entry)
        }
        .configurationDisplayName(WidgetL10n.t("Wheel of Life"))
        .description(WidgetL10n.t("Your balance wheel and today's tasks."))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Timeline

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: WidgetSnapshot.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        let snapshot = WidgetSnapshot.load() ?? WidgetSnapshot.sample
        completion(SnapshotEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let entry = SnapshotEntry(date: Date(), snapshot: snapshot)
        let refresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date())
            ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

// MARK: - Entry View

struct WidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                mediumContent
            default:
                smallContent
            }
        }
        .widgetBackground()
    }

    // MARK: Small

    private var smallContent: some View {
        VStack(spacing: 6) {
            if let snapshot = entry.snapshot, !snapshot.categories.isEmpty {
                WheelChartView(
                    sectors: snapshot.categories.map { sector in
                        WheelSector(
                            id: sector.id,
                            name: sector.name,
                            colorHex: sector.colorHex,
                            score: sector.score
                        )
                    },
                    showGrid: false,
                    isInteractive: false
                )
                .frame(width: 92, height: 92)

                Text(String(format: "%.1f", snapshot.balanceScore))
                    .font(AppFont.numeric(18))
                    .foregroundStyle(Color.helperTextPrimary)
                    .monospacedDigit()

                Text(WidgetL10n.t("Balance"))
                    .font(AppFont.micro())
                    .foregroundStyle(Color.helperTextSecondary)
            } else {
                Image(systemName: "circle.hexagonspace")
                    .font(.system(size: 30))
                    .foregroundStyle(Color.helperTextTertiary)
                Text(WidgetL10n.t("Open whelper to rate your wheel"))
                    .font(AppFont.caption())
                    .foregroundStyle(Color.helperTextSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Medium

    private var mediumContent: some View {
        HStack(spacing: 14) {
            VStack(spacing: 4) {
                if let snapshot = entry.snapshot, !snapshot.categories.isEmpty {
                    WheelChartView(
                        sectors: snapshot.categories.map { sector in
                            WheelSector(
                                id: sector.id,
                                name: sector.name,
                                colorHex: sector.colorHex,
                                score: sector.score
                            )
                        },
                        showGrid: false,
                        isInteractive: false
                    )
                    .frame(width: 104, height: 104)
                    Text(WidgetL10n.tf("%.1f balance", snapshot.balanceScore))
                        .font(AppFont.micro())
                        .foregroundStyle(Color.helperTextSecondary)
                        .monospacedDigit()
                } else {
                    Image(systemName: "circle.hexagonspace")
                        .font(.system(size: 28))
                        .foregroundStyle(Color.helperTextTertiary)
                    Text(WidgetL10n.t("No data yet"))
                        .font(AppFont.micro())
                        .foregroundStyle(Color.helperTextSecondary)
                }
            }
            .frame(maxWidth: .infinity)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text(WidgetL10n.t("Today's tasks"))
                    .font(AppFont.heading(13))
                    .foregroundStyle(Color.helperTextPrimary)

                if let snapshot = entry.snapshot {
                    let items = Array(snapshot.todaySteps.prefix(3))
                    if items.isEmpty {
                        Text(WidgetL10n.t("Nothing pending. Great job!"))
                            .font(AppFont.caption())
                            .foregroundStyle(Color.helperTextSecondary)
                    } else {
                        ForEach(items) { step in
                            stepRow(step)
                        }
                    }
                } else {
                    Text(WidgetL10n.t("Open whelper to add tasks."))
                        .font(AppFont.caption())
                        .foregroundStyle(Color.helperTextSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func stepRow(_ step: WidgetSnapshot.StepItem) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color(hex: step.categoryColorHex))
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 1) {
                Text(step.title)
                    .font(AppFont.caption())
                    .foregroundStyle(Color.helperTextPrimary)
                    .lineLimit(1)
                Text(WidgetL10n.displayName(for: step.categoryName))
                    .font(AppFont.micro(9))
                    .foregroundStyle(Color.helperTextTertiary)
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Helpers

/// Widget 背景：iOS 17+ 用 containerBackground（系统要求），iOS 16 用自绘 background。
/// iOS 16 Widget 必须自己画背景色，否则显示黑块。
private struct WidgetBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(for: .widget) { Color.helperBg }
        } else {
            content.background(Color.helperBg)
        }
    }
}

extension View {
    fileprivate func widgetBackground() -> some View {
        modifier(WidgetBackgroundModifier())
    }
}
