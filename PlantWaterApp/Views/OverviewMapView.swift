import SwiftUI
import PhotosUI
import UIKit

/// Trang "bản đồ vườn" kiểu bản đồ màn chơi game nhỏ: mỗi khu vực là 1 cụm cây theo preset
/// (cây ăn trái / rau củ / cây công nghiệp), nối nhau bằng đường đất uốn cong, nền cỏ + ao + rào gỗ
/// lấy cảm hứng từ concept.png. Bấm vào cụm cây để highlight và hiện tên + hành động (ảnh, chi tiết).
struct OverviewMapView: View {
    @EnvironmentObject private var store: ZoneStore

    private let nodeSize: CGFloat = 100
    private let verticalSpacing: CGFloat = 148
    private let topPadding: CGFloat = 70
    private let bottomPadding: CGFloat = 50

    @State private var selectedZoneID: UUID?
    @State private var navigateZone: Zone?
    @State private var photoSheetZone: Zone?

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                terrainBackground

                if store.zones.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        mapCanvas
                    }
                }
            }
            .navigationTitle("Bản đồ vườn")
            .navigationDestination(item: $navigateZone) { zone in
                ZoneDetailView(zone: zone)
            }
            .sheet(item: $photoSheetZone) { zone in
                ZonePhotoSheetView(zone: zone)
                    .environmentObject(store)
            }
            .safeAreaInset(edge: .bottom) {
                if !store.zones.isEmpty {
                    legend
                }
            }
        }
    }

    // MARK: - Nền đất vườn

    private var terrainBackground: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.58, green: 0.80, blue: 0.42), Color(red: 0.72, green: 0.87, blue: 0.50), AppTheme.cream],
                startPoint: .top,
                endPoint: .bottom
            )

            GeometryReader { geo in
                Canvas { context, size in
                    drawGrassTexture(context: context, size: size)
                    drawPond(context: context, size: size)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }

            VStack {
                Spacer()
                fenceRow
            }
        }
        .ignoresSafeArea()
    }

    /// Vệt cỏ rải đều bằng công thức hàm sin theo chỉ số, không dùng random thật
    /// để tránh hình nhảy lung tung mỗi lần Canvas vẽ lại.
    private func drawGrassTexture(context: GraphicsContext, size: CGSize) {
        for i in 0..<60 {
            let fx = abs((sin(Double(i) * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1))
            let fy = abs((sin(Double(i) * 78.233) * 43758.5453).truncatingRemainder(dividingBy: 1))
            let x = CGFloat(fx) * size.width
            let y = CGFloat(fy) * size.height
            let r = CGFloat(4 + (i % 5))
            let patch = Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r * 0.5))
            context.fill(patch, with: .color(Color(red: 0.45, green: 0.68, blue: 0.32).opacity(0.28)))
        }
    }

    private func drawPond(context: GraphicsContext, size: CGSize) {
        let pondWidth = min(130, size.width * 0.34)
        let pondRect = CGRect(x: size.width * 0.06, y: size.height * 0.80, width: pondWidth, height: pondWidth * 0.55)
        let pond = Path(ellipseIn: pondRect)
        context.fill(pond, with: .color(Color(red: 0.38, green: 0.62, blue: 0.80)))
        context.stroke(pond, with: .color(.white.opacity(0.6)), lineWidth: 2)
        let shine = Path(ellipseIn: pondRect.insetBy(dx: pondRect.width * 0.3, dy: pondRect.height * 0.32))
        context.fill(shine, with: .color(.white.opacity(0.35)))
    }

    private var fenceRow: some View {
        Canvas { context, size in
            let postCount = max(6, Int(size.width / 28))
            for i in 0..<postCount {
                let x = CGFloat(i) * (size.width / CGFloat(max(1, postCount - 1)))
                let post = Path(CGRect(x: x - 2, y: 0, width: 4, height: 18))
                context.fill(post, with: .color(Color(red: 0.55, green: 0.38, blue: 0.22)))
            }
            var rail = Path()
            rail.move(to: CGPoint(x: 0, y: 6))
            rail.addLine(to: CGPoint(x: size.width, y: 6))
            context.stroke(rail, with: .color(Color(red: 0.45, green: 0.30, blue: 0.17)), lineWidth: 4)
        }
        .frame(height: 20)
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

    private struct ZonePosition: Identifiable {
        let zone: Zone
        let point: CGPoint
        var id: UUID { zone.id }
    }

    private var mapCanvas: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let midX = width / 2
            let amplitude = min(110, width * 0.3)
            let positions: [ZonePosition] = store.zones.enumerated().map { index, zone in
                ZonePosition(
                    zone: zone,
                    point: CGPoint(
                        x: midX + amplitude * CGFloat(sin(Double(index) * (.pi / 2))),
                        y: topPadding + CGFloat(index) * verticalSpacing
                    )
                )
            }

            ZStack {
                dirtRoad(positions: positions.map(\.point))

                ForEach(positions) { item in
                    zoneNode(for: item.zone, at: item.point)
                }
            }
        }
        .frame(
            height: topPadding + CGFloat(max(0, store.zones.count - 1)) * verticalSpacing + nodeSize + bottomPadding
        )
    }

    /// Đường đất uốn cong bằng bezier bậc 3 (control point ở giữa theo chiều y) thay vì đường thẳng.
    private func dirtRoad(positions: [CGPoint]) -> some View {
        Path { path in
            guard let first = positions.first else { return }
            path.move(to: first)
            for i in 1..<positions.count {
                let prev = positions[i - 1]
                let curr = positions[i]
                let midY = prev.y + (curr.y - prev.y) * 0.5
                path.addCurve(
                    to: curr,
                    control1: CGPoint(x: prev.x, y: midY),
                    control2: CGPoint(x: curr.x, y: midY)
                )
            }
        }
        .stroke(Color(red: 0.62, green: 0.46, blue: 0.28), style: StrokeStyle(lineWidth: 28, lineCap: .round, lineJoin: .round))
        .overlay(
            Path { path in
                guard let first = positions.first else { return }
                path.move(to: first)
                for i in 1..<positions.count {
                    let prev = positions[i - 1]
                    let curr = positions[i]
                    let midY = prev.y + (curr.y - prev.y) * 0.5
                    path.addCurve(
                        to: curr,
                        control1: CGPoint(x: prev.x, y: midY),
                        control2: CGPoint(x: curr.x, y: midY)
                    )
                }
            }
            .stroke(Color(red: 0.76, green: 0.60, blue: 0.40), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [10, 14]))
        )
    }

    @ViewBuilder
    private func zoneNode(for zone: Zone, at point: CGPoint) -> some View {
        let isSelected = selectedZoneID == zone.id
        ZStack {
            if isSelected {
                Circle()
                    .fill(highlightColor(for: zone).opacity(0.35))
                    .frame(width: nodeSize + 36, height: nodeSize + 36)
                    .blur(radius: 2)
            }

            Ellipse()
                .fill(.black.opacity(0.14))
                .frame(width: 72, height: 16)
                .offset(y: 40)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [highlightColor(for: zone).opacity(0.85), highlightColor(for: zone).opacity(0.55)],
                        center: .center, startRadius: 2, endRadius: 46
                    )
                )
                .overlay(Circle().strokeBorder(isSelected ? .white : .white.opacity(0.85), lineWidth: isSelected ? 5 : 4))
                .frame(width: 86, height: 86)
                .scaleEffect(isSelected ? 1.08 : 1)

            ZoneClusterIcon(preset: zone.presetType, severity: zone.severity)
                .frame(width: 60, height: 60)
                .offset(y: -4)

            badge(for: zone)
                .offset(x: 32, y: -34)
        }
        .frame(width: nodeSize, height: nodeSize)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                selectedZoneID = (selectedZoneID == zone.id) ? nil : zone.id
            }
        }
        .overlay(alignment: .bottom) {
            if isSelected {
                namePill(for: zone)
                    .offset(y: 46)
                    .transition(.scale(scale: 0.85, anchor: .top).combined(with: .opacity))
            }
        }
        .zIndex(isSelected ? 10 : 0)
        .position(point)
    }

    private func namePill(for zone: Zone) -> some View {
        VStack(spacing: 6) {
            Text(zone.name)
                .font(.caption.bold())
                .lineLimit(1)
            Text(pillSubtitle(for: zone))
                .font(.caption2)
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button {
                    photoSheetZone = zone
                } label: {
                    Label("Ảnh", systemImage: "photo")
                }
                .buttonStyle(.bordered)
                .tint(AppTheme.leafGreen)
                .controlSize(.mini)

                Button {
                    navigateZone = zone
                } label: {
                    Label("Chi tiết", systemImage: "chevron.right.circle")
                }
                .buttonStyle(.bordered)
                .tint(AppTheme.leafGreen)
                .controlSize(.mini)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.white.opacity(0.95), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 6, x: 0, y: 3)
        .fixedSize()
    }

    private func pillSubtitle(for zone: Zone) -> String {
        if let last = zone.lastWateredDate, Calendar.current.isDateInToday(last) {
            return "Đã tưới hôm nay 🎉"
        }
        let days = zone.daysSinceWatered
        return days <= 0 ? "Mới tạo, chưa tới hạn" : "\(days) ngày chưa tưới"
    }

    @ViewBuilder
    private func badge(for zone: Zone) -> some View {
        let wateredToday = zone.lastWateredDate.map { Calendar.current.isDateInToday($0) } ?? false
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
        }
    }

    private func highlightColor(for zone: Zone) -> Color {
        switch zone.careLevel {
        case .green: return AppTheme.leafGreen
        case .yellow: return AppTheme.sunYellow
        case .red: return AppTheme.alertRed
        }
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

// MARK: - Cụm cây theo preset (style gần với concept.png)

/// Hình vẽ cụm cây theo preset: cây ăn trái / rau củ / cây công nghiệp.
/// Màu lá và độ rũ đổi theo severity (càng lâu chưa tưới thì càng héo, lá ngả màu, cành rũ xuống).
private struct ZoneClusterIcon: View {
    let preset: Zone.PlantPreset
    let severity: Zone.Severity

    var body: some View {
        Canvas { context, size in
            switch preset {
            case .fruitTree: drawFruitTrees(context: context, size: size)
            case .vegetable: drawVegetableBed(context: context, size: size)
            case .industrial: drawIndustrialCrop(context: context, size: size)
            }
        }
    }

    private var droop: CGFloat {
        switch severity {
        case .ok: return 0
        case .mild: return 0.08
        case .bad: return 0.18
        case .critical: return 0.32
        }
    }

    private var foliageColor: Color {
        switch severity {
        case .ok: return AppTheme.leafGreen
        case .mild: return Color(red: 0.55, green: 0.60, blue: 0.24)
        case .bad: return Color(red: 0.58, green: 0.48, blue: 0.24)
        case .critical: return Color(red: 0.52, green: 0.40, blue: 0.26)
        }
    }

    private func drawFruitTrees(context: GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        let trunkColor = Color(red: 0.47, green: 0.32, blue: 0.19)
        let positions: [(CGFloat, CGFloat, CGFloat)] = [(0.28, 0.62, 0.30), (0.56, 0.70, 0.24), (0.76, 0.58, 0.22)]
        let fruitColors: [Color] = [
            Color(red: 0.93, green: 0.45, blue: 0.14),
            Color(red: 0.82, green: 0.18, blue: 0.20),
            Color(red: 0.95, green: 0.78, blue: 0.20)
        ]

        for (i, pos) in positions.enumerated() {
            let cx = w * pos.0
            let baseY = h * pos.1
            let r = h * pos.2

            var trunk = Path()
            trunk.move(to: CGPoint(x: cx - r * 0.12, y: baseY))
            trunk.addLine(to: CGPoint(x: cx + r * 0.12, y: baseY))
            trunk.addLine(to: CGPoint(x: cx + r * 0.08, y: h))
            trunk.addLine(to: CGPoint(x: cx - r * 0.08, y: h))
            trunk.closeSubpath()
            context.fill(trunk, with: .color(trunkColor))

            let canopyCenter = CGPoint(x: cx + r * droop * 0.6, y: baseY - r * 0.55 + r * droop * 0.4)
            let canopy = Path(ellipseIn: CGRect(x: canopyCenter.x - r * 0.62, y: canopyCenter.y - r * 0.5, width: r * 1.24, height: r))
            context.fill(canopy, with: .color(foliageColor))

            if severity == .ok || severity == .mild {
                let fruitColor = fruitColors[i % fruitColors.count]
                for j in 0..<3 {
                    let angle = Double(j) * 2.1 + Double(i)
                    let fx = canopyCenter.x + CGFloat(cos(angle)) * r * 0.35
                    let fy = canopyCenter.y + CGFloat(sin(angle)) * r * 0.22
                    let fruit = Path(ellipseIn: CGRect(x: fx - r * 0.06, y: fy - r * 0.06, width: r * 0.12, height: r * 0.12))
                    context.fill(fruit, with: .color(fruitColor))
                }
            }
        }
    }

    private func drawVegetableBed(context: GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        let soilColor = Color(red: 0.42, green: 0.30, blue: 0.20)
        let bed = Path(roundedRect: CGRect(x: w * 0.08, y: h * 0.55, width: w * 0.84, height: h * 0.4), cornerRadius: h * 0.05)
        context.fill(bed, with: .color(soilColor))

        let fenceColor = Color(red: 0.62, green: 0.46, blue: 0.28)
        var trellis = Path()
        for i in 0..<4 {
            let x = w * 0.15 + CGFloat(i) * w * 0.22
            trellis.move(to: CGPoint(x: x, y: h * 0.18))
            trellis.addLine(to: CGPoint(x: x, y: h * 0.55))
        }
        trellis.move(to: CGPoint(x: w * 0.12, y: h * 0.22))
        trellis.addLine(to: CGPoint(x: w * 0.88, y: h * 0.22))
        context.stroke(trellis, with: .color(fenceColor), lineWidth: max(1.5, w * 0.02))

        for i in 0..<5 {
            let x = w * (0.16 + CGFloat(i) * 0.17)
            let rowDroop = h * droop * 0.5
            let leafColor = foliageColor
            var leaf = Path()
            leaf.move(to: CGPoint(x: x, y: h * 0.58 + rowDroop))
            leaf.addQuadCurve(
                to: CGPoint(x: x + w * 0.05, y: h * 0.40 + rowDroop),
                control: CGPoint(x: x + w * 0.06, y: h * 0.50)
            )
            context.stroke(leaf, with: .color(leafColor), lineWidth: max(2, w * 0.03))
            let bulb = Path(ellipseIn: CGRect(x: x - w * 0.045, y: h * 0.55, width: w * 0.09, height: h * 0.1))
            context.fill(bulb, with: .color(leafColor.opacity(0.9)))
        }
    }

    private func drawIndustrialCrop(context: GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        let soilColor = Color(red: 0.40, green: 0.28, blue: 0.19)
        let bed = Path(roundedRect: CGRect(x: w * 0.1, y: h * 0.62, width: w * 0.8, height: h * 0.32), cornerRadius: h * 0.04)
        context.fill(bed, with: .color(soilColor))

        let stalkColor = Color(red: 0.42, green: 0.55, blue: 0.22)
        let beanColor = Color(red: 0.55, green: 0.33, blue: 0.16)
        for i in 0..<4 {
            let x = w * (0.2 + CGFloat(i) * 0.2)
            let topY = h * (0.12 + droop * 0.35)
            var stalk = Path()
            stalk.move(to: CGPoint(x: x, y: h * 0.64))
            stalk.addLine(to: CGPoint(x: x + (droop * w * 0.12), y: topY))
            context.stroke(stalk, with: .color(stalkColor), lineWidth: max(2, w * 0.025))

            if severity == .ok || severity == .mild {
                for j in 0..<2 {
                    let by = topY + CGFloat(j) * h * 0.12
                    let bean = Path(ellipseIn: CGRect(x: x - w * 0.025, y: by, width: w * 0.05, height: h * 0.1))
                    context.fill(bean, with: .color(beanColor))
                }
            }
        }
    }
}

// MARK: - Xem / đổi / xoá ảnh của khu vực

private struct ZonePhotoSheetView: View {
    let zone: Zone
    @EnvironmentObject private var store: ZoneStore
    @Environment(\.dismiss) private var dismiss
    @State private var pickerItem: PhotosPickerItem?

    private var currentImage: UIImage? { store.image(for: zone) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let image = currentImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .padding(.horizontal)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 40))
                            .foregroundStyle(.secondary)
                        Text("Khu vực này chưa có ảnh.")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 200)
                }

                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label(currentImage == nil ? "Thêm ảnh" : "Đổi ảnh khác", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.leafGreen)

                if currentImage != nil {
                    Button(role: .destructive) {
                        store.deleteImage(for: zone)
                    } label: {
                        Label("Xoá ảnh", systemImage: "trash")
                    }
                }

                Spacer()
            }
            .padding(.top, 24)
            .navigationTitle(zone.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Xong") { dismiss() }
                }
            }
            .onChange(of: pickerItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        store.replaceImage(for: zone, with: image)
                    }
                }
            }
        }
    }
}

#Preview {
    OverviewMapView().environmentObject(ZoneStore())
}
