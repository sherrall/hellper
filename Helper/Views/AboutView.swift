import SwiftUI

/// 关于页：版本信息与隐私声明（产品名 whelper）。
struct AboutView: View {
    @EnvironmentObject private var l10n: L10n

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0.0"
    }

    private var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "3"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.xl) {
                ZStack {
                    Circle()
                        .fill(Color.helperPrimary.opacity(0.12))
                        .frame(width: 96, height: 96)
                    Image(systemName: "circle.hexagonspace.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(Color.helperPrimary)
                }
                .padding(.top, AppSpacing.xxl)

                VStack(spacing: AppSpacing.s) {
                    Text("whelper")
                        .font(AppFont.title())
                        .foregroundStyle(Color.helperTextPrimary)
                    Text(l10n.tf("Version %@ (Build %@)", version, build))
                        .font(AppFont.callout())
                        .foregroundStyle(Color.helperTextSecondary)
                        .monospacedDigit()
                }

                VStack(spacing: AppSpacing.m) {
                    Label {
                        Text(l10n.t("All features are free. No subscriptions, no in-app purchases."))
                            .font(AppFont.callout())
                            .foregroundStyle(Color.helperTextSecondary)
                    } icon: {
                        Image(systemName: "gift.fill")
                            .foregroundStyle(Color.helperSuccess)
                    }
                    Label {
                        Text(l10n.t("Your scores and reflections stay on your device."))
                            .font(AppFont.callout())
                            .foregroundStyle(Color.helperTextSecondary)
                    } icon: {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(Color.helperSuccess)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppSpacing.l)
                .helperCardStyle()

                Spacer(minLength: AppSpacing.xxl)
            }
            .padding(AppSpacing.screenPadding)
        }
        .background(Color.helperBg)
        .navigationTitle(l10n.t("About"))
        .navigationBarTitleDisplayMode(.large)
    }
}
