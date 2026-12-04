import SwiftUI
import SwiftData

/// 评估向导：逐题卡片 + ScoreSlider，完成后写入 Assessment 快照并刷新 Widget。
struct AssessmentWizardView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Query(sort: \Category.sortIndex) private var categories: [Category]
    @State private var values: [UUID: Double] = [:]
    @State private var index = 0

    private var ordered: [Category] {
        categories.filter { !$0.isArchived }
    }

    private var current: Category? {
        ordered[safe: index]
    }

    private var isLast: Bool {
        index >= ordered.count - 1
    }

    var body: some View {
        VStack(spacing: AppSpacing.l) {
            progressHeader

            if let current {
                questionCard(for: current)
            } else {
                Spacer()
            }

            HStack(spacing: AppSpacing.m) {
                Button {
                    if index > 0 { index -= 1 }
                } label: {
                    Text("Back")
                        .font(AppFont.heading())
                        .foregroundStyle(Color.helperTextSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.helperCardPressed)
                        .clipShape(Capsule())
                }
                .disabled(index == 0)
                .opacity(index == 0 ? 0.4 : 1)

                Button {
                    if isLast {
                        saveAssessment()
                    } else {
                        index += 1
                    }
                } label: {
                    Text(isLast ? "Save Assessment" : "Next")
                        .font(AppFont.heading())
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.helperPrimary)
                        .clipShape(Capsule())
                }
            }

            Spacer(minLength: AppSpacing.s)
        }
        .padding(AppSpacing.screenPadding)
        .background(Color.helperBg)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(AppFont.body())
                        .foregroundStyle(Color.helperTextSecondary)
                }
                .accessibilityLabel("Cancel")
            }
        }
        .onAppear {
            // 确保每一题都有初值
            for category in ordered {
                if values[category.id] == nil {
                    values[category.id] = 5
                }
            }
        }
    }

    // MARK: - Subviews

    private var progressHeader: some View {
        VStack(spacing: AppSpacing.s) {
            Text("Question \(min(index + 1, max(ordered.count, 1))) of \(ordered.count)")
                .font(AppFont.callout())
                .foregroundStyle(Color.helperTextSecondary)
                .monospacedDigit()
            ProgressView(value: ordered.isEmpty ? 0 : Double(index + 1), total: Double(max(ordered.count, 1)))
                .tint(.helperPrimary)
        }
        .padding(.top, AppSpacing.m)
    }

    private func questionCard(for category: Category) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.l) {
            HStack(spacing: AppSpacing.s) {
                Circle()
                    .fill(Color(hex: category.colorHex))
                    .frame(width: 14, height: 14)
                Text(category.name)
                    .font(AppFont.micro())
                    .foregroundStyle(Color.helperTextTertiary)
            }

            Text("What is your satisfaction level regarding \(category.name) today?")
                .font(AppFont.title())
                .foregroundStyle(Color.helperTextPrimary)
                .fixedSize(horizontal: false, vertical: true)

            ScoreSlider(
                title: "Satisfaction",
                value: Binding(
                    get: { values[category.id] ?? 5 },
                    set: { values[category.id] = $0 }
                ),
                tint: Color(hex: category.colorHex)
            )
            .padding(.top, AppSpacing.m)
        }
        .padding(AppSpacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.helperCard)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.l, style: .continuous))
        .shadow(color: AppShadow.cardColor, radius: AppShadow.cardRadius, x: 0, y: AppShadow.cardY)
        .id(category.id)   // 切题时重置滑块动画状态
        .transition(.opacity)
    }

    // MARK: - Save

    private func saveAssessment() {
        let entries = ordered.map { category in
            Assessment.ScoreEntry(
                categoryID: category.id.uuidString,
                value: values[category.id] ?? 5
            )
        }
        let assessment = Assessment(date: Date(), scores: entries)
        context.insert(assessment)
        try? context.save()
        appState.refreshWidgetSnapshot()
        dismiss()
    }
}
