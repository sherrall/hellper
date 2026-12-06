import SwiftUI

/// Tab1「新增」（启动默认）：重置打分页。
/// v2.3.0：滑条初值固定为 1 分（用户拍板：打开时全部打分项重置为 1），
/// onAppear 每次进入都重置，不出现上次选择的数值；无大轮图；
/// 底部「创建生活之轮」按钮 → fullScreenCover 弹出预览页，保存成功后滑条重置回 1。
struct AssessmentView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n

    @State private var values: [UUID: Double] = [:]
    @State private var showPreview = false

    private var categories: [Category] { appState.categories }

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

                createButton
                    .padding(.top, AppSpacing.m)
                    .padding(.bottom, AppSpacing.xl)
            }
            .padding(.horizontal, AppSpacing.screenPadding)
        }
        .background(Color.helperBg)
        .onAppear { resetValues() }
        .fullScreenCover(isPresented: $showPreview) {
            WheelPreviewView(mode: .create(draftValues: values, onSaved: { resetValues() }))
        }
    }

    /// 滑条全部重置为 1 分（onAppear 与保存成功回调均走这里）。
    private func resetValues() {
        for category in categories {
            values[category.id] = 1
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
                    get: { values[category.id] ?? 1 },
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

    // MARK: - Create Button

    private var createButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            showPreview = true
        } label: {
            Text(l10n.t("Create your wheel of life"))
                .font(AppFont.heading())
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Color.helperPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
