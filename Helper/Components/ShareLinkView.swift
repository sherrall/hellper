import SwiftUI

/// PDF 分享容器视图（原 HomeView 搬出；WheelPreviewView / StatsView / SettingsView 共用）。
struct ShareLinkView: View {
    let pdfURL: URL

    var body: some View {
        VStack(spacing: AppSpacing.l) {
            Image(systemName: "doc.richtext.fill")
                .font(.system(size: 44))
                .foregroundStyle(Color.helperPrimary)
            Text(L10n.shared.t("Your report is ready"))
                .font(AppFont.heading())
                .foregroundStyle(Color.helperTextPrimary)
            ShareLink(item: pdfURL) {
                Label(L10n.shared.t("Share PDF"), systemImage: "square.and.arrow.up")
                    .font(AppFont.heading())
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, AppSpacing.xl)
                    .frame(height: 48)
                    .background(Color.helperPrimary)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.helperBg)
        .presentationDetents([.medium])
    }
}
