import SwiftUI

/// Trang bản đồ tổng thể: mỗi khu vực là 1 ô, màu theo mức độ chăm tưới trong 14 ngày gần nhất
/// (xanh = tưới thường xuyên, vàng = tưới vừa vừa, đỏ = ít tưới).
struct OverviewMapView: View {
    @EnvironmentObject private var store: ZoneStore
    private let columns = [GridItem(.adaptive(minimum: 120), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                if store.zones.isEmpty {
                    Text("Chưa có khu vực nào để hiển thị trên bản đồ.")
                        .foregroundStyle(.secondary)
                        .padding()
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(store.zones) { zone in
                            NavigationLink(value: zone) {
                                tile(for: zone)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding()
                }

                legend
                    .cardStyle()
                    .padding(.horizontal)
                    .padding(.bottom)
            }
            .background(AppTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Bản đồ mức nước")
            .navigationDestination(for: Zone.self) { zone in
                ZoneDetailView(zone: zone)
            }
        }
    }

    private func tile(for zone: Zone) -> some View {
        VStack(spacing: 6) {
            PlantIconView(color: color(for: zone.careLevel))
                .frame(width: 64, height: 64)
            Text(zone.name)
                .font(.subheadline.bold())
                .multilineTextAlignment(.center)
                .lineLimit(1)
            Text("\(zone.estimatedPlantCount) cây")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(zone.lastWateredDate == nil ? "Chưa tưới lần nào" : "\(zone.daysSinceWatered) ngày trước")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(minHeight: 150)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 3)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(color(for: zone.careLevel).opacity(0.5), lineWidth: 1.5)
        )
    }

    private func color(for level: Zone.CareLevel) -> Color {
        switch level {
        case .green: return .green
        case .yellow: return .yellow.opacity(0.9)
        case .red: return .red
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Chú giải")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            HStack(spacing: 16) {
                legendItem(color: .green, text: "Tưới thường xuyên")
                legendItem(color: .yellow, text: "Vừa vừa")
                legendItem(color: .red, text: "Ít tưới")
            }
            .font(.caption)
        }
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(text)
        }
    }
}

/// Icon chậu cây liền mạch (Canvas, không phải đa giác khoanh thô), màu theo careLevel.
/// Chỉ có hiệu ứng xuất hiện 1 lần (không lặp vô hạn) để tránh tốn tài nguyên khi có nhiều khu vực.
private struct PlantIconView: View {
    let color: Color
    @State private var appeared = false

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height

            var pot = Path()
            pot.move(to: CGPoint(x: w * 0.32, y: h * 0.66))
            pot.addLine(to: CGPoint(x: w * 0.68, y: h * 0.66))
            pot.addLine(to: CGPoint(x: w * 0.60, y: h * 0.96))
            pot.addLine(to: CGPoint(x: w * 0.40, y: h * 0.96))
            pot.closeSubpath()
            context.fill(pot, with: .color(color.opacity(0.9)))

            func leaf(angle: Double, length: CGFloat) -> Path {
                let base = Path(ellipseIn: CGRect(x: -length * 0.22, y: -length, width: length * 0.44, height: length))
                let transform = CGAffineTransform(translationX: w * 0.5, y: h * 0.62).rotated(by: angle)
                return base.applying(transform)
            }
            context.fill(leaf(angle: -0.55, length: h * 0.42), with: .color(color))
            context.fill(leaf(angle: 0, length: h * 0.52), with: .color(color))
            context.fill(leaf(angle: 0.55, length: h * 0.42), with: .color(color))
        }
        .scaleEffect(appeared ? 1 : 0.7)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                appeared = true
            }
        }
    }
}

#Preview {
    OverviewMapView().environmentObject(ZoneStore())
}
