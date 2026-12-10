import SwiftUI
import PhotosUI

struct AddZoneView: View {
    @EnvironmentObject private var store: ZoneStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var locationProvider = LocationSnapshotProvider()

    @State private var pickerItem: PhotosPickerItem?
    @State private var sourceImage: UIImage?
    @State private var polygon: [CGPoint] = []
    @State private var pendingPolygons: [[CGPoint]] = []
    @State private var zoneName = ""
    @State private var intervalDays = 2
    @State private var estimatedCount = 0
    @State private var detectedPlantPoints: [CGPoint] = []
    @State private var areaRatioPercent: Double = 0
    @State private var isEstimating = false
    @State private var splitCount = 1
    @State private var isLoadingSatellite = false
    @State private var isDrawingDone = false
    @State private var presetType: Zone.PlantPreset = .fruitTree

    var body: some View {
        NavigationStack {
            Form {
                Section("Nguồn ảnh") {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Chọn ảnh ban công / vườn", systemImage: "photo.on.rectangle")
                    }
                    Button {
                        captureSatellite()
                    } label: {
                        Label(isLoadingSatellite ? "Đang lấy ảnh vệ tinh..." : "Dùng ảnh vệ tinh vị trí hiện tại", systemImage: "location.viewfinder")
                    }
                    .disabled(isLoadingSatellite)
                }

                if let sourceImage {
                    Section("Khoanh vùng khu vực") {
                        ZoneDrawView(image: sourceImage, polygon: $polygon, isLocked: isDrawingDone)
                            .frame(height: 280)

                        if isDrawingDone {
                            HStack {
                                Label("Đã hoàn tất khoanh vùng (\(polygon.count) điểm)", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Spacer()
                                Button("Vẽ lại") {
                                    isDrawingDone = false
                                }
                            }
                            .font(.caption)
                        } else {
                            HStack {
                                Button("Xoá điểm cuối") {
                                    if !polygon.isEmpty { polygon.removeLast() }
                                }
                                Spacer()
                                Button("Xoá hết") {
                                    polygon.removeAll()
                                }
                            }
                            .font(.caption)

                            Button {
                                isDrawingDone = true
                            } label: {
                                Label("Hoàn tất khoanh vùng", systemImage: "checkmark.circle")
                            }
                            .tint(AppTheme.leafGreen)
                            .disabled(polygon.count < 3)

                            if polygon.count < 3 {
                                Text("Chạm lên ảnh để đánh dấu ít nhất 3 điểm quanh khu vực, rồi bấm \"Hoàn tất khoanh vùng\".")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Section("Gợi ý chia theo diện tích") {
                        Stepper(value: $splitCount, in: 1...9) {
                            Text("Chia thành \(splitCount) khu vực nhỏ")
                        }
                        Button("Áp dụng gợi ý chia") {
                            pendingPolygons = PlantEstimator.suggestSplit(polygon: polygon, into: splitCount)
                        }
                        .disabled(polygon.count < 3)
                        if !pendingPolygons.isEmpty {
                            Text("Đã tạo \(pendingPolygons.count) khu vực gợi ý. Bấm \"Lưu tất cả khu vực gợi ý\" bên dưới, hoặc tiếp tục lưu khu vực đang khoanh ở trên như 1 khu vực.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Section("Thông tin khu vực") {
                        TextField("Tên khu vực (VD: Ban công A - góc trái)", text: $zoneName)
                        Picker("Loại cây (preset trên bản đồ)", selection: $presetType) {
                            ForEach(Zone.PlantPreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        .pickerStyle(.segmented)
                        Stepper(value: $intervalDays, in: 1...14) {
                            Text("Chu kỳ tưới mục tiêu: \(intervalDays) ngày")
                        }
                        Button(isEstimating ? "Đang nhận diện..." : "Tự động ước lượng số cây") {
                            estimatePlantCount()
                        }
                        .disabled(polygon.count < 3 || isEstimating)

                        if let reason = saveBlockedReason {
                            Text(reason)
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }

                    if isEstimating || estimatedCount > 0 {
                        Section("Kết quả nhận diện") {
                            PlantDetectionOverlayView(image: sourceImage, polygon: polygon, points: detectedPlantPoints)
                                .frame(height: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 12))

                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Số cây ước lượng")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text("\(estimatedCount) cây")
                                        .font(.headline)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("Diện tích ước lượng")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text("\(Int(areaRatioPercent.rounded()))% khu vực ảnh")
                                        .font(.headline)
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Thêm khu vực")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { saveZone() }
                        .fontWeight(.bold)
                        .tint(AppTheme.leafGreen)
                        .disabled(sourceImage == nil || polygon.count < 3 || zoneName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: pickerItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        sourceImage = image
                        polygon.removeAll()
                        isDrawingDone = false
                    }
                }
            }
        }
    }

    private var saveBlockedReason: String? {
        if polygon.count < 3 { return "Cần khoanh ít nhất 3 điểm trên ảnh rồi bấm \"Hoàn tất khoanh vùng\" trước khi lưu." }
        if zoneName.trimmingCharacters(in: .whitespaces).isEmpty { return "Cần đặt tên cho khu vực trước khi lưu." }
        return nil
    }

    private func captureSatellite() {
        isLoadingSatellite = true
        locationProvider.captureSatelliteSnapshot { image in
            isLoadingSatellite = false
            if let image {
                sourceImage = image
                polygon.removeAll()
                isDrawingDone = false
            }
        }
    }

    private func estimatePlantCount() {
        guard let sourceImage else { return }
        isEstimating = true
        areaRatioPercent = Zone(name: "_tmp", polygonPoints: polygon).areaRatio * 100
        PlantEstimator.estimatePlants(in: sourceImage, polygon: polygon) { estimate in
            estimatedCount = estimate.count
            detectedPlantPoints = estimate.points
            isEstimating = false
        }
    }

    private func saveZone() {
        guard let sourceImage else { return }
        let name = zoneName.trimmingCharacters(in: .whitespaces)

        if pendingPolygons.count > 1 {
            for (index, poly) in pendingPolygons.enumerated() {
                store.addZone(
                    name: "\(name) \(index + 1)",
                    image: sourceImage,
                    polygonPoints: poly,
                    estimatedPlantCount: max(1, estimatedCount / pendingPolygons.count),
                    intervalDays: intervalDays,
                    presetType: presetType
                )
            }
        } else {
            store.addZone(
                name: name,
                image: sourceImage,
                polygonPoints: polygon,
                estimatedPlantCount: estimatedCount,
                intervalDays: intervalDays,
                presetType: presetType
            )
        }
        dismiss()
    }
}

/// Vẽ lại ảnh nguồn kèm vùng đã khoanh + điểm đánh dấu từng cây PlantEstimator nhận diện được,
/// để người dùng thấy rõ app đang đếm ở đâu trước khi lưu khu vực.
private struct PlantDetectionOverlayView: View {
    let image: UIImage?
    let polygon: [CGPoint]
    let points: [CGPoint]

    var body: some View {
        GeometryReader { geo in
            if let image {
                ZStack {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geo.size.width, height: geo.size.height)

                    Canvas { context, size in
                        if polygon.count >= 3 {
                            var path = Path()
                            let framed = polygon.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
                            path.move(to: framed[0])
                            for p in framed.dropFirst() { path.addLine(to: p) }
                            path.closeSubpath()
                            context.stroke(path, with: .color(.green), lineWidth: 2)
                        }

                        for point in points {
                            let p = CGPoint(x: point.x * size.width, y: point.y * size.height)
                            let dot = Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10))
                            context.fill(dot, with: .color(.yellow))
                            context.stroke(dot, with: .color(.black.opacity(0.4)), lineWidth: 1)
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    AddZoneView().environmentObject(ZoneStore())
}
