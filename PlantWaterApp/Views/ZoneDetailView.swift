import SwiftUI

struct ZoneDetailView: View {
    @EnvironmentObject private var store: ZoneStore
    @State var zone: Zone
    @State private var showingDeleteConfirm = false

    var body: some View {
        Form {
            Section {
                if let image = store.image(for: zone) {
                    ZoneDrawOverlayView(image: image, polygon: zone.polygonPoints)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }

            Section("Thông tin") {
                HStack {
                    Text("Số cây ước lượng")
                    Spacer()
                    Text("\(zone.estimatedPlantCount)")
                        .foregroundStyle(.secondary)
                }
                Stepper(value: $zone.wateringIntervalTargetDays, in: 1...14) {
                    Text("Chu kỳ tưới mục tiêu: \(zone.wateringIntervalTargetDays) ngày")
                }
                .onChange(of: zone.wateringIntervalTargetDays) { _, _ in
                    store.update(zone)
                }
                HStack {
                    Text("Lần tưới gần nhất")
                    Spacer()
                    Text(zone.lastWateredDate.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Chưa từng")
                        .foregroundStyle(.secondary)
                }
            }

            Section("14 ngày gần đây") {
                DayStreakView(zone: zone)
            }

            Section {
                Button {
                    store.markWatered(zone)
                    if let refreshed = store.zones.first(where: { $0.id == zone.id }) {
                        zone = refreshed
                    }
                } label: {
                    Label("Đánh dấu đã tưới ngay", systemImage: "drop.fill")
                        .font(.headline)
                }
                .tint(AppTheme.leafGreen)
            }

            Section {
                Button(role: .destructive) {
                    showingDeleteConfirm = true
                } label: {
                    Label("Xoá khu vực này", systemImage: "trash")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle(zone.name)
        .confirmationDialog("Xoá khu vực \"\(zone.name)\"?", isPresented: $showingDeleteConfirm, titleVisibility: .visible) {
            Button("Xoá", role: .destructive) {
                store.removeZone(zone)
            }
        }
    }
}

/// Dải 14 ô vuông, xanh nếu ngày đó có tưới, xám nếu không.
private struct DayStreakView: View {
    let zone: Zone

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<14, id: \.self) { offset in
                let day = Calendar.current.date(byAdding: .day, value: -13 + offset, to: Date()) ?? Date()
                let watered = zone.wateringHistory.contains {
                    Calendar.current.isDate($0, inSameDayAs: day)
                }
                RoundedRectangle(cornerRadius: 3)
                    .fill(watered ? AppTheme.leafGreen : Color.gray.opacity(0.25))
                    .frame(height: 20)
            }
        }
    }
}

#Preview {
    NavigationStack {
        ZoneDetailView(zone: Zone(name: "Ban công A"))
            .environmentObject(ZoneStore())
    }
}
