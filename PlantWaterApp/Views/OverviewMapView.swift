import SwiftUI

/// Trang "bản đồ vườn" kiểu bản đồ màn chơi game nhỏ: mỗi khu vực là 1 ô trên con đường mòn
/// ngoằn ngoèo, màu đất/nhân vật cây đổi theo mức độ chăm tưới 14 ngày gần nhất
/// (xanh = tưới thường xuyên, vàng = tưới vừa vừa, đỏ = ít tưới / héo).
struct OverviewMapView: View {
    @EnvironmentObject private var store: ZoneStore

    private let nodeSize: CGFloat = 96
    private let verticalSpacing: CGFloat = 132
    private let topPadding: CGFloat = 60
    private let bottomPadding: CGFloat = 40

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                skyBackground

                if store.zones.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        mapCanvas
                    }
                }
            }
            .navigationTitle("Bản đồ vườn")
            .navigationDestination(for: Zone.self) { zone in
                ZoneDetailView(zone: zone)
            }
            .safeAreaInset(edge: .bottom) {
                if !store.zones.isEmpty {
                    legend
                }
            }
        }
    }

    // MARK: - Nền trời

    private var skyBackground: some View {
        LinearGradient(
            colors: [Color(red: 0.55, green: 0.80, blue: 0.95), AppTheme.cream],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            ZStack {
                SunView()
                    .frame(width: 54, height: 54)
                    .offset(x: -120, y: 28)
                DriftingCloud(width: 70)
                    .offset(x: 40, y: 20)
                DriftingCloud(width: 50)
                    .offset(x: -40, y: 70)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Text("🌱")
                .font(.system(size: 48))
            Text("Chưa có khu vực nào để lên bản đồ.")
                .foregroundStyle(.secondary)
            Text("Thêm khu vực ở tab \"Khu vực\" để mở màn chơi đầu tiên nhé.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Bản đồ đường mòn

    private var mapCanvas: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let midX = width / 2
            let amplitude = min(110, width * 0.3)
            let positions = store.zones.indices.map { i in
                CGPoint(
                    x: midX + amplitude * CGFloat(sin(Double(i) * (.pi / 2))),
                    y: topPadding + CGFloat(i) * verticalSpacing
                )
            }

            ZStack {
                pathTrail(positions: positions)

                ForEach(Array(store.zones.enumerated()), id: \.element.id) { index, zone in
                    NavigationLink(value: zone) {
                        GardenNodeView(zone: zone)
                            .frame(width: nodeSize, height: nodeSize)
                    }
                    .buttonStyle(.plain)
                    .position(positions[index])
                }
            }
        }
        .frame(
            height: topPadding + CGFloat(max(0, store.zones.count - 1)) * verticalSpacing + nodeSize + bottomPadding
        )
    }

    private func pathTrail(positions: [CGPoint]) -> some View {
        Path { path in
            guard let first = positions.first else { return }
            path.move(to: first)
            for i in 1..<positions.count {
                let prev = positions[i - 1]
                let curr = positions[i]
                let control = CGPoint(x: (prev.x + curr.x) / 2, y: (prev.y + curr.y) / 2)
                path.addQuadCurve(to: curr, control: CGPoint(x: control.x, y: prev.y + (curr.y - prev.y) * 0.5))
            }
        }
        .stroke(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: 14, lineCap: .round))
        .overlay(
            Path { path in
                guard let first = positions.first else { return }
                path.move(to: first)
                for i in 1..<positions.count {
                    let prev = positions[i - 1]
                    let curr = positions[i]
                    let control = CGPoint(x: (prev.x + curr.x) / 2, y: (prev.y + curr.y) / 2)
                    path.addQuadCurve(to: curr, control: CGPoint(x: control.x, y: prev.y + (curr.y - prev.y) * 0.5))
                }
            }
            .stroke(AppTheme.leafGreen.opacity(0.35), style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [2, 16]))
        )
    }

    private var legend: some View {
        HStack(spacing: 16) {
            legendItem(color: AppTheme.leafGreen, text: "Siêng tưới")
            legendItem(color: AppTheme.sunYellow, text: "Vừa vừa")
            legendItem(color: AppTheme.alertRed, text: "Sắp khô")
        }
        .font(.caption.bold())
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(Color(red: 0.55, green: 0.38, blue: 0.22))
        .overlay(Rectangle().frame(height: 3).foregroundStyle(.black.opacity(0.15)), alignment: .top)
        .foregroundStyle(.white)
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(text)
        }
    }
}

// MARK: - Một ô vườn trên bản đồ

/// Một "node" màn chơi: bệ đất tròn + nhân vật cây + nhãn tên, nảy nhẹ liên tục bằng transform
/// (không vẽ lại Canvas mỗi khung hình) để nhiều ô cùng lúc vẫn nhẹ, không giật máy.
private struct GardenNodeView: View {
    let zone: Zone
    @State private var bounce = false

