import SwiftUI

/// 首次启动 3 页引导：欢迎 → 轮图示意 → 开始评估。完成后写 UserDefaults 标记。
struct OnboardingView: View {
    let onDone: () -> Void

    @State private var page = 0

    static let sampleSectors: [WheelSector] = [
        WheelSector(id: "1", name: "Health", colorHex: "22C55E", score: 7),
        WheelSector(id: "2", name: "Knowledge", colorHex: "3B82F6", score: 6),
        WheelSector(id: "3", name: "Emotional balance", colorHex: "8B5CF6", score: 5),
        WheelSector(id: "4", name: "Career", colorHex: "0EA5E9", score: 8),
        WheelSector(id: "5", name: "Contribution", colorHex: "14B8A6", score: 4),
        WheelSector(id: "6", name: "Finances", colorHex: "F59E0B", score: 6),
        WheelSector(id: "7", name: "Family", colorHex: "EC4899", score: 7),
        WheelSector(id: "8", name: "Love", colorHex: "EF4444", score: 5),
        WheelSector(id: "9", name: "Social life", colorHex: "F97316", score: 6),
        WheelSector(id: "10", name: "Hobbies", colorHex: "6366F1", score: 5),
        WheelSector(id: "11", name: "Achievement", colorHex: "78716C", score: 7),
        WheelSector(id: "12", name: "Spirituality", colorHex: "64748B", score: 6)
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") { onDone() }
                    .font(AppFont.callout())
                    .foregroundStyle(Color.helperTextSecondary)
                    .padding(AppSpacing.screenPadding)
            }

            TabView(selection: $page) {
                welcomePage.tag(0)
                wheelPage.tag(1)
                readyPage.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
        }
        .background(Color.helperBg)
    }

    // MARK: - Pages

    private var welcomePage: some View {
        VStack(spacing: AppSpacing.xl) {
            Spacer()
            ZStack {
                Circle()
                    .fill(Color.helperPrimary.opacity(0.12))
                    .frame(width: 128, height: 128)
                Image(systemName: "circle.hexagonspace.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Color.helperPrimary)
            }
            Text("Welcome to Helper")
                .font(AppFont.display())
                .foregroundStyle(Color.helperTextPrimary)
            Text("Know yourself better and grow personally.")
                .font(AppFont.callout())
                .foregroundStyle(Color.helperTextSecondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(AppSpacing.screenPadding)
    }

    private var wheelPage: some View {
        VStack(spacing: AppSpacing.xl) {
            Spacer()
            WheelChartView(sectors: Self.sampleSectors)
                .frame(width: 260, height: 260)
            Text("One wheel, twelve life areas")
                .font(AppFont.title())
                .foregroundStyle(Color.helperTextPrimary)
            Text("Rate your satisfaction in each area from 0 to 10 and watch your wheel take shape.")
                .font(AppFont.callout())
                .foregroundStyle(Color.helperTextSecondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(AppSpacing.screenPadding)
    }

    private var readyPage: some View {
        VStack(spacing: AppSpacing.xl) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.helperSuccess)
            Text("Ready when you are")
                .font(AppFont.display())
                .foregroundStyle(Color.helperTextPrimary)
            Text("Your first assessment takes about two minutes.")
                .font(AppFont.callout())
                .foregroundStyle(Color.helperTextSecondary)
                .multilineTextAlignment(.center)

            Button {
                onDone()
            } label: {
                Text("Start Your First Assessment")
                    .font(AppFont.heading())
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color.helperPrimary)
                    .clipShape(Capsule())
            }
            .padding(.top, AppSpacing.m)
            Spacer()
        }
        .padding(AppSpacing.screenPadding)
    }
}
