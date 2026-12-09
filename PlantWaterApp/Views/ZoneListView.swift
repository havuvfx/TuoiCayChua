import SwiftUI

struct ZoneListView: View {
    @EnvironmentObject private var store: ZoneStore
    @State private var showingAddZone = false

    private var progress: Double {
        store.zones.isEmpty ? 0 : Double(store.zonesWateredToday.count) / Double(store.zones.count)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if !store.zones.isEmpty {
                        progressHeader
                    }

                    if store.zonesNeedingWaterToday.isEmpty && !store.zones.isEmpty {
                        celebrationCard
                    }

                    if !store.zonesNeedingWaterToday.isEmpty {
                        sectionBlock(title: "Cần tưới ngay", zones: store.zonesNeedingWaterToday)
                    }

                    if !store.zonesWateredToday.isEmpty {
                        sectionBlock(title: "Đã tưới hôm nay", zones: store.zonesWateredToday)
                    }

                    if store.zones.isEmpty {
                        emptyState
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(AppTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Tưới cây hôm nay")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAddZone = true } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundStyle(AppTheme.leafGreen)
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

    private var progressHeader: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(AppTheme.leafGreen.opacity(0.15), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(AppTheme.leafGreen, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.4), value: progress)
                Text("\(Int((progress * 100).rounded()))%")
                    .font(.caption.bold())
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 2) {
                Text("Đã tưới \(store.zonesWateredToday.count)/\(store.zones.count) khu vực")
                    .font(.headline)
                Text(progress >= 1 ? "Xuất sắc, hôm nay sạch sẽ!" : "Cố lên, cây đang chờ đó")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .cardStyle()
    }

    private var celebrationCard: some View {
        HStack(spacing: 12) {
            Text("🎉").font(.largeTitle)
            Text("Hết việc rồi! Mọi khu vực đều đã được tưới đủ. Hiếm lắm đó, tự hào đi.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .cardStyle()
    }

    private func sectionBlock(title: String, zones: [Zone]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            VStack(spacing: 10) {
                ForEach(zones) { zone in
                    ZoneRowView(zone: zone)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Text("🌱").font(.system(size: 52))
            Text("Chưa có khu vực nào")
                .font(.headline)
            Text("Bấm nút dưới đây để thêm khu vực đầu tiên từ ảnh ban công hoặc vệ tinh vị trí hiện tại.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                showingAddZone = true
            } label: {
                Label("Thêm khu vực đầu tiên", systemImage: "plus")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .cardStyle()
    }
}

struct ZoneRowView: View {
    @EnvironmentObject private var store: ZoneStore
    let zone: Zone

    private var wateredToday: Bool {
        guard let last = zone.lastWateredDate else { return false }
        return Calendar.current.isDateInToday(last)
    }

    var body: some View {
        NavigationLink(value: zone) {
            HStack(alignment: .top, spacing: 12) {
                thumbnail
                VStack(alignment: .leading, spacing: 4) {
                    Text(zone.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(wateredToday ? "Đã tưới hôm nay rồi, xứng đáng được nghỉ 🌱" : RoastMessages.message(for: zone))
                        .font(.subheadline)
                        .foregroundStyle(wateredToday ? .green : severityColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if wateredToday {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                } else {
                    Button {
                        store.markWatered(zone)
                    } label: {
                        Image(systemName: "drop.circle.fill")
                            .font(.title2)
                            .foregroundStyle(AppTheme.leafGreen)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .buttonStyle(.plain)
        .cardStyle()
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let image = store.image(for: zone) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        } else {
            RoundedRectangle(cornerRadius: 12)
                .fill(AppTheme.leafGreen.opacity(0.15))
                .frame(width: 48, height: 48)
                .overlay(Image(systemName: "leaf.fill").foregroundStyle(AppTheme.leafGreen))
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
