import SwiftUI

/// Bảng màu và các kiểu dùng chung cho toàn app, để giao diện đồng bộ giữa các màn hình.
enum AppTheme {
    static let leafGreen = Color(red: 0.16, green: 0.56, blue: 0.35)
    static let leafGreenLight = Color(red: 0.62, green: 0.86, blue: 0.64)
    static let sunYellow = Color(red: 0.95, green: 0.74, blue: 0.20)
    static let alertRed = Color(red: 0.86, green: 0.29, blue: 0.27)
    static let cream = Color(red: 0.98, green: 0.97, blue: 0.92)

    static let backgroundGradient = LinearGradient(
        colors: [cream, leafGreenLight.opacity(0.22)],
        startPoint: .top,
        endPoint: .bottom
    )
}

/// Khung thẻ bo góc, nền trắng, đổ bóng nhẹ — dùng cho mọi "card" trong app.
private struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func cardStyle() -> some View { modifier(CardBackground()) }
}

/// Nút hành động chính, bo tròn, nền xanh lá — dùng cho các hành động quan trọng (thêm khu vực, lưu...).
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(AppTheme.leafGreen, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}
