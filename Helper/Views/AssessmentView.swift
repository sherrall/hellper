import SwiftUI

/// 打分页（v2 手册页面 C）：单页滚动全部题卡，替代旧逐题向导。
/// 大标题 "How are you feeling today?"（28pt 粗体左对齐）
/// → 每类别一张题卡（题干 + 刻度 1–10 + 滑条 + 端点标签，卡间距 16pt）
/// → 保存写入 Assessment 并返回（第 3 次保存触发系统评分弹窗）。
struct AssessmentView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    @Environment(\.dismiss) private var dismiss

    @State private var values: [UUID: Double] = [:]
    @State private var initialized = false

    private var categories: [Category] {
        appState.categories
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.l) {
                Text(l10n.t("How are you feeling today?"))
                    .font(AppFont.pageHeading())
                    .foregroundStyle(Color.helperTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, AppSpacing.m)

                ForEach(categories) { category in
                    questionCard(for: category)
                }

                saveButton
                    .padding(.top, AppSpacing.m)
                    .padding(.bottom, AppSpacing.xl)
            }
            .padding(.horizontal, AppSpacing.screenPadding)
        }
        .background(Color.helperBg)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !initialized else { return }
            initialized = true
            // 确保每一题都有初值（默认沿用上一次评估分数，没有则 5 分）
            let previous = appState.assessments.first
            for category in categories {
                values[category.id] = previous?.score(for: category.id) ?? 5
            }
        }
    }

    // MARK: - Question Card

    private func questionCard(for category: Category) -> some View {
        let tint = Color(hex: category.colorHex)
        return VStack(alignment: .leading, spacing: AppSpacing.m) {
            Text(questionText(for: category))
                .font(AppFont.callout(15))
                .foregroundStyle(Color.helperTextPrimary)
                .fixedSize(horizontal: false, vertical: true)

            ScoreSlider(
                value: Binding(
                    get: { values[category.id] ?? 5 },
                    set: { values[category.id] = $0 }
                ),
                tint: tint
            )
        }
        .padding(AppSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.helperCard)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.l, style: .continuous))
        .shadow(color: AppShadow.cardColor, radius: AppShadow.cardRadius, x: 0, y: AppShadow.cardY)
    }

    /// 题干："What is your satisfaction level regarding X today?"（类别名加粗）。
    private func questionText(for category: Category) -> AttributedString {
        var result = AttributedString(l10n.tf("What is your satisfaction level regarding %@ today?", category.displayName))
        if let range = result.range(of: category.displayName) {
            result[range].font = AppFont.callout(15).weight(.bold)
        }
        return result
    }

    // MARK: - Save

    private var saveButton: some View {
        Button {
            saveAssessment()
        } label: {
            Text(l10n.t("Save"))
                .font(AppFont.heading())
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Color.helperPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func saveAssessment() {
        let entries = categories.map { category in
            Assessment.ScoreEntry(
                categoryID: category.id.uuidString,
                value: values[category.id] ?? 5
            )
        }
        let assessment = Assessment(date: Date(), scores: entries)
        appState.insertAssessment(assessment)
        ReviewPrompter.recordSaveAndPromptIfNeeded()
        dismiss()
    }
}
