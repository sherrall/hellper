import SwiftUI

/// 左滑删除行容器：HomeView 行动步骤列表（ScrollView 内无法用 List 的 swipeActions，故自绘）。
/// 内容右侧露出红色删除按钮；松手超过阈值即删除。
struct SwipeToDeleteRow<Content: View>: View {
    @ViewBuilder let content: () -> Content
    let onDelete: () -> Void

    @State private var offsetX: CGFloat = 0
    @State private var dragWidth: CGFloat = 0

    private let deleteWidth: CGFloat = 72
    private let revealThreshold: CGFloat = 56

    var body: some View {
        ZStack(alignment: .trailing) {
            // 底层删除按钮
            Button {
                onDelete()
            } label: {
                Image(systemName: "trash.fill")
                    .font(AppFont.heading(16))
                    .foregroundStyle(.white)
                    .frame(width: deleteWidth - AppSpacing.m, height: 44)
                    .background(Color.helperDanger)
                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.s, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.trailing, AppSpacing.s)
            .opacity(offsetX < -8 ? 1 : 0)

            content()
                .background(Color.helperCard)
                .offset(x: offsetX)
                .gesture(swipeGesture)
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: offsetX)
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 24, coordinateSpace: .local)
            .onChanged { value in
                dragWidth = value.translation.width
                // 只响应向左拖（负方向），且限制最大露出宽度
                let raw = min(value.translation.width, 0)
                offsetX = max(raw, -deleteWidth)
            }
            .onEnded { _ in
                if offsetX <= -revealThreshold {
                    onDelete()
                }
                offsetX = 0
                dragWidth = 0
            }
    }
}