    private var color: Color {
        switch zone.careLevel {
        case .green: return AppTheme.leafGreen
        case .yellow: return AppTheme.sunYellow
        case .red: return AppTheme.alertRed
        }
    }

    private var wateredToday: Bool {
        guard let last = zone.lastWateredDate else { return false }
        return Calendar.current.isDateInToday(last)
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Ellipse()
                    .fill(.black.opacity(0.12))
                    .frame(width: 70, height: 16)
                    .offset(y: 38)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [color.opacity(0.85), color.opacity(0.55)],
                            center: .center, startRadius: 2, endRadius: 46
                        )
                    )
                    .overlay(Circle().strokeBorder(.white, lineWidth: 4))
                    .frame(width: 84, height: 84)

                PlantCharacter(level: zone.careLevel)
                    .frame(width: 54, height: 54)
                    .offset(y: -6)
                    .rotationEffect(.degrees(bounce ? 4 : -4), anchor: .bottom)
                    .offset(y: bounce ? -3 : 0)

                badge
                    .offset(x: 30, y: -32)
            }
            .frame(width: 84, height: 84)

            Text(zone.name)
                .font(.caption.bold())
                .lineLimit(1)
                .foregroundStyle(.black.opacity(0.75))
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.white.opacity(0.85), in: Capsule())
        }
        .onAppear {
            let duration = Double.random(in: 1.6...2.2)
            withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
                bounce = true
            }
        }
    }

    @ViewBuilder
    private var badge: some View {
        if wateredToday {
            ZStack {
                Circle().fill(.white)
                Text("⭐️").font(.system(size: 14))
            }
            .frame(width: 24, height: 24)
            .shadow(color: .black.opacity(0.15), radius: 2, x: 0, y: 1)
        } else if zone.severity == .critical {
            ZStack {
                Circle().fill(AppTheme.alertRed)
                Text("!").font(.caption.bold()).foregroundStyle(.white)
            }
            .frame(width: 22, height: 22)
            .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
        } else {
            EmptyView()
        }
    }
}

/// Nhân vật cây dễ thương, 3 trạng thái theo careLevel: tươi tốt / hơi rũ / héo khô.
private struct PlantCharacter: View {
    let level: Zone.CareLevel

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height

            var pot = Path()
            pot.move(to: CGPoint(x: w * 0.30, y: h * 0.70))
            pot.addLine(to: CGPoint(x: w * 0.70, y: h * 0.70))
            pot.addLine(to: CGPoint(x: w * 0.62, y: h))
            pot.addLine(to: CGPoint(x: w * 0.38, y: h))
            pot.closeSubpath()
            context.fill(pot, with: .color(Color(red: 0.75, green: 0.50, blue: 0.32)))

            let leafColor: Color
            let droop: CGFloat
            switch level {
            case .green:
                leafColor = AppTheme.leafGreen
                droop = 0
            case .yellow:
                leafColor = Color(red: 0.62, green: 0.60, blue: 0.22)
                droop = 0.12
            case .red:
                leafColor = Color(red: 0.55, green: 0.42, blue: 0.22)
                droop = 0.30
            }

            func leaf(angle: Double, length: CGFloat) -> Path {
                let base = Path(ellipseIn: CGRect(x: -length * 0.22, y: 0, width: length * 0.44, height: length))
                let transform = CGAffineTransform(translationX: w * 0.5, y: h * 0.70 + h * droop)
                    .rotated(by: angle + Double(droop))
                return base.applying(transform)
            }
            context.fill(leaf(angle: .pi + 0.5, length: h * 0.40), with: .color(leafColor))
            context.fill(leaf(angle: .pi, length: h * 0.48), with: .color(leafColor))
            context.fill(leaf(angle: .pi - 0.5, length: h * 0.40), with: .color(leafColor))

            if level == .green {
                let flower = Path(ellipseIn: CGRect(x: w * 0.42, y: h * 0.02, width: w * 0.16, height: h * 0.16))
                context.fill(flower, with: .color(.pink))
            }
        }
    }
}

// MARK: - Trang trí trời

private struct SunView: View {
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(AppTheme.sunYellow)
            .shadow(color: AppTheme.sunYellow.opacity(0.6), radius: pulse ? 14 : 8)
            .scaleEffect(pulse ? 1.06 : 1)
            .onAppear {
                withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
    }
}

private struct DriftingCloud: View {
    let width: CGFloat
    @State private var drift = false

    var body: some View {
        HStack(spacing: -width * 0.25) {
            Circle().frame(width: width * 0.55)
            Circle().frame(width: width * 0.7)
            Circle().frame(width: width * 0.5)
        }
        .foregroundStyle(.white.opacity(0.85))
        .offset(x: drift ? 14 : -14)
        .onAppear {
            withAnimation(.easeInOut(duration: Double.random(in: 5...7)).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}

#Preview {
    OverviewMapView().environmentObject(ZoneStore())
}
