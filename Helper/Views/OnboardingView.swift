import SwiftUI

/// 首次启动 4 步引导（v2 手册）：珊瑚粉数字 96pt 粗体 + 标题 30pt 两行。
/// 1 定义类别 / 2 打分 0-10 / 3 发现需要关注的领域 / 4 定义下一步。完成后推入打分页。
struct OnboardingView: View {
    let onDone: () -> Void

    @EnvironmentObject private var l10n: L10n
    @State private var page = 0

    private let titles = [
        "Define the most important categories of your life",
        "Give a score of 0 to 10 to each category",
        "Discover which areas need attention",
        "Define the next steps to go further"
    ]

    private let total = 4

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(l10n.t("Skip")) { onDone() }
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
                    .padding(AppSpacing.screenPadding)
            }

            TabView(selection: $page) {
                ForEach(0..<total, id: \.self) { index in
                    stepPage(number: index + 1, titleKey: titles[index])
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            Button {
                if page < total - 1 {
                    withAnimation { page += 1 }
                } else {
                    onDone()
                }
            } label: {
                Text(page < total - 1 ? l10n.t("Next") : l10n.t("Get Started"))
                    .font(AppFont.heading())
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color.helperPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, AppSpacing.screenPadding)
            .padding(.bottom, AppSpacing.xl)
        }
        .background(Color.helperBg)
    }

    // MARK: - Page

    private func stepPage(number: Int, titleKey: String) -> some View {
        VStack(spacing: AppSpacing.xl) {
            Spacer()
            Text("\(number)")
                .font(.system(size: 96, weight: .bold, design: .default))
                .foregroundStyle(Color.helperPrimary)
            Text(l10n.t(titleKey))
                .font(AppFont.onboardingTitle())
                .foregroundStyle(Color.helperTextPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(AppSpacing.screenPadding)
    }
}
