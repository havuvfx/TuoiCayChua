import SwiftUI

struct ZoneListView: View {
    @EnvironmentObject private var store: ZoneStore
    @State private var showingAddZone = false

    var body: some View {
        NavigationStack {
            List {
                if store.zonesNeedingWaterToday.isEmpty && !store.zones.isEmpty {
                    Section {
                        Text("Hết việc rối! Mọi khu vực đều đã được tưới đủ. Hiếm lắm đó, tự hào đi.")
                            .foregroundStyle(.secondary)
                    }
                }

                if !store.zonesNeedingWaterToday.isEmpty {
                    Section("Cần tưới ngay") {
                        ForEach(store.zonesNeedingWaterToday) { zone in
                            ZoneRowView(zone: zone)
                        }
                    }
                }

                if !store.zonesWateredToday.isEmpty {
                    Section("Đã tưới hôm nay") {
                        ForEach(store.zonesWateredToday) { zone in
                            HStack {
                                Text(zone.name)
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                }

                if store.zones.isEmpty {
                    Section {
                        Text("Chưa có khu vực nào. Bấm + để thêm khu vực đầu tiên từ ảnh ban công hoặc vệ tinh vị trí hiện tại.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Tưới cây hôm nay")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAddZone = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddZone) {
                AddZoneView()
            }
            .navigationDestination(for: Zone.self) { zone in
                ZoneDetailView(zone: zone)
            }
        }
    }
}

struct ZoneRowView: View {
    @EnvironmentObject private var store: ZoneStore
    let zone: Zone

    var body: some View {
        NavigationLink(value: zone) {
            HStack(alignment: .top, spacing: 12) {
                thumbnail
                VStack(alignment: .leading, spacing: 4) {
                    Text(zone.name)
                        .font(.headline)
                    Text(RoastMessages.message(for: zone))
                        .font(.subheadline)
                        .foregroundStyle(severityColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button {
                    store.markWatered(zone)
                } label: {
                    Image(systemName: "checkmark.circle")
                        .font(.title2)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let image = store.image(for: zone) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(.green.opacity(0.2))
                .frame(width: 48, height: 48)
                .overlay(Image(systemName: "leaf.fill").foregroundStyle(.green))
        }
    }

    private var severityColor: Color {
        switch zone.severity {
        case .ok: return .secondary
        case .mild: return .orange
        case .bad: return .red
        case .critical: return .red
        }
    }
}

#Preview {
    ZoneListView().environmentObject(ZoneStore())
}
