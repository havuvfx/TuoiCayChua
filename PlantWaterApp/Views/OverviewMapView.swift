import SwiftUI

/// Trang bản đồ tổng thể: mỗi khu vực là 1 ô, màu theo mức độ chăm tưới trong 14 ngày gần nhất.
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
                        }
                    }
                    .padding()
                }

                legend
                    .padding(.horizontal)
                    .padding(.bottom)
            }
            .navigationTitle("Bản đồ mức nước")
            .navigationDestination(for: Zone.self) { zone in
                ZoneDetailView(zone: zone)
            }
        }
    }

    private func tile(for zone: Zone) -> some View {
        VStack(spacing: 6) {
            Text(zone.name)
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text("\(zone.estimatedPlantCount) cây")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))
            Text(zone.lastWateredDate == nil ? "Chưa tưới lần nào" : "\(zone.daysSinceWatered) ngày trước")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding()
        .frame(minHeight: 110)
        .frame(maxWidth: .infinity)
        .background(color(for: zone.careLevel))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func color(for level: Zone.CareLevel) -> Color {
        switch level {
        case .green: return .green
        case .yellow: return .yellow.opacity(0.9)
        case .red: return .red
        }
    }

    private var legend: some View {
        HStack(spacing: 16) {
            legendItem(color: .green, text: "Tưới thườ ng xuyên")
            legendItem(color: .yellow, text: "Vừa vừa")
            legendItem(color: .red, text: "Ít tưới")
        }
        .font(.caption)
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(text)
        }
    }
}

#Preview {
    OverviewMapView().environmentObject(ZoneStore())
}
